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
  await page.goto('http://127.0.0.1:8765/?diagnostics=1',{waitUntil:'domcontentloaded'});
  await page.waitForFunction(()=>{const s=document.querySelector('#serial').textContent;return s.includes('N64 OK')&&s.includes('NANIX SHELL READY')&&s.includes('NaN/0S BOOT');},{},{timeout:240000});
  const c=page.locator('#screen_container canvas');
  const snap=()=>c.evaluate(el=>{if(el.width!==1024||el.height!==768)return null;const d=el.getContext('2d').getImageData(60,40,560,320).data;let h=2166136261;const colors=new Set();let nonblack=0;for(let i=0;i<d.length;i+=4){const v=(d[i]<<16)|(d[i+1]<<8)|d[i+2];colors.add(v);if(v)nonblack++;h=Math.imul(h^v,16777619);}return [h,colors.size,nonblack];});
  // Mode set is not desktop ready. Keep the color gate and wait for the
  // raw guest's first complete desktop/Terminal draw after ATA startup.
  let a=null, ready=false;
  for(let i=0;i<60;i++){
    const s=await page.locator('#serial').textContent();
    a=await snap();
    const d=await page.evaluate(()=>window.native64Diagnostics?.());
    console.log('native boot sample',i,JSON.stringify({serial:s,frame:a,core:d}));
    if(s.includes('GUI READY\n')&&a&&a[1]>=4&&a[2]>=5000){ready=true;break;}
    await page.waitForTimeout(5000);
  }
  assert.ok(ready,'Native desktop must complete initialization and show >=4 actual VGA colors');
  assert.ok(a[1]>=4&&a[2]>=5000,'Native VGA must display desktop colors');

  console.log('Initial native terminal:', await page.evaluate(()=>window.native64Terminal()));
  await page.locator('#type').fill('help');await page.locator('#type').press('Enter');
  let changed=false, transcript='';
  for(let i=0;i<30;i++){
    await page.waitForTimeout(1000);
    const z=await snap();
    transcript=await page.evaluate(()=>window.native64Terminal());
    changed=changed||!!(z&&z[0]!==a[0]&&z[1]>=4);
    if(i%5===0)console.log('native input sample',i,JSON.stringify({transcript,core:await page.evaluate(()=>window.native64Diagnostics())}));
    const helpOk=transcript.includes('NANIX shell (phase 1.5)')||transcript.includes('commands:');
    if(changed&&transcript.includes('> help')&&helpOk)break;
  }
  assert.ok(changed,'Native Terminal must respond to PS/2 input');
  const helpOk=transcript.includes('NANIX shell (phase 1.5)')||transcript.includes('commands:');
  assert.ok(transcript.includes('> help')&&helpOk,'Native Terminal must execute help and emit the live shell help (NANIX shell or commands:)');
  console.log('Verified native terminal:',transcript);
  assert.deepEqual(errors,[]);
  console.log('PASS native x86-64 NaN core: BIOS, ATA, first desktop draw, VGA, serial and PS/2');
 }finally{
  console.log('SERIAL:',await page.locator('#serial').textContent().catch(()=>''));
  console.log('STATUS:',await page.locator('#status').textContent().catch(()=>''));
  await page.screenshot({path:'wasm64-evidence.png',fullPage:true}).catch(()=>{});
  await browser.close();
 }
})().catch(e=>{console.error(e);process.exitCode=1;});
