'use strict';
const assert=require('node:assert/strict');
const {chromium}=require('playwright');

async function bootArch(browser, arch) {
  const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
  const errors=[];
  const diskRequests=[];
  page.on('pageerror',e=>{errors.push(String(e));console.error(e);});
  page.on('console',m=>{if(m.type()==='error')console.error(m.text());});
  page.on('response',r=>{
    const u=r.url();
    if(u.includes('system32.img')||u.includes('system64.img')) diskRequests.push({url:u,status:r.status()});
  });
  const disk=arch==='x64'?'system64':'system32';
  try{
    const url='http://127.0.0.1:8765/?diagnostics=1'+(arch==='x64'?'&arch=x64':'');
    await page.goto(url,{waitUntil:'domcontentloaded'});
    await page.waitForFunction(()=>{const s=document.querySelector('#serial').textContent;return s.includes('N64 OK')&&s.includes('NANIX SHELL READY')&&s.includes('NaN/0S BOOT');},{},{timeout:240000});
    const c=page.locator('#screen_container canvas');
    const snap=()=>c.evaluate(el=>{if(el.width<640||el.height<480)return null;const d=el.getContext('2d').getImageData(60,40,560,320).data;let h=2166136261;const colors=new Set();let nonblack=0;for(let i=0;i<d.length;i+=4){const v=(d[i]<<16)|(d[i+1]<<8)|d[i+2];colors.add(v);if(v)nonblack++;h=Math.imul(h^v,16777619);}return [h,colors.size,nonblack];});
    // Mode set is not desktop ready. Keep the color gate and wait for the
    // raw guest's first complete desktop/Terminal draw after ATA startup.
    let a=null, ready=false;
    for(let i=0;i<60;i++){
      const s=await page.locator('#serial').textContent();
      a=await snap();
      const d=await page.evaluate(()=>window.native64Diagnostics?.());
      console.log('native boot sample',arch,i,JSON.stringify({serial:s,frame:a,core:d}));
      if(s.includes('GUI READY\n')&&a&&a[1]>=4&&a[2]>=5000){ready=true;break;}
      await page.waitForTimeout(5000);
    }
    assert.ok(ready,'Native desktop must complete initialization and show >=4 actual VGA colors');
    assert.ok(a[1]>=4&&a[2]>=5000,'Native VGA must display desktop colors');

    // Boot gate: reaching the native desktop is success.  Keyboard/terminal
    // command execution is a separate interaction test and must not block boot.
    console.log('Initial native terminal ('+arch+'):', await page.evaluate(()=>window.native64Terminal()));
    assert.deepEqual(errors,[]);
    assert.ok(diskRequests.some(r=>new RegExp(disk+'\\.img\\.gz\\?').test(r.url)&&r.status===200),
      'browser must load the compressed '+disk+' disk image');
    assert.ok(!diskRequests.some(r=>new RegExp(disk+'\\.img\\?').test(r.url)),
      'browser must not download the uncompressed '+disk+' disk');
    return await c.evaluate(el=>({w:el.width,h:el.height}));
  }finally{
    console.log('SERIAL ('+arch+'):',await page.locator('#serial').textContent().catch(()=>''));
    console.log('STATUS ('+arch+'):',await page.locator('#status').textContent().catch(()=>''));
    await page.screenshot({path:'wasm64-evidence-'+arch+'.png',fullPage:true}).catch(()=>{});
    await page.close();
  }
}

(async()=>{
  const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
  try{
    const fast=await bootArch(browser,'x86');
    console.log('PASS native 32-bit NaN16 browser core: BIOS, ATA, desktop, VGA and serial at '+fast.w+'x'+fast.h);
    const x64=await bootArch(browser,'x64');
    console.log('PASS native x86-64 NaN core: BIOS, ATA, desktop, VGA and serial at '+x64.w+'x'+x64.h);
  }finally{
    await browser.close();
  }
})().catch(e=>{console.error(e);process.exitCode=1;});
