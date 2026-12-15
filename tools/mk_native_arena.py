#!/usr/bin/env python3
"""mk_native_arena.py - dev tool: pack a GGUF Q4_0/Q8_0 tensor into the A64
native chunk layout used by src/translate/a64_mv.nas.

Q4_0 chunk: 4 f32 scales + 4 x 16B payloads (nibbles XOR 0x88 = signed).
Q8_0 chunk: 4 f32 scales + 4 x 32B payloads.
Rows are padded to whole 4-block chunks.  A JSON manifest is printed to
stdout: {"rows":..,"chunks":..,"act_off":..,"bytes":..}.

Usage: mk_native_arena.py GGUF TENSOR OUT.bin [--acts N]
"""
import struct, sys, json

DT = {0:'F32',1:'F16',2:'Q4_0',3:'Q4_1',6:'Q5_0',7:'Q5_1',8:'Q8_0',12:'Q4_K',14:'Q6_K'}

def f32(x): return struct.unpack('<f', struct.pack('<f', x))[0]
def f16(b): return struct.unpack('<e', b)[0]

class R:
    def __init__(self,b): self.b=b; self.o=0
    def u32(self): v=struct.unpack_from('<I',self.b,self.o)[0]; self.o+=4; return v
    def u64(self): v=struct.unpack_from('<Q',self.b,self.o)[0]; self.o+=8; return v
    def take(self,n): v=self.b[self.o:self.o+n]; self.o+=n; return v
    def string(self): n=self.u64(); return self.take(n)
    def skip(self,t):
        if t in (0,1,7): self.take(1)
        elif t in (2,3): self.take(2)
        elif t in (4,5,6): self.take(4)
        elif t in (10,11,12): self.take(8)
        elif t==8: self.string()
        elif t==9:
            at=self.u32(); n=self.u64()
            for _ in range(n): self.skip(at)
        else: raise ValueError('bad kv type')

def tensor_infos(b):
    r=R(b); assert r.u32()==0x46554747; r.u32(); nt=r.u64(); nkv=r.u64()
    align=32
    for _ in range(nkv):
        key=r.string().decode(); t=r.u32()
        if key=='general.alignment' and t==4:
            align=struct.unpack_from('<I',b,r.o)[0]
        r.skip(t)
    out=[]
    for _ in range(nt):
        nm=r.string().decode(); nd=r.u32()
        dims=struct.unpack_from('<%dQ'%nd,b,r.o); r.o+=8*nd
        dt=r.u32(); off=r.u64()
        out.append((nm,dims,dt,off))
    data_start=(r.o+align-1)//align*align
    return out, data_start

def main():
    gguf,tname,outp=sys.argv[1],sys.argv[2],sys.argv[3]
    nacts=576
    if '--acts' in sys.argv: nacts=int(sys.argv[sys.argv.index('--acts')+1])
    expnas=None
    if '--expect-nas' in sys.argv: expnas=sys.argv[sys.argv.index('--expect-nas')+1]
    rowlimit=10**9
    if '--rows' in sys.argv: rowlimit=int(sys.argv[sys.argv.index('--rows')+1])
    b=open(gguf,'rb').read()
    infos,data_start=tensor_infos(b)
    if '--all' in sys.argv:
        outp=sys.argv[sys.argv.index('--all')+1]
        manp=None
        if '--manifest' in sys.argv: manp=sys.argv[sys.argv.index('--manifest')+1]
        fallp=None
        if '--fallback' in sys.argv: fallp=sys.argv[sys.argv.index('--fallback')+1]
        arena=bytearray(); fallback=bytearray(); entries=[]
        for nm,dims,dt,off in infos:
            ne0=dims[0]; rr=dims[1] if len(dims)>1 else 1
            cols=ne0; blocks=ne0//32; chunks=(blocks+3)//4
            e={'name':nm,'dtype':DT.get(dt,dt),'dims':list(dims),
               'src_off':data_start+off}
            if dt in (2,8) and ne0 % 32 == 0:
                src_bs=18 if dt==2 else 34
                raw=b[data_start+off:data_start+off+rr*blocks*src_bs]
                if len(raw)!=rr*blocks*src_bs:
                    raise SystemExit('short tensor '+nm)
                e.update({'rows':rr,'cols':cols,'blocks':blocks,'chunks':chunks})
                e['native_off']=len(arena)
                for row in range(rr):
                    base=row*blocks*src_bs
                    for c in range(chunks):
                        scales=[]; payloads=[]
                        for b4 in range(4):
                            bi=c*4+b4
                            if bi<blocks:
                                blk=raw[base+bi*src_bs:base+(bi+1)*src_bs]
                                scales.append(f32(f16(blk[0:2])))
                                if dt==2:
                                    payloads.append(bytes(x^0x88 for x in blk[2:18]))
                                else:
                                    payloads.append(blk[2:34])
                            else:
                                scales.append(0.0)
                                payloads.append(bytes(16 if dt==2 else 32))
                        for sc in scales: arena+=struct.pack('<f',sc)
                        for pp in payloads: arena+=pp
                e['native_bytes']=len(arena)-e['native_off']
            elif dt==0:
                n=1
                for d in dims: n*=d
                raw=b[data_start+off:data_start+off+n*4]
                if len(raw)!=n*4: raise SystemExit('short f32 '+nm)
                e['guest_word']=len(fallback)//8
                for i in range(n):
                    fallback+=b'\0\0'+raw[i*4:i*4+4]+b'\0\0'
                e['native_off']=None
                e['note']='f32 guest fallback'
            elif dt==3:
                src_bs=20
                raw=b[data_start+off:data_start+off+rr*blocks*src_bs]
                if len(raw)!=rr*blocks*src_bs: raise SystemExit('short q4_1 '+nm)
                e.update({'rows':rr,'cols':cols,'blocks':blocks,'chunks':chunks})
                e['native_off']=len(arena)
                for row in range(rr):
                    base=row*blocks*src_bs
                    for c in range(chunks):
                        ds=[]; ms=[]; ps=[]
                        for b4 in range(4):
                            bi=c*4+b4
                            if bi<blocks:
                                blk=raw[base+bi*src_bs:base+(bi+1)*src_bs]
                                ds.append(f32(f16(blk[0:2])))
                                ms.append(f32(f16(blk[2:4])))
                                ps.append(blk[4:20])
                            else:
                                ds.append(0.0); ms.append(0.0); ps.append(bytes(16))
                        for v in ds: arena+=struct.pack('<f',v)
                        for v in ms: arena+=struct.pack('<f',v)
                        for pp in ps: arena+=pp
                e['native_bytes']=len(arena)-e['native_off']
            else:
                e['native_off']=None
                e['note']='guest fallback'
            entries.append(e)
        open(outp,'wb').write(arena)
        if fallp: open(fallp,'wb').write(fallback)
        outj={'tensors':entries,'bytes':len(arena),
              'packed':sum(1 for e in entries if e['native_off'] is not None),
              'fallback_bytes':len(fallback)}
        js=json.dumps(outj)
        if manp: open(manp,'w').write(js+chr(10))
        print(json.dumps({'bytes':len(arena),'tensors':len(entries),'packed':outj['packed']}))
        return
    rec=next((x for x in infos if x[0]==tname), None)
    if rec is None: raise SystemExit('tensor not found: '+tname)
    nm,dims,dt,off=rec
    if dt not in DT: raise SystemExit('dtype %d not supported'%dt)
    ne0=dims[0]; rows=dims[1] if len(dims)>1 else 1
    rows=min(rows,rowlimit)
    bpb=32
    blocks=ne0//bpb
    chunks=(blocks+3)//4
    kind=DT[dt]
    src_bs=18 if dt==2 else 34
    raw=b[data_start+off:data_start+off+rows*blocks*src_bs]
    assert len(raw)==rows*blocks*src_bs, 'short tensor'
    arena=bytearray()
    def pad4(x): return x + b'\0'*((-len(x))%4)
    for row in range(rows):
        base=row*blocks*src_bs
        for c in range(chunks):
            scales=[]; payloads=[]
            for b4 in range(4):
                bi=c*4+b4
                if bi<blocks:
                    blk=raw[base+bi*src_bs:base+(bi+1)*src_bs]
                    d=f16(blk[0:2]); scales.append(f32(d))
                    if dt==2:
                        payloads.append(bytes(x^0x88 for x in blk[2:18]))
                    else:
                        payloads.append(blk[2:34])
                else:
                    scales.append(0.0)
                    payloads.append(bytes(16 if dt==2 else 32))
            for s in scales: arena+=struct.pack('<f',s)
            for p in payloads: arena+=p
    # synthetic Q8 activation fixture: chunks of 128 int8 + 4 f32 scales
    woff=len(arena)
    acts_off=woff
    acts=bytearray()
    for c in range(chunks):
        for b4 in range(4):
            vals=[((c*128+b4*32+i)*37)%255-127 for i in range(32)]
            acts+=bytes((v&0xFF) for v in vals)
        for b4 in range(4):
            acts+=struct.pack('<f', 1.0 if c*4+b4<blocks else 0.0)
    arena+=acts
    open(outp,'wb').write(arena)
    if expnas:
        def s4(x): return x-16 if x & 8 else x
        outs=[]
        cb=80 if dt==2 else 144
        for r in range(rows):
            v=[0.0,0.0,0.0,0.0]
            for c in range(chunks):
                co=r*chunks*cb+c*cb
                scales=[struct.unpack_from('<f',arena,co+4*b)[0] for b in range(4)]
                for b in range(4):
                    if c*4+b>=blocks: continue
                    ao=acts_off+c*144+b*32
                    aa=list(struct.unpack_from('<32b',arena,ao))
                    q8=struct.unpack_from('<f',arena,acts_off+c*144+128+4*b)[0]
                    prod=f32(scales[b]*q8)
                    lane=[0,0,0,0]
                    if dt==2:
                        po=co+16+b*16
                        low=[]; high=[]
                        for byte in arena[po:po+16]:
                            low.append(s4(byte & 0xF)); high.append(s4(byte>>4))
                        for k in range(4):
                            t=0
                            for j in range(4):
                                t+=low[4*k+j]*aa[4*k+j]
                                t+=high[4*k+j]*aa[16+4*k+j]
                            lane[k]=t
                    else:
                        po=co+16+b*32
                        ww=list(struct.unpack_from('<32b',arena,po))
                        for k in range(4):
                            t=0
                            for j in range(4):
                                t+=ww[4*k+j]*aa[4*k+j]
                                t+=ww[16+4*k+j]*aa[16+4*k+j]
                            lane[k]=t
                    for k in range(4):
                        v[k]=f32(v[k]+f32(lane[k]*prod))
            res=f32(f32(v[0]+v[1])+f32(v[2]+v[3]))
            outs.append(struct.unpack('<I',struct.pack('<f',res))[0])
        with open(expnas,'w') as f:
            f.write('; generated by tools/mk_native_arena.py\n')
            for i in range(0,len(outs),8):
                f.write(' .word '+','.join('0x%08X'%x for x in outs[i:i+8])+'\n')
    print(json.dumps({"tensor":nm,"type":kind,"rows":rows,"cols":ne0,
                      "blocks":blocks,"chunks":chunks,"w_off":0,
                      "act_off":acts_off,"bytes":len(arena)}))

if __name__=='__main__': main()
