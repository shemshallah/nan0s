'use strict';
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
(async()=>{
  const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
  try {
    for(const arch of ['x86','x64']) {
      const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
      const errors=[];page.on('pageerror',e=>errors.push(String(e)));
      const start=Date.now();
      try {
        await page.goto('http://127.0.0.1:8765/?diagnostics=1&cold=1&arch='+arch,{waitUntil:'domcontentloaded'});
        await page.waitForFunction(()=>document.querySelector('#serial').textContent.includes('NANIX SHELL READY'),{},{timeout:240000});
        const nativeMs=Date.now()-start;
        await page.waitForFunction(()=>document.querySelector('#serial').textContent.includes('GUI READY\n'),{},{timeout:300000});
        const desktopMs=Date.now()-start;
        const canvas=page.locator('#screen_container canvas:not(#term-overlay)');
        await page.waitForFunction(()=>{
          const c=document.querySelector('#screen_container canvas:not(#term-overlay)');
          if(!c||c.width<640||c.height<480)return false;
          const d=c.getContext('2d').getImageData(60,40,560,320).data;
          const colors=new Set();
          for(let i=0;i<d.length;i+=4)colors.add((d[i]<<16)|(d[i+1]<<8)|d[i+2]);
          return colors.size>=4;
        },{},{timeout:30000});
        assert.equal(await page.evaluate(()=>!!window.__nan0sStateRestored),false);
        assert.deepEqual(errors,[]);
        console.log('COLD BOOT',arch,JSON.stringify({nativeMs,desktopMs,visibleMs:Date.now()-start}));
        await page.screenshot({path:'boot-batch-'+arch+'.png'});
      } finally {console.log('SERIAL',arch,await page.locator('#serial').textContent().catch(()=>''));await page.close();}
    }
  } finally {await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
