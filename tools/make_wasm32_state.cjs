'use strict';
/*
 * Build the browser fast-boot snapshot for the 32-bit NaN16 guest.
 *
 * v86's 32-bit JIT reaches the desktop in ~8 s on a phone.  A saved machine
 * state after the desktop and shell prompt are ready restores in well under a
 * second; the compressed state is ~650 KiB.  The page passes it as
 * `initial_state` and never replays BIOS, ATA, OTS or the rootfs seed.
 *
 * Usage: node tools/make_wasm32_state.cjs [docs/native64]
 * Requires: npm install --no-save --no-package-lock v86@0.5.473
 */
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const { V86 } = require('v86');

const root = path.resolve(__dirname, '..');
const outDir = path.resolve(process.argv[2] || path.join(root, 'docs/native64'));
const diskPath = path.join(outDir, 'system32.img');
const statePath = path.join(outDir, 'system32.state.gz');
const biosPath = path.join(outDir, 'seabios.bin');
const vgaBiosPath = path.join(outDir, 'vgabios.bin');
const runtimeDir = path.join(root, 'node_modules/v86/build');
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

function bufferOf(bytes) {
  return bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength);
}
function readBuffer(file) {
  return bufferOf(fs.readFileSync(file));
}
function options(disk, state) {
  return {
    wasm_path: path.join(runtimeDir, 'v86.wasm'),
    bios: { buffer: readBuffer(biosPath) },
    vga_bios: { buffer: readBuffer(vgaBiosPath) },
    boot_order: 0x321,
    fda: { buffer: bufferOf(disk.subarray(0, 1474560)) },
    hda: { buffer: bufferOf(disk) },
    hdb: { buffer: new ArrayBuffer(1474560) },
    memory_size: 512 * 1024 * 1024,
    vga_memory_size: 8 * 1024 * 1024,
    autostart: true,
    initial_state: state ? (state instanceof Uint8Array ? state : new Uint8Array(state)) : undefined,
  };
}
function terminal(vm) {
  const data = vm.read_memory(0x400000, 128 * 64 * 8);
  const view = new DataView(data.buffer, data.byteOffset, data.byteLength);
  const rows = [];
  for (let y = 0; y < 64; y++) {
    let line = '';
    for (let x = 0; x < 128; x++) {
      const ch = view.getUint32((y * 128 + x) * 8 + 2, true);
      line += ch >= 32 && ch < 127 ? String.fromCharCode(ch) : ' ';
    }
    rows.push(line.replace(/\s+$/, ''));
  }
  return rows.filter(Boolean).join('\n');
}
async function waitFor(fn, label, timeoutMs) {
  const end = Date.now() + timeoutMs;
  while (Date.now() < end) {
    if (fn()) return;
    await sleep(100);
  }
  throw new Error('timeout: ' + label);
}

(async () => {
  const disk = fs.readFileSync(diskPath);
  if (disk.length < 1474560 || disk[510] !== 0x55 || disk[511] !== 0xaa) {
    throw new Error(diskPath + ': not a bootable NaN/0S image');
  }
  for (const file of [biosPath, vgaBiosPath, path.join(runtimeDir, 'libv86.js'), path.join(runtimeDir, 'v86.wasm')]) {
    if (!fs.existsSync(file)) throw new Error(file + ': missing');
  }

  console.log('state: booting fast image to the shell prompt...');
  let serial = '';
  const vm = new V86(options(disk, undefined));
  vm.add_listener('serial0-output-byte', byte => { serial += String.fromCharCode(byte); });
  await waitFor(() => serial.includes('GUI READY'), 'GUI READY', 120000);
  await sleep(800);
  const state = await vm.save_state();
  const gz = zlib.gzipSync(Buffer.from(state), { level: 9 });
  fs.writeFileSync(statePath, gz);

  // Prove the exact constructor path the page uses: initial_state is restored
  // before autostart and the existing shell remains interactive.
  const restore = new V86(options(disk, state));
  await sleep(1200);
  if (!restore.is_running()) throw new Error('restored VM is not running');
  const text = terminal(restore);
  if (!text.includes('NANIX POSIX shell')) {
    throw new Error('restored terminal is missing the shell prompt:\n' + text.slice(0, 600));
  }
  await restore.destroy();
  await vm.destroy();

  for (const [src, dst] of [
    ['libv86.js', 'libv86-32.js'],
    ['v86.wasm', 'v86-32.wasm'],
    ['v86-fallback.wasm', 'v86-32-fallback.wasm'],
  ]) {
    const from = path.join(runtimeDir, src);
    if (fs.existsSync(from)) fs.copyFileSync(from, path.join(outDir, dst));
  }
  console.log('state: ' + statePath + ' raw=' + state.byteLength + ' gz=' + gz.length);
  console.log('state: restored terminal:\n' + text.split('\n').slice(-6).join('\n'));
})().catch(error => {
  console.error(error);
  process.exit(1);
});
