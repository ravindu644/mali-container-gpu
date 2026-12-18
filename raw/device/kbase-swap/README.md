# Hot swap of the patched kbase, Galaxy A16, 18 December 2026

`kbase-swap.sh` replaces the loaded `mali_kbase_mt6835.ko` with the patched one (kernel tree commit
`8fc369499`, pid namespace fix) without flashing: kill what uses the GPU, `stop`, `rmmod`, `insmod`, `start`.
It puts the stock module from `/vendor_dlkm/lib/modules` back if the patched one does not load, and it always
ends with `start`. Run it detached as root (`setsid sh kbase-swap.sh &`): adb dies with the framework.

> [!NOTE]
> `kbase-swap.sh` is the fixed script: it also stops the hardware composer, gralloc and the media and camera
> HALs. It worked on 18 December (`swap-log-v2.txt`). `kbase-swap-v1-panics.sh` stops only Android's UI and
> panicked twice; it is kept to show what not to do.

What happened with v1 (`swap-log.txt`, `last_kmsg.txt`):

1. `stop` brought the module's refcount from 63 to 0. `rmmod` and `insmod` both returned 0, and srcversion
   changed from `A73A36CAC5A6DA2CB172CB0` (stock) to `8BFA3AAB886FDEBE307A314` (patched).
2. During the probe: a WARN in `proc_register` from `proc_mkdir` in `MTKGPUQoS_setup` [mtk_gpu_qos], called
   by `kbase_platform_device_probe` (`last_kmsg.txt` line 9048). `mtk_gpu_qos` stayed loaded, so its `/proc`
   entry from the first probe still exists.
3. After `start`: RCU stall on CPU 1 with `composer@3.1` running there (line 14635), then soft lockups of
   `android.display` and `ch_zygote` in `smp_call_function_many_cond`, waiting on CPU 1 (lines 14662, 15197).
4. The hardware watchdog fired: `/data/vendor/aee_exp/db.fatal.01.HWT`, 22:59:39, and the phone rebooted.

The cause was found on 13 October 2026 (Claude memory note `mali-native-gpu-route2-a166p.md` in the
Droidspaces-OSS project): `stop` does not stop `vendor.hwcomposer-3-1`, which holds `sync_file` fences that
the old kbase made. A refcount of 0 does not count them. When one is closed after `rmmod`, its lock points
into the unloaded module. The swap that worked then stopped the composer, gralloc and the media and camera
HALs as well. The script of that day, `swap2.sh`, lived in a session scratchpad and was lost, so v2 was
rebuilt from the note on 18 December with this phone's service names. The `mtk_gpu_qos` WARN at probe came
again in the v2 run (dmesg of that boot), and the phone stayed up, so it is not what killed v1.

v2 on 18 December: refcount 29 before, 0 after stopping, `rmmod` and `insmod` 0, srcversion
`8BFA3AAB886FDEBE307A314`, Android back with refcount 21, no reboot. It is not persistent: a reboot loads
the stock module from `/vendor_dlkm/lib/modules` (erofs in `super`, `modules.load` line 49) again.

## First Mesa run in the container, 18 December 2026

With the patched kbase swapped in, Debian 13 in Droidspaces (GPU mode on, own pid namespace: the shell was
pid 606 there) ran `vulkaninfo` on lfdevs's `panvk_27.0.0-devel-20261025-r1_debian_trixie_arm64.tar.gz`
(sha256 `5c6a3007…`), installed in `/opt/lfdevs-panvk` with its own ICD file and selected with
`VK_DRIVER_FILES=/opt/lfdevs-panvk/icd.json`:

- `kbase: JM driver, uAPI version 11.38`, `gpu_id 0x90930010 … arch v9 model Mali-G57`, tiler heaps 2 x 512 MiB
- `deviceName = Mali-G57 MC2`, `driverName = panvk`, `apiVersion = 1.3.363`,
  `driverInfo = Mesa 27.0.0-devel (git-6b21d7dc74, 2026-12-05)`
- No "Failed to get pid pointer" in dmesg.

zenithblue's own glibc build (v26.3.1, sha256 `063bcf0c…`) does not load on Debian 13: it needs
`libSPIRV-Tools.so`, and Debian 13 ships SPIRV-Tools only as static libraries. It sits unused in
`/usr/local/lib64/libvulkan_panfrost.so` in the guest. lfdevs's package would overwrite Debian's own
`libvulkan_panfrost.so` and `00-mesa-defaults.conf` if untarred over `/`, so it was not.

## First frames, 18 December 2026

`../vkcube-zygone.sh`: Zygone (build 19ebe31) with Android's UI up, XFCE stopped, then in the container
`VK_DRIVER_FILES=/opt/lfdevs-panvk/icd.json vkcube --wsi wayland` on Zygone's socket for 25 s. "Selected GPU 0:
Mali-G57 MC2". Screenshots at 4, 8, 12 and 16 s (`../vkcube/`) show the cube at four angles with its texture
right, looked at. SurfaceFlinger kept pid 13831, crash counters clean. vgem was not loaded, so Zygone
offered no linux-dmabuf and frames went through wl_shm, a CPU copy. Frame rate not measured.

## Zero copy, 18 December 2026

NEURAX-FX's patches 0008 (Wayland frames as dma-heap dma-bufs over linux-dmabuf) and 0009 (vgem render
alias) on lfdevs's `dev/mali-main` (`6b21d7dc74`), built by lfdevs's own CI in the fork
ravindu644/mesa-for-android-container, branch `zygone/wayland-dmabuf` (`09bdae1`), pull request 1, run
50354954628, artifact `mesa_27.0.0-devel-09bdae1_debian_trixie_arm64` (sha256 `b9d58d75…`, the .so
`3049c45d…`). Installed in the guest at `/opt/neurax-panvk`. 0008 needed one hunk left out (code this tree
does not have), see the commit.

`../vkcube-dmabuf.sh dmabuf` on the A16, patched kbase and vgem loaded on Android's side, Zygone 19ebe31:
- vgem's node was not in the container (it started before vgem was loaded), so 0009 did nothing:
  "cannot open PANVK_KBASE_DRM_NODE=/dev/dri/renderD128".
- Still, Zygone's screen process held 8 `system`-heap dma-bufs (PanVK's swapchain), copied none of them,
  and SurfaceFlinger composed the layer `composition=DEVICE`: a hardware overlay, no copy anywhere.
- Screenshots (`../vkcube-dmabuf/`) show the cube turning with its texture right, looked at.
  SurfaceFlinger kept pid 13831, counters clean. PanVK cleans its imports before each submit
  ("dma-buf imports are not CPU-coherent").

So the client needs no DRM node at all. The one DRM dependency left is Zygone's own: it offers
linux-dmabuf only when Android's side has `/dev/dri/renderD128`, which vgem gave it here.
Not looked at: tearing, since Zygone does not wait on PanVK's fences on Mali.

## XFCE on the Mali, no VirGL, 18 December 2026

The fork's whole Mesa install (Zink, EGL, GLX, GBM, PanVK; `mesa_27.0.0-devel-09bdae1_debian_trixie_arm64`)
extracted to `/opt/mali-mesa` in the guest, its Vulkan manifest pointed there. Debian's own Mesa untouched.
Two systemd drop-ins, both in `../neurax-ci-09bdae1/`; delete them to go back to VirGL:

- `zygone-x.service.d/mali.conf` (`mali-x.conf`): `Xwayland :1 -fullscreen -noreset -shm`. Glamor on Zink
  (GBM on vgem's node, Zink, PanVK) crashed: NULL pointer in Zink's `submit_queue` on its submit thread.
  NEURAX-FX stopped at the same place ("GBM/vgem initialization and Xvfb acceleration diagnosis were
  stopped"). `-glamor none` is not an option of Xwayland 24.1.6.
- `zygone-xfce.service.d/mali.conf`: `GALLIUM_DRIVER=zink MESA_LOADER_DRIVER_OVERRIDE=zink
  LIBGL_KOPPER_DRI2=1` plus the library, driver, EGL and Vulkan paths. Without glamor there is no DRI3, and
  Zink's GLX fails ("Couldn't get GL visual config"); `LIBGL_KOPPER_DRI2=1` makes it present over DRI2.
  `LIBGL_ALWAYS_SOFTWARE=1` instead fails ("failed to create drisw screen").

Seen: in XFCE's X session, `glxinfo -B` gives `zink Vulkan 1.3(Mali-G57 MC2 (MESA_PANVK))`, OpenGL 4.2 core.
`glmark2 --fullscreen` at 1080x2244: build 101, texture 96, shading 96, refract 36 fps, score 81. Screenshots
(`../xfce-zink/`) show XFCE's panel with glmark2's texture and phong scenes, looked at. SurfaceFlinger kept
pid 13831, counters clean. Native Wayland GL (`glmark2-es2-wayland` on Zygone's socket, 800x600): OpenGL ES
3.1 on the same Zink, score 129.

## kbase with CONFIG_MALI_DMA_FENCE, 19 December 2026

Ravindu's kernel tree: `CONFIG_MALI_DMA_FENCE := y` in the mt6835 block of the kbase `Makefile`, and
`ccflags-$(CONFIG_MALI_DMA_FENCE) += -DCONFIG_MALI_DMA_FENCE` in `Kbuild-mtk-custom-env` (a kernel defconfig line
would not reach this module). The module (`mali_kbase_mt6835-dmafence-086FA1C9.ko` here, srcversion
`086FA1C9B72453EDBD994ED`) has `kbase_dma_fence_wait` and `kbase_dma_fence_add_reservation`; the earlier one had
only the `init` stub.

- First swap refused: refcount 2 with Android stopped, held by the container's Plasma Mobile (Zink on PanVK)
  through mappings, not file descriptors. Swap with `zygone-plasma-mobile` stopped: refcount 0, `rmmod` and
  `insmod` 0, Android back with no reboot.
- Android on it: crash counters clean, no kbase errors in dmesg, and Ravindu: "everything's fine. apps opens at
  the normal speed".
- On its own it changes nothing for the container: PanVK lists no external resources on its jobs yet.
