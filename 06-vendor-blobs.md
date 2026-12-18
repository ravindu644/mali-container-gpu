# 6. Vendor libraries for glibc

Arm sells the same closed userspace driver to makers of Linux boards. Those builds are called `libmali.so`. They are glibc libraries that open `/dev/mali0` and speak kbase. On paper that is a native driver for a container with no libhybris. In practice four things stand in the way.

> [!WARNING]
> Nothing on this page was run. The findings come from reading kernel source and inspecting the library files with `readelf` and `strings`. The compatibility conclusions are inferences from that reading.

## Which libraries are public

| Source | GPUs and DDK releases | Window systems | Where |
|---|---|---|---|
| MediaTek Genio | **G57** (MT8188: r32p0 to r48p0; MT8195: r31p0 to r48p0), G52, G72 | Wayland and gbm, Vulkan, OpenCL | gitlab.com/mediatek/aiot/rity/libmali |
| ChromeOS | **G57** (MT8192, MT8195, MT8188) r44p1, G52, G72 | none: surfaceless EGL and headless Vulkan | Google's ChromeOS mirror |
| Amlogic via CoreELEC | G31, G52, **G57**, G310, all r44p0 | Wayland and gbm, Vulkan | github.com/CoreELEC/opengl-meson |
| Rockchip | G31, G52, G310, G610, T86x | gbm, Wayland, X11 | github.com/JeffyCN/mirrors, branch `libmali` |
| Arm, for Odroid-N2+ | G52, r37p0 to r51p0 | fbdev, later Wayland and gbm | developer.arm.com |
| Arm, for HiKey 960 | G71, r9p0 and r16p0 | fbdev, Wayland | developer.arm.com |

Source: ⚠️ a subagent's catalogue, 6 December 2026. The Genio MT8188 r43p0 library was checked on disk: it identifies itself as `r43p0-01eac0` (✅).

No public glibc library was found for the **G76, G77, G78 or G68**. That rules this route out for the Exynos 9820, 990 and 2100 and the Tensor G1.

## Obstacle 1: the library is locked to a hardware revision

Every Bifrost and Valhall library inspected contains this message: "The DDK (built for 0x%x r%dp%d status range [%d..%d]) is not compatible with this Mali GPU device".

Arm staff, 14 April 2022: "The Mali user-space drivers are built against a specific hardware version" (⚠️ Arm community forum, thread 52612).

Reports of it failing:

- A Mali-T880 library on a G71 phone: "The DDK was built for 0x880 r2p0 ... detected as 0x60a0 r0p0" (⚠️ Arm forum, 2017).
- The same GPU at a different silicon revision was rejected (⚠️ Arm forum, 2022).
- Arm's public r46p0 library "didn't work" on a vendor's G510 device. Arm staff answered: "Vendors generally add on their specific requirements on top of the 'general' driver, which is why you usually need the vendor-specific version." (✅ Arm community forum, 2026)

One report goes the other way. See "The one success" below.

## Obstacle 2: MediaTek phones change a kbase structure

This is the finding that matters for the lab phone.

When a program submits GPU jobs on a Job Manager GPU, it passes the kernel an array of structures called atoms, and tells it the size of each one. Kbase accepts only a fixed set of sizes. Any other size is refused with "Stride %u passed to job_submit isn't supported by the kernel" (✅ `mali_kbase_jd.c` in the MT6835 source).

MediaTek's phone kernels add a field, `u32 frame_nr`, to the end of the atom structure when a MediaTek build flag is on (✅ `mali_base_jm_kernel.h` in the MT6835 source, under `CONFIG_MALI_MTK_GPU_BM_JM`). That makes the structure 8 bytes larger. Every public library was built against Arm's layout.

- The same change is in MediaTek's 4.14 tree (⚠️ subagent, Xiaomi `camellia` kernel source).
- Genio and ChromeOS kernels use Arm's layout (⚠️ subagent, by header comparison).
- The Mesa forks know about this. One patch in the zenithblue stack describes a "72-byte probe" that "tells stock from MediaTek" (✅ patch text).

A Genio or ChromeOS library on a MediaTek phone would therefore pass the version handshake and then fail on its first job. A small preloaded shim that repacks the submit call is possible in principle. Nobody has tried it.

Samsung and Google leave the atom structure alone and only add new `ioctl` numbers (⚠️ subagent, from Exynos 850 and Pixel kernel source).

## Obstacle 3: no render node

Linux board libraries expect a DRM device. The Genio library opens `/dev/dri/renderD128`. Rockchip's gbm allocates DRM dumb buffers.

A phone has neither. The lab phone has only `/dev/dri/card0`, owned by the display driver and closed to ordinary users.

The way around is to skip gbm, render headless, and add a Vulkan presentation layer that allocates from `/dev/dma_heap/system`. Arm publishes such a layer (the Vulkan WSI layer on freedesktop.org), and forks of it add X11.

## Obstacle 4: the licence

The libraries ship under Arm's "End User Licence Agreement for the Mali Userspace Driver". It grants use for applications "for use solely in conjunction with Mali-based products manufactured under licence from ARM", allows redistribution of the whole package with the licence included, and prohibits reverse engineering (⚠️ subagent's reading of the Rockchip and Genio copies).

No board is named, so a Mali phone appears to qualify. ChromeOS's packages are under Google's terms of service instead.

A GPL project can point users at these libraries. Shipping them is a separate legal question that this research does not answer.

## Version matching

Each kbase release has a UAPI version, and the library and kernel compare them at start. If the major numbers match, they settle on the lower minor number (✅ `mali_kbase_core_linux.c`).

How much difference is tolerated is disputed:

- Arm's own Odroid packages for r38p0, r44p0 and r51p0 all say the kernel driver "must be revision r37p0 or newer". That is a library at UAPI 11.48 on a kernel at 11.35.
- ChromeOS ships a library at 11.39 on a kernel at 11.46.
- An Arm forum answer says the two halves "generally must match".

For the lab phone the question does not arise. Its kernel is at UAPI 11.38, and the Genio MT8188 r43p0 library is at 11.38.

## The one success

One repository reports this route working on a phone (⚠️ funnymdzz/libmali-g610-g710-chroot, July 2026, single report):

- Rockchip's G610 library, release g24p0, in a Debian chroot on a phone with a Mali-G710 on kbase r54p3.
- Vulkan 1.3.276. Minecraft's Vulkan backend reached about 100 frames per second.
- Presentation through a modified Vulkan WSI layer that allocates from the dma-heap and hands buffers to Termux:X11.
- OpenGL through Zink.

This contradicts Obstacle 1: a G610 library was accepted by a G710. It is a CSF GPU on a Pixel, which has neither the MediaTek atom change nor a Job Manager. It says nothing about JM phones.

## Verdict

- **Lab phone:** the right library exists (Genio MT8188, r43p0, same GPU ID family and UAPI version). It will most likely fail at job submission because of the MediaTek atom change. A shim might fix that. The hardware revision check is a second unknown.
- **Exynos and Tensor JM phones:** no library exists for their GPUs.
- **CSF phones:** one report of success with a Rockchip library.

This route is worth one experiment on the lab phone if route A fails. It is not a general answer.

---

Previous: [Remoting](05-remoting.md) | Next: [The kernel side](07-kernel-side.md)
