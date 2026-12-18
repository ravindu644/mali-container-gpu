# 8. The lab phone: Galaxy A16 5G

Everything in the first sections was read from the phone over adb on 6 December 2026, without writing to it. One test on 7 December did write to it and is described in its own section below. Raw output is in `raw/device/`.

## What it is

| | |
|---|---|
| Model | Samsung SM-A166P (`a16xm`) |
| Chip | MediaTek MT6835 |
| Android | 15, SDK 35, vendor API level 33 |
| Kernel | 5.15.178, GKI `android13`, custom build |
| SELinux | Enforcing |
| GPU | Mali-G57, 2 cores, revision r0p1, product ID `0x9093` |
| Device tree name | `mediatek,mali`, `arm,mali-valhall` |
| Kernel driver | `mali_kbase_mt6835`, release **r38p1-01eac0**, "UK version 11.38" |
| Job interface | JM (three job slots, `js_*` files in sysfs) |
| Vendor Vulkan | 1.3.219, driver string `v1.r38p1-01eac0` |
| Vendor OpenGL ES | 3.2 (`ro.opengles.version` 196610) |

## Device nodes

- **`/dev/mali0`** is `crw-rw-rw-`, owner `system:graphics`, SELinux type `gpu_device`. Any user can open it, as far as file permissions go.
- **`/dev/dri/card0`** exists and belongs to `mediatek-drm`, the display driver. It is `crw-rw----`, `system:system`.
- **There is no render node.** No `/dev/dri/renderD*`. Mesa's normal device discovery, which looks for render nodes, finds nothing on this phone.
- **`/dev/dma_heap/system`** and `system-uncached` exist, world readable. These are what the Mesa forks use for swapchain buffers.
- `/dev/ion` does not exist.

## Kernel configuration

From `/proc/config.gz`:

- `CONFIG_DRM_PANFROST` is not set.
- `CONFIG_DRM_GEM_SHMEM_HELPER=y` and `CONFIG_IOMMU_IO_PGTABLE_LPAE=y`, two things panfrost needs, are built in.
- `CONFIG_UDMABUF` is not set. Kumquat's zero-copy path needs it.
- `CONFIG_DRM_VIRTIO_GPU` and `CONFIG_DRM_VGEM` are not set.
- `CONFIG_SYNC_FILE=y`, `CONFIG_DMABUF_HEAPS=y`.

The kbase driver is tied into MediaTek's own modules. `lsmod` shows `mali_kbase_mt6835` depending on `ged`, `mtk_gpu_qos`, `sspm_v3`, `mtk_gpufreq_wrapper` and `mtk_gpu_hal`.

## What the vendor Vulkan driver offers

From `cmd gpu vkjson`, 95 device extensions.

Present, and needed by the remoting routes:

- `VK_EXT_external_memory_dma_buf`
- `VK_EXT_image_drm_format_modifier`
- `VK_KHR_external_memory_fd`, `VK_KHR_external_fence_fd`, `VK_KHR_external_semaphore_fd`
- `VK_EXT_queue_family_foreign`
- `VK_ANDROID_external_memory_android_hardware_buffer`

Absent:

- `VK_EXT_robustness2`, which current Zink and DXVK require
- `VK_EXT_external_memory_host`

Features reported as unsupported: `fillModeNonSolid`, `shaderClipDistance`, `textureCompressionBC`, `logicOp`, `dualSrcBlend`, `wideLines`, `multiDrawIndirect`, `alphaToOne`.

`geometryShader` and `tessellationShader` are reported as supported.

## What this means for each route

1. **Mesa on kbase.** The phone matches what two forks target: MT6835, G57 MC2, GPU ID `0x90930010`, kbase JM UAPI 11.38. The device node is open to everyone and the dma-heap is there. This is the first thing to test.
2. **The PID namespace bug applies.** r38p1 is one of the affected releases, and your earlier work already hit it on this phone. Any route that opens `/dev/mali0` from inside a container needs the kernel fix first. See [page 7](07-kernel-side.md).
3. **Venus.** The driver is r38p1 with Vulkan 1.3 and every extension Venus asks of an Android host. It qualifies.
4. **Zink over the vendor driver** (through Venus or any wrapper) runs into the missing features above. The Mesa forks claim to implement them.
5. **Panfrost in the kernel.** Not practical. See [page 4](04-mainline-phones.md).

## Test on 7 December 2026: Mali_Termux-WSI in Termux

This is the one test that wrote to the phone. [ZenFox3/Mali_Termux-WSI](https://github.com/ZenFox3/Mali_Termux-WSI) at commit `7e24bbb` was built inside the Termux app and run on Termux:X11. It loads the stock Mali driver in the same process, so this is the vendor driver without libhybris and without a container. Raw output is in `raw/device/wsi-test/`.

| Test | Result |
|---|---|
| `vulkaninfo` | Mali-G57 MC2, Vulkan 1.3.219, driver `v1.r38p1-01eac0` |
| `vkcube` | ran 300 frames |
| `vkmark` | score 90, every scene at exactly 90 fps: capped by the 90 Hz display, so not a measurement |
| `glxinfo` | OpenGL 4.6 core profile, 2.1 compatibility, on "OpenGL ES 3.2 v1.r38p1" |
| `glmark2`, 800x600 | **score 484**, then an X error (`BadWindow`) on exit |
| `glmark2-es2`, 800x600 | **score 349**, refract scene 234 fps |
| `glxgears` | failed: X error `BadMatch` |
| `eglinfo` | Android, GBM, X11 and surfaceless platforms initialised. Wayland failed, as no compositor was running |

For comparison, the earlier libhybris setup on the same phone recorded glmark2 at 243 over X11 and glmark2-es2 at 133 on Wayland.

> [!WARNING]
> The two sets of numbers are not like for like. These ran in Termux (bionic) on Termux:X11. The earlier ones ran in a glibc container through KWin, with OpenGL from Zink on the vendor Vulkan driver. Each test here is a single run, and a 98 MB file transfer to the phone overlapped with the `glmark2` run.

What it suggests: the stock driver has more to give than the earlier setup got out of it. With the caveats above, the in-process path scored about twice as high on the same driver.

## Test on 7 December 2026: the same shims in a glibc Debian chroot

The same project was then built for glibc inside the Debian 13 Minimal image, following the README of [SaicharanKandukuri/proot-sphal](https://github.com/SaicharanKandukuri/proot-sphal) at commit `9eadbe2` with its pinned revisions: upstream libhybris plus 4 patches, and 3 glibc patches on the shims. It ran in a plain chroot, so in the host PID namespace, with SELinux set to permissive and Termux:X11 as the display. Raw output is in `raw/device/wsi-test/chroot-bench.txt`. The chroot wrapper is `raw/device/debian-chroot.sh`.

| Test | Debian chroot (glibc) | Termux (bionic) | Earlier libhybris setup |
|---|---|---|---|
| `glmark2`, 800x600 | **496** | 484 | 243 |
| `glmark2-es2`, 800x600 | **418** | 349 | 133 (on Wayland) |
| `glxgears` | about 340 fps | failed | not recorded |
| `glxinfo` | OpenGL 4.6 core, 3.2 compatibility | 4.6 core, 2.1 compatibility | OpenGL 3.1 |

The recipe was written for a Pixel. On this phone libhybris's library search path needed two additions before the driver would load:

1. MediaTek's per-chip folders: `/vendor/lib64/egl/mt6835`, `/vendor/lib64/hw/mt6835` and `/vendor/lib64/mt6835`. The linker inside libhybris refuses a library whose real path is outside its search path, and `libGLES_mali.so` is a symlink into the first of these.
2. The VNDK package, `/apex/com.android.vndk.v33/lib64`, which holds libraries the driver depends on.

What this does not show: that it works inside a Droidspaces container. That needs the kbase PID namespace fix (the phone had the stock module loaded), the same binds, and an SELinux policy that was not tested, since SELinux was permissive. A Wayland compositor was not tried.

## Not checked

- Whether SELinux lets a process in the container's domain issue every kbase `ioctl`. File permissions pass. Policy was not read.
- Whether any Mesa fork runs on this phone. That needs a driver loaded against `/dev/mali0`, which is outside a read-only test.

---

Previous: [The kernel side](07-kernel-side.md) | Next: [Risks and open questions](09-risks-and-open-questions.md)
