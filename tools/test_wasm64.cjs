'use strict';
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const fs=require('node:fs');
const zlib=require('node:zlib');
const path=require('node:path');

async function bootArch(browser, arch, warm=false) {
  const page=await browser.newPage({viewport:{width:393,height:852},isMobile:true,hasTouch:true});
  const errors=[];
  const diskRequests=[];
  page.on('pageerror',e=>{errors.push(String(e));console.error(e);});
  page.on('console',m=>{if(m.type()==='error')console.error(m.text());});
  page.on('response',r=>{
    const u=r.url();
    if(u.includes('system32.img')||u.includes('system64.img')||u.includes('system32.state')||u.includes('system64.state')) diskRequests.push({url:u,status:r.status()});
  });
  const disk=arch==='x64'?'system64':'system32';
  const started=Date.now();
  try{
    const url='http://127.0.0.1:8765/?diagnostics=1'+(arch==='x64'?'&arch=x64'+(warm?'':'&cold=1'):'');
    await page.goto(url,{waitUntil:'domcontentloaded'});
    console.log('BOOT TIMING',arch,warm?'restore':'cold/default','HTML ms',Date.now()-started);
    await page.waitForFunction(()=>{
      if(window.__nan0sStateRestored)return true;
      const s=document.querySelector('#serial').textContent;
      return s.includes('N64 OK')&&s.includes('NANIX SHELL READY')&&s.includes('NaN/0S BOOT');
    },{},{timeout:240000});
    console.log('BOOT TIMING',arch,warm?'restore':'cold/default','native banner/restore ms',Date.now()-started);
    const c=page.locator('#screen_container canvas:not(#term-overlay)');
    const snap=()=>c.evaluate(el=>{if(el.width<640||el.height<480)return null;const d=el.getContext('2d').getImageData(60,40,560,320).data;let h=2166136261;const colors=new Set();let nonblack=0;for(let i=0;i<d.length;i+=4){const v=(d[i]<<16)|(d[i+1]<<8)|d[i+2];colors.add(v);if(v)nonblack++;h=Math.imul(h^v,16777619);}return [h,colors.size,nonblack];});
    // Mode set is not desktop ready. Keep the color gate and wait for the
    // raw guest's first complete desktop/Terminal draw after ATA startup.
    let a=null, ready=false;
    const deadline=Date.now()+300000;
    for(let i=0;Date.now()<deadline;i++){
      const s=await page.locator('#serial').textContent();
      a=await snap();
      const d=await page.evaluate(()=>window.native64Diagnostics?.());
      const restored=await page.evaluate(()=>!!window.__nan0sStateRestored);
      if(i%20===0) console.log('native boot sample',arch,i,JSON.stringify({restored,serial:s,frame:a,core:d}));
      if((restored||s.includes('GUI READY\n'))&&a&&a[1]>=4&&a[2]>=5000&&d?.frameProtocol===0x4652414D&&d?.presentation?.presented>0){ready=true;break;}
      await page.waitForTimeout(250);
    }
    assert.ok(ready,'Native desktop must complete initialization and show >=4 actual VGA colors');
    assert.ok(a[1]>=4&&a[2]>=5000,'Native VGA must display desktop colors');
    console.log('BOOT TIMING',arch,warm?'restore':'cold/default','completed VGA desktop ms',Date.now()-started);

    // Boot gate: reaching the native desktop is success.  Keyboard/terminal
    // command execution is a separate interaction test and must not block boot.
    const terminal=await page.evaluate(()=>window.native64Terminal());
    console.log('Initial native terminal ('+arch+'):', terminal);
    assert.match(terminal,/NANIX POSIX shell/, 'native state must contain the shell prompt');
    if(arch==='x64' && !warm){
      await page.waitForFunction(()=>window.native64Diagnostics().frameBusy===0,{},{timeout:15000,polling:50});
      assert.equal(await page.evaluate(()=>!!window.__nan0sStateRestored),false,'cold gate must boot actual disk');
      const packed=await page.evaluate(()=>window.native64SaveState());
      const gz=Buffer.from(packed.gzip,'base64');
      assert.ok(packed.rawBytes>1024 && gz.length>1024,'native x64 snapshot must not be empty');
      const state=zlib.gunzipSync(gz);
      assert.equal(state.length,packed.rawBytes,'snapshot gzip round-trip');
      assert.equal(state.readInt32LE(0),-2039052682,'snapshot header must match launcher');
      fs.writeFileSync(path.join(__dirname,'../docs/native64/system64.state.gz'),gz);
      console.log('x64 snapshot bytes',packed.rawBytes,'gzip',gz.length);
    }
    if(arch==='x64' && warm){
      assert.equal(await page.evaluate(()=>!!window.__nan0sStateRestored),true,'x64 must restore, not fall back to cold boot');
      assert.ok(diskRequests.some(r=>/system64\.state\.gz\?/.test(r.url)&&r.status===200),'x64 must fetch its own verified machine state');
    }
    // Tap the already focused Terminal body. Prove that the guest receives
    // the press, then assert that neither desktop nor window is repainted.
    // A periodic clock update can start between two Playwright calls.
    // Sample the actual idle boundary, rather than assuming it is permanent.
    const idle=await page.waitForFunction(()=>{const d=window.native64Diagnostics();return d.frameBusy===0?d:false;},{},{timeout:15000,polling:50});
    const before=await idle.jsonValue();
    assert.equal(before.guiMagic,0x4E363447,'guest diagnostics mailbox');
    assert.ok(before.fullPaints>0,'desktop paint counter initialized');
    assert.equal(before.frameProtocol,0x4652414D,'native guest presentation protocol');
    assert.ok(before.presentation && before.presentation.presented>0,'completed native VGA pixels presented');
    assert.equal(before.frameBusy,0,'native desktop reached a completed transaction');
    await page.locator('#zoom-fit').click();
    await c.evaluate(el=>el.scrollIntoView({block:'center',inline:'center'}));
    const tap=await c.evaluate(el=>{const b=el.getBoundingClientRect();return {x:b.left+140*b.width/el.width,y:b.top+120*b.height/el.height};});
    console.log('TOUCH TARGET',arch,JSON.stringify(tap),await page.evaluate(p=>document.elementFromPoint(p.x,p.y)?.outerHTML.slice(0,180),tap));
    await page.touchscreen.tap(tap.x,tap.y);
    try { await page.waitForFunction(n=>window.native64Diagnostics().touchPresses>n,before.touchPresses,{timeout:10000}); }
    catch(e) { console.log('TOUCH FAILURE',arch,JSON.stringify(await page.evaluate(()=>window.native64Diagnostics()))); throw e; }
    const after=await page.evaluate(()=>window.native64Diagnostics());
    assert.equal(after.fullPaints,before.fullPaints,'focused touch must not redraw desktop');
    assert.equal(after.windowPaints,before.windowPaints,'focused touch must not redraw window');
    console.log('PASS focused touch without repaint',arch,JSON.stringify({before,after}));
    await page.locator('#function-keys button[data-code="59"]').click();
    await page.waitForFunction(()=>window.native64Diagnostics().topKind===9,{},{timeout:30000});
    const apps=await page.evaluate(()=>window.native64Diagnostics());
    assert.equal(apps.visibleWindows,before.visibleWindows+1,'F1 opens one application browser');
    await page.locator('#function-keys button[data-code="59"]').click();
    await page.waitForTimeout(500);
    assert.equal(await page.evaluate(()=>window.native64Diagnostics().visibleWindows),apps.visibleWindows,'F1 must not duplicate app browser');
    console.log('PASS native F1 singleton application browser',arch);
    // Bottom-dock regression: after an earlier slot closes, a visible tab
    // index must still raise the matching live window. The old code passed
    // the visible index straight to the stable-slot path and did nothing.
    const dims = await c.evaluate(el => ({w: el.width, h: el.height}));
    const guestTap = async (gx, gy) => {
      const box = await c.boundingBox();
      await page.touchscreen.tap(
        box.x + (gx + 0.5) * box.width / dims.w,
        box.y + (gy + 0.5) * box.height / dims.h
      );
    };
    const topState = () => page.evaluate(() => window.native64Diagnostics());
    const waitTop = kind => page.waitForFunction(
      k => window.native64Diagnostics().topKind === k, kind, {timeout:30000, polling:50});
    const appx = Math.floor((dims.w - 320) / 2);
    // APPS is open and raised by the singleton check above. Tap row 5.
    await guestTap(appx + 40, 122);
    await waitTop(4);
    assert.equal((await topState()).visibleWindows, before.visibleWindows + 1,
      'selecting Settings dismisses APPS before opening it');
    // F1 must open a fresh app browser after the selection dismissed the
    // previous one; closing it leaves Terminal and Settings.
    await page.locator('#function-keys button[data-code="59"]').click();
    await waitTop(9);
    assert.equal((await topState()).visibleWindows, before.visibleWindows + 2,
      'F1 opens a fresh application browser');
    await guestTap(appx + 320 - 18, 50);
    await waitTop(4);
    assert.equal((await topState()).visibleWindows, before.visibleWindows + 1,
      'closing APPS leaves Terminal and Settings');
    // Raise Terminal from visible tab 0, then raise Settings from visible
    // tab 1. Slot 1 is dead now, so this is the stale-index regression.
    await guestTap(144 + 50, dims.h - 12);
    await waitTop(0);
    await guestTap(144 + 110 + 50, dims.h - 12);
    await waitTop(4);
    console.log('PASS native dock tab maps through live slots',arch);
    assert.deepEqual(errors,[]);
    if(arch==='x86'){
      assert.ok(diskRequests.some(r=>/system32\.state\.gz\?/.test(r.url)&&r.status===200),
        'fast browser must load the desktop snapshot');
    }else{
      assert.ok(diskRequests.some(r=>/system64\.img\.gz\?/.test(r.url)&&r.status===200),
        'x86-64 browser must load the compressed disk image');
    }
    assert.ok(!diskRequests.some(r=>new RegExp(disk+'\\.img\\?').test(r.url)),
      'browser must not download the uncompressed '+disk+' disk');
    console.log('BROWSER READY ('+arch+') '+((Date.now()-started)/1000).toFixed(2)+'s');
    return await c.evaluate(el=>({w:el.width,h:el.height}));
  }finally{
    console.log('SERIAL ('+arch+'):',await page.locator('#serial').textContent().catch(()=>''));
    console.log('STATUS ('+arch+'):',await page.locator('#status').textContent().catch(()=>''));
    await page.screenshot({path:'wasm64-evidence-'+arch+(warm?'-restored':'')+'.png',fullPage:true}).catch(()=>{});
    await page.close();
  }
}

(async()=>{
  const browser=await chromium.launch({headless:true,args:['--no-sandbox']});
  try{
    const failures=[];
    for(const [arch,warm] of [['x86',false],['x64',false],['x64',true]]) {
      try {const result=await bootArch(browser,arch,warm); console.log('PASS native browser',arch,warm?'warm':'default/cold',result);}
      catch(e){console.error('FAIL native browser',arch,warm,e);failures.push(arch+(warm?'-warm':'-default/cold'));}
    }
    assert.deepEqual(failures,[],'All independent browser gates must pass before publication');
  }finally{
    await browser.close();
  }
})().catch(e=>{console.error(e);process.exitCode=1;});
