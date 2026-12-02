'use strict';
const assert=require('node:assert/strict');
// Exhaustively validate the CHS/DMA cursor arithmetic used by kboot0.xa.
function simulate(fail) {
  let left=1152,lba=1,phys=0x10000,reads=0,retries=0;
  const covered=new Set();
  while(left) {
    const sector=lba%18+1;
    let n=Math.min(19-sector,left,(0x10000-(phys&0xffff))/512);
    assert.ok(n>=1&&n<=18);
    reads++;
    if(n>1&&fail(lba)) { n=1; retries++; reads++; }
    assert.ok(sector+n<=19,'track crossing');
    assert.ok((phys&0xffff)+n*512<=0x10000,'DMA crossing');
    for(let j=0;j<n;j++) {
      assert.ok(!covered.has(lba+j),'duplicate sector');
      assert.equal(phys+j*512,0x10000+(lba+j-1)*512,'destination');
      covered.add(lba+j);
    }
    lba+=n;left-=n;phys+=n*512;
  }
  assert.equal(lba,1153);assert.equal(phys,0xa0000);assert.equal(covered.size,1152);
  return {reads,retries};
}
const normal=simulate(()=>false);
assert.equal(normal.reads,73);
assert.deepEqual(simulate(()=>true),{reads:2231,retries:1079});
for(let lba=1;lba<=1152;lba++) simulate(at=>at===lba);
console.log('PASS CHS/DMA transfer model:',normal,'vs 1152 single-sector reads');
