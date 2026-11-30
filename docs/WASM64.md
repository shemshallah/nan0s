# Native x86-64 browser target

The root Pages launcher boots the actual native `src/native/nan16_x64.nan` core and `src/gui/gui_sched_boot.nas` guest. It does not boot S1, a C runtime, or a JavaScript desktop.

- `tools/build_wasm64.sh` uses the same raw native GOLD and signed image layout as the native QEMU GUI gate. The 1.44 MiB boot window is separate from the 16 MiB IDE image with its writable snapshot area at LBA 16384.
- The browser uses the pinned long-mode v86_64 fork (c394574477b57eadfc859f593b4aecb08fa37cb6), local BIOS, real VGA and PS/2 devices, and 512 MiB emulated RAM.  The browser build uses a 640x480 desktop (QEMU/native product gate remains 1024x768) to cut v86 framebuffer traffic; the Terminal paints changed cells instead of repainting the whole window.
- The root launcher retains the previous mobile keyboard, function keys, zoom, fullscreen and native touch transport. No S1 memory mailbox is used by the browser.
- The native QEMU gate tests first startup and persistent reboot on copies of the published disks. The mobile Chromium gate requires only boot: native serial banners (`N64 OK`, `NANIX SHELL READY`, `NaN/0S BOOT`), `GUI READY`, and a 1024x768 VGA desktop. Keyboard/terminal command execution is a separate interaction test; it does not gate boot.
- Only after both gates pass does CI commit the native disk/runtime assets to docs/native64. Browser persistence across reload, compiler/replication, and full GUI interaction still require separate acceptance testing.
