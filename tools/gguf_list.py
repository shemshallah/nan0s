#!/usr/bin/env python3
"""List GGUF metadata/tensor types (dev tool; no product path)."""
import struct, sys

TYPES = {0:'u8',1:'i8',2:'u16',3:'i16',4:'u32',5:'i32',6:'f32',7:'bool',
         8:'str',9:'arr',10:'u64',11:'i64',12:'f64'}
DT = {0:'F32',1:'F16',2:'Q4_0',3:'Q4_1',6:'Q5_0',7:'Q5_1',8:'Q8_0',9:'Q8_1',
      10:'Q2_K',11:'Q3_K',12:'Q4_K',13:'Q5_K',14:'Q6_K',15:'Q8_K',16:'IQ2_XXS'}

class R:
    def __init__(self,b): self.b=b; self.o=0
    def u32(self):
        v=struct.unpack_from('<I',self.b,self.o)[0]; self.o+=4; return v
    def u64(self):
        v=struct.unpack_from('<Q',self.b,self.o)[0]; self.o+=8; return v
    def take(self,n):
        v=self.b[self.o:self.o+n]; self.o+=n; return v
    def string(self):
        n=self.u64(); return self.take(n)
    def skip(self,t):
        if t in (0,1,7): self.take(1)
        elif t in (2,3): self.take(2)
        elif t in (4,5,6): self.take(4)
        elif t in (10,11,12): self.take(8)
        elif t==8: self.string()
        elif t==9:
            at=self.u32(); n=self.u64()
            for _ in range(n): self.skip(at)
        else: raise ValueError('bad type %d at %d'%(t,self.o))

def main(p):
    b=open(p,'rb').read()
    r=R(b)
    magic=r.u32(); ver=r.u32(); nt=r.u64(); nkv=r.u64()
    if magic!=0x46554747: raise SystemExit('bad magic')
    print('v%d tensors=%d kv=%d'%(ver,nt,nkv))
    for i in range(nkv):
        k=r.string().decode('utf-8','replace'); t=r.u32()
        if i<8: print('kv',k,TYPES.get(t,t))
        r.skip(t)
    counts={}
    for i in range(nt):
        nm=r.string().decode()
        nd=r.u32(); dims=struct.unpack_from('<%dQ'%nd,b,r.o); r.o+=8*nd
        dt=r.u32(); off=r.u64()
        name=DT.get(dt,str(dt))
        counts[name]=counts.get(name,0)+1
        if i<8 or 'token_embd' in nm or 'output' in nm or 'attn_q' in nm and '.0.' in nm:
            print(i,nm,dims,name,off)
    print('types',counts)
if __name__=='__main__': main(sys.argv[1])
