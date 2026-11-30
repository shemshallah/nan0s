'use strict';
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
(async()=>{
 const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
 const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
 const errors=[];
 page.on('pageerror',e=>{errors.push(String(e));console.error(e);});
 page.on('console',m=>{if(m.type()==='error')console.error(m.text());});
 try{
  await page.goto('http://127.0.0.1:8765/',{waitUntil:'domcontentloaded'});
  await page.waitForFunction(()=>{const s=document.querySelector('#serial').textContent;return s.includes('N64 OK')&&s.includes('NANIX SHELL READY')&&s.includes('NaN/0S BOOT');},{},{timeout:240000});
  await page.waitForFunction(()=>{const c=document.querySelector('#screen_container canvas');return c&&c.width===1024&&c.height===768&&getComputedStyle(c).display!=='none';},{},{timeout:60000});
  const c=page.locator('#screen_container canvas');
  const snap=()=>c.evaluate(el=>{const d=el.getContext('2d').getImageData(60,40,560,320).data;let h=2166136261;const colors=new Set();for(let i=0;i<d.length;i+=4){const v=(d[i]<<16)|(d[i+1]<<8)|d[i+2];colors.add(v);h=Math.imul(h^v,16777619);}return [h,colors.size];});
  await page.waitForTimeout(2000);
  const a=await snap();assert.ok(a[1]>=4,'Native VGA must display desktop colors');
  await page.locator('#type').fill('help');await page.locator('#type').press('Enter');
  await page.waitForTimeout(3000);
  const b=await snap();assert.notEqual(b[0],a[0],'Native Terminal must respond to PS/2 input');
  assert.deepEqual(errors,[]);
  console.log('PASS native x86-64 NaN core: BIOS, ATA, VGA, serial and PS/2');
 }finally{
  console.log('SERIAL:',await page.locator('#serial').textContent().catch(()=>'')); 
  console.log('STATUS:',await page.locator('#status').textContent().catch(()=>''));
  await page.screenshot({path:'wasm64-evidence.png',fullPage:true}).catch(()=>{});
  await browser.close();
 }
})().catch(e=>{console.error(e);process.exitCode=1;});
