# 10. What the community runs, and what we did, 18 December 2026

Started from clues Ravindu collected in Telegram chats. Every claim below was read in the named source on
18 December 2026, or seen on the lab phone that night. ✅ means read or seen, ⚠️ means a person said it in a
chat and nothing more was checked.

## The three routes people use

| Route | GL comes from | Who | Presents through |
|---|---|---|---|
| PanVK on kbase, OpenGL through Zink | Zink over PanVK | most people; the Exynos 850 Plasma screenshot ("Graphics Processor: zink Vulkan 1.3", KWin on X11, kernel 4.19) ⚠️ | X11: CPU readback and MIT-SHM, or a private raw dma-buf DRI3 request that needs a patched Termux:X11 ✅ |
| Panfrost (Gallium) on kbase, no Zink | Panfrost itself, "same idea as freedreno" on kgsl ⚠️ | SaicharanKandukuri, branch `research/pixel6a-panvk-v9-jm`: "Direct Panfrost OpenGL on Tensor G1", Mali-G78, JM, built `-Dplatforms=x11` only ✅; kawanakaiku/mesa-panfrost-kbase: Midgard T880 only, kbase UK 11.11 to 11.31 ✅ | X11 images, or a raw dma-buf GLX bridge with patched Termux:X11 (`PAN_KBASE_GL_DRI3=1`) ✅ |
| PanVK on kbase with Wayland dma-bufs | Zink over PanVK | NEURAX-FX on an MT6989 (Mali-G720, CSF): niri through Anland ✅ | Wayland linux-dmabuf from dma-heaps (debug patch 0008), vgem as the render node (0009) ✅ |

"zenithblue's actually works well enough with X11. For Wayland you need neurax's" ⚠️ (Telegram) matches the
sources: zenithblue's WSI on Linux has only the CPU paths, and 0008 is the Wayland dma-buf path ✅.

## Settings people use

- From a Telegram recipe ⚠️: `VK_ICD_FILENAMES=<panfrost_icd.aarch64.json>`, `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`,
  `PANVK_BC_MODE=lowmem`. Not needed by lfdevs's build on the A16: it enumerated the G57 without them ✅.
- SaicharanKandukuri ✅: `VK_DRIVER_FILES=...`, `WSI_X11_TERMUX=1` (Termux:X11 only), `PANVK_KBASE_DRI3=0` for
  MIT-SHM, `PANVK_KBASE_DRI3=raw` with a patched X server.
- NEURAX-FX's default on their MT6989, `/etc/opt/mt6989/graphics.env` ✅:
  `MESA_LOADER_DRIVER_OVERRIDE=zink`, `GALLIUM_DRIVER=zink`, `VK_LOADER_DRIVERS_SELECT=panvk-kbase.json`,
  `LIBGL_DRIVERS_PATH=/opt/panvk/current/lib64/dri`, `GBM_BACKENDS_PATH=/opt/panvk/current/lib64/gbm`.
  With it, "Fresh Xvfb glamor + Picom GLX + glxgears: Zink / Mali-G720 / MESA_PANVK; accelerated OpenGL 4.6" ✅.

- A friend's XFCE-on-X11 recipe ⚠️: only the Vulkan ICD variable and `GALLIUM_DRIVER=zink`. Tried on the A16 ✅,
  in XFCE's Xwayland session (`-shm`, so no DRI3): it works, and it is faster. glmark2 `--fullscreen` at 1080x2244:

  | Environment | build | texture | shading | refract | score |
  |---|---|---|---|---|---|
  | `GALLIUM_DRIVER=zink` | 186 | 148 | 123 | 44 | **124** |
  | plus `MESA_LOADER_DRIVER_OVERRIDE=zink LIBGL_KOPPER_DRI2=1` | 100 | 97 | 99 | 36 | 82 |

  `MESA_LOADER_DRIVER_OVERRIDE=zink` alone breaks GLX here ("DRI3 not available", "Couldn't get GL visual
  config"): it forces the DRI3 path. Without it, Mesa's software GLX loader picks Zink from `GALLIUM_DRIVER`.
  XFCE's drop-in now uses the short set.

## What we did on the A16, against that

Done and seen: PanVK (lfdevs's build) in a Droidspaces container with the patched kbase; vkcube through Zygone;
0008 and 0009 built by lfdevs's CI in ravindu644/mesa-for-android-container; vkcube as dma-bufs with
`composition=DEVICE`; glmark2-es2 on Zygone's Wayland socket (OpenGL ES 3.1, Zink); XFCE with GL apps on the
Mali (OpenGL 4.2, Zink, `LIBGL_KOPPER_DRI2=1`, Xwayland `-shm`). See `raw/device/kbase-swap/README.md`.

Where we differ from the people above:

1. **Our X server draws on the CPU, like theirs.** Termux:X11 does, and Xwayland `-shm` does here. GL apps
   render on the Mali either way. So this was not a mistake, it is the X11 state of the art.
2. **Glamor crashed for us and works for NEURAX-FX.** Ours: Xwayland, Zink, PanVK JM v9, a NULL pointer in Zink's
   `submit_queue`. Theirs: Xvfb on CSF v12, with their debug patches 0002 to 0006 and 0010, which our fork does
   not carry. 0004 frees kbase sync-file waiters on signal and reset; it was written after Xvfb ran out of file
   descriptors on sync files. Whether one of them is our crash is not known.
3. **Nobody runs a GPU-composited Wayland desktop on JM v9 yet** that we found. NEURAX-FX's is CSF. A KWin or
   labwc session on Zink with dma-bufs through Zygone would be the first, and it needs GBM on the render node,
   the same path glamor takes.

## 19 December: glamor and KWin on the Mali, with a Zink fix

Seen on the A16 ✅ (Debian 13 from the M14, GPU mode on, patched kbase, vgem on Android's side):

- **The glamor crash was a Zink bug.** At flush Zink makes one exportable semaphore per exported dma-buf and
  skips the ones that fail; at submit it reads one per export anyway (`zink_batch.c` `submit_queue()`, also
  in upstream main). PanVK on kbase cannot export a semaphore, so the array was NULL. Fix in the fork,
  `zink: do not import export semaphores that were never made` (build `b3127d9`, CI run 50363153364).
- With it, **Xwayland's glamor runs on Zink**: `glxinfo` over DRI3 gives `zink Vulkan 1.3(Mali-G57 MC2
  (MESA_PANVK))`, OpenGL 4.2 core; glmark2 `--fullscreen` 72 to 73 fps.
- **Plasma Mobile's KWin composites on the Mali**: KWin's support information says "Compositing Type: OpenGL",
  the Zink renderer above. Its frames are `system`-heap dma-bufs; Zygone copied none and SurfaceFlinger put the
  layer on a hardware overlay (`composition=DEVICE`). Screenshot looked at. Drop-in:
  `raw/neurax-ci-b3127d9/mali-plasma.conf`. NEURAX's 0002, 0003, 0004 (ported) are in the same build.

## 19 December: why Plasma on the Mali felt slow, and the fix

Seen on the A16 ✅, glmark2-es2-wayland `--fullscreen` as a client of Plasma Mobile's KWin, everything on Zink over
PanVK:

| PanVK build | glmark2 under KWin | `kwin_wayland` CPU | kernel time | Picture |
|---|---|---|---|---|
| b3127d9, default import cleaning | 16 fps | 100 % | 340 % | correct |
| b3127d9, `PANVK_KBASE_IMPORT_SYNC=0` | 119 / 105 fps | 47 % | 203 % | Ravindu: "broken, white artifacts, tearing" |
| ae23b9e, cleaning only CPU-mapped imports | 73 / 71 fps | 60 % | 181 % | Ravindu: "silky smooth. no artifacts whatsoever" |

- The cause, read in code by a subagent: zenithblue's kbase backend put every non-coherent dma-buf import on a
  list and cleaned each whole buffer (`DMA_BUF_IOCTL_SYNC`, a cache clean of about 10 MiB per 1080x2400
  buffer) before every submit. KWin imports every window. The kernel already cleans at import, when kbase maps
  the dma-buf (`system_heap.c:396-412`, no `DMA_ATTR_SKIP_CPU_SYNC`).
- What really needs cleaning: Zink enables `memoryMapPlaced`, so its HOST_COHERENT uploads come from the cached
  `system` heap and are written through the CPU's cache. That is what went stale with the cleaning off.
- `ae23b9e` lists a buffer only once this process maps it (`bo_mmap`). `0319335` then takes HOST_COHERENT memory
  from `system-uncached` on JM too, as CSF already did, which needs no cleaning at all.
- The M14 had a cousin of this in Freedreno on kgsl (`DMD_VA_BO_SYNC=0`), but there switching the flush off
  showed no glitches.

## 19 December: the GPU clock is the limit, not the stack

Seen on the A16 ✅. The stack: kbase with `CONFIG_MALI_DMA_FENCE`, Mesa fork build `bf8ea4d` (fence atom and
`PANVK_KBASE_EXTRES=1`, no Zink wait, no semaphore retry spam). Dolphin dragged in a circle on full Plasma 6.3.6,
13 s, measured as two halves (`raw/device/bench-a16.sh`):

| GPU clock | fps | gaps over 2 refreshes |
|---|---|---|
| MediaTek's governor (GED), stays mostly at 390 MHz | 52 / 54 | 3 / 3 |
| `IPower setMode(EXPENSIVE_RENDERING, true)` | 52 / 50 | 8 / 8 |
| pinned at 1072 MHz (`/proc/gpufreqv2/fix_target_opp_index` 0) | 87 / 85 | 0 / 0 |

- `/sys/kernel/ged/hal/gpu_utilization` reads `0 0 100` while KWin renders continuously, so GED never raises the clock.
- Black flashes are gone with the fences (Ravindu). With the clock pinned: "plasma mobile feels smoother than before".
- The M14 (Adreno, kgsl) showed the same symptom on 18 December (320 or 465 MHz under KWin). So the cause is
  being looked for across SoCs, not only MediaTek.

## 19 December: Panfrost GL directly on kbase, first run

SaicharanKandukuri's tree (`research/pixel6a-panvk-v9-jm`) plus a port of MediaTek's 72-byte atom with
`frame_nr`, made by a subagent from the A16 kernel's `mali_base_jm_kernel.h:687-705` and the stride check in
`mali_kbase_jd.c:1232-1276` (commit `cbf4319`, fork ravindu644/tensor-g1-proot-gpu, CI run 50364075760,
installed at `/opt/panfrost-kbase`). Seen on the A16 ✅:

- `kbase: MediaTek JM atom layout (frame_nr), stride 72`; `glxinfo`: "Mali-G57 MC2 (Panfrost)", accelerated,
  OpenGL 3.1 core. `glxgears` 578 fps. Kernel log: only "Unknown ioctl 0xc010640c nr:12" twice. SurfaceFlinger
  kept its pid.
- glmark2 `--fullscreen` in Xwayland `-shm` (no DRI3), same scenes as Zink:

  | Driver | build | texture | shading | refract | score |
  |---|---|---|---|---|---|
  | Panfrost GL on kbase | 32 | 31 | 31 | 18 | 27 |
  | Zink on PanVK | 184 | 148 | 121 | 38 | 121 |

- The screenshot shows the texture right, and a tear about a third of the way down. Panfrost's flat ~31 fps
  points at its X11 image fallback (each frame through the CPU), not the GPU. The fast path,
  `PAN_KBASE_GL_DRI3=1`, needs a patched X server (README). Not tried: Panfrost with DRI3 on glamor Xwayland.

## 19 December: the Galaxy S10 5G (Exynos 9820, Mali-G76 MC12, Bifrost v7)

His ExtremeKernel 4.14.356, kbase r38p1 (UK 11.35), no DRM, no dma-heap (ION only), no `CONFIG_MALI_DMA_FENCE`.
XFCE through Zygone `main` (823173f), Android's UI up, Xwayland `-shm`. Seen ✅:

- PanVK (build 10, `1ccbc93`) opens the G76 with `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1`: Vulkan 1.3, stock 56-byte
  atom, ION system heap, `VK_EXT_external_memory_dma_buf` and `VK_EXT_image_drm_format_modifier`.
- `vkcube --wsi xcb` draws the textured cube right. `--wsi wayland` aborts at swapchain creation: Zygone offers no
  `linux-dmabuf` without a render node (branch `no-render-node`, not merged).
- Zink on PanVK v7 is broken: glxgears draws a black window at 116 fps; with `LIBGL_KOPPER_DRI2=1` only a piece of
  one gear. `ZINK_DESCRIPTORS=lazy`, `ZINK_DEBUG=nobgc`, `MESA_GL_VERSION_OVERRIDE=3.3` change nothing.
- Panfrost GL on kbase (`f3ef883`) works: "Mali-G76 MC12 (Panfrost)", OpenGL 3.1, glxgears drawn right at 192 to
  200 fps, no kbase errors. XFCE's drop-in now uses it (`zygone-xfce.service.d/mali.conf`).
- Zygone's floor: `gpu_min_clock` 702000 held while gears were shown, 156000 back after. With Zink's black frames
  nothing on screen changed, so the floor stayed down, as it should.
- The power HAL takes `setBoost(INTERACTION)` but `gpu_min_clock` does not move for it.

Later the same night, on ExtremeKernel `f27843fe7` (`CONFIG_DRM`, render-only vgem by davliks' two commits,
`CONFIG_MALI_DMA_FENCE`), seen ✅:

- Zink's empty draws on Bifrost were the CPU cache: the S10 has no uncached heap, so every host-visible BO is
  cached ION memory and the clean before each submit was off on v7. A small EGL test (`raw/device/zink-probe.c`)
  lost 1 to 5 of 6 draws a run; with the clean, 0 in 10. Fixed in the fork, build 11 (`5c22007`): on by
  default when no heap is uncached. glxgears on Zink in XFCE then draws right at 383 fps with
  `LIBGL_KOPPER_DRI2=1`; without it the X11 window stays black (not looked into).
- KWin 6.3.6 composites on Zink: "zink Vulkan 1.3(Mali-G76 MC12 (MESA_PANVK))", Plasma on the panel.
  Dolphin drag 55.0 / 55.7 fps on the 60 Hz panel through Zygone's copy path.
- Zygone copies there because Samsung's gralloc3 pads every RGB buffer (rows to 16, plus 256 bytes, plus 512
  when the width is not a multiple of 128, to a page) and maps it at that size (`raw/s10-gralloc/`). The
  fork's build 12 (`fdde9c0`) pads exported linear images that way with `PANVK_EXYNOS_GRALLOC_SIZE=1`: then
  KWin's buffers go to the display without a copy, but at 43.8 / 44.4 fps, 64 % one refresh apart. Android
  gave each buffer back about 26 ms after the next was handed over; Zygone waited 6 times in 481 frames, and
  KWin's pool is unbounded (`eglswapchain.cpp` allocates when none is free). Cause not found; the S10 is back
  on the copy path (the switch is not in its drop-in).

## Next steps, in order

1. Add NEURAX-FX's 0002, 0003, 0004, 0006 and 0010 to the fork's branch, let CI build it, and try glamor again.
2. If glamor works: a Plasma Wayland session on Zink, frames as dma-bufs through Zygone.
3. Direct Panfrost GL on the G57: SaicharanKandukuri's G78 branch is the same architecture (v9 JM), but X11 only
   and built for one GPU. Larger work.

## Sources

- github.com/NEURAX-FX/panvk-kbase-android, `patches/debug/README.md` and patches 0002 to 0010, main and
  `debug/wayland-shm-readback`
- github.com/zenithblue-oss/panvk-kbase-android, README
- github.com/lfdevs/mesa-for-android-container, branch `dev/mali-main` and its `build-check.yml`
- github.com/SaicharanKandukuri/tensor-g1-proot-gpu, README on `research/pixel6a-panvk-v9-jm`
- github.com/kawanakaiku/mesa-panfrost-kbase, README
- Telegram screenshots Ravindu shared on 18 December 2026 (not checked further)
