# Native x86-64 browser target

The root Pages launcher boots the actual native `src/native/nan16_x64.nan` core and `src/gui/gui_sched_boot.nas` guest. It does not boot S1, a C runtime, or a JavaScript desktop.

- `tools/build_wasm64.sh` uses the same raw native GOLD and signed image layout as the native QEMU GUI gate. The 1.44 MiB boot window is separate from the 16 MiB IDE image with its writable snapshot area at LBA 16384.
- The browser uses the pinned long-mode v86_64 fork (c394574477b57eadfc859f593b4aecb08fa37cb6), local BIOS, real VGA and PS/2 devices, and 512 MiB emulated RAM.
- The root launcher retains the previous mobile keyboard, function keys, zoom, fullscreen and native touch transport. No S1 memory mailbox is used by the browser.
- The native QEMU gate tests first startup and persistent reboot on copies of the published disks. The mobile Chromium gate requires the native N64 OK and shell serial banners, a 1024x768 VGA framebuffer, a Terminal response to PS/2, and the live shell help text (`NANIX shell (phase 1.5)` or the legacy `commands:` marker). It does not freeze unrelated help wording.
- Only after both gates pass does CI commit the native disk/runtime assets to docs/native64. Browser persistence across reload, compiler/replication, and full GUI interaction still require separate acceptance testing.
