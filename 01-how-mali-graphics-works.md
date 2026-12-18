# 1. How Mali graphics is put together

Every route on the later pages is a different answer to one question: which two pieces of software talk to each other, and in which language. This page names the pieces.

## A GPU driver has two halves

A GPU driver is two programs.

1. **The kernel half** owns the hardware. It powers the GPU on, maps its memory and queues its jobs. Programs reach it through a device file under `/dev`.
2. **The userspace half** is a library loaded into every program that draws. It turns OpenGL or Vulkan calls into GPU machine code and hands that to the kernel half.

The two halves talk through `ioctl` calls on the device file. The set of calls a kernel driver accepts is its **UAPI** (userspace API). Two kernel drivers for the same GPU can have different UAPIs, and a userspace half written for one cannot talk to the other.

## Mali has two complete stacks

| | Vendor stack (what Android phones ship) | Open stack (what Linux distributions ship) |
|---|---|---|
| Kernel half | `mali_kbase`, written by Arm, GPL source | `panfrost` or `panthor`, in the mainline Linux kernel |
| Device file | `/dev/mali0` | `/dev/dri/renderD128` |
| Userspace half | `libGLES_mali.so`, closed source, from Arm's "DDK" (driver development kit) | Mesa: Panfrost for OpenGL, PanVK for Vulkan |
| C library it is built for | bionic (Android's) | glibc or musl (Linux distributions') |

Only one kernel half can own the GPU at a time. They are alternatives chosen at boot, not layers. ChromeOS carried a patch for exactly this reason: both drivers were enabled in its trees, so it renamed panfrost's device tree names to keep it from binding (✅ ChromeOS kernel patch, 9 December 2021).

On a phone running Android, the kernel half is always `mali_kbase`, because Android's own screen is drawn through it. That one fact is the whole problem.

## Why a Linux container cannot use the Android driver

A container on Android shares the phone's kernel, so `/dev/mali0` is there. What is missing is a userspace half the container can load.

- The vendor library is built for **bionic**, Android's C library. A Debian or Arch container runs on **glibc**. A glibc program cannot load a bionic library: the two disagree on thread-local storage, the dynamic linker and dozens of small details.
- Mesa is built for glibc, but its Mali drivers speak the panfrost and panthor UAPIs. They do not know the kbase UAPI.

Every route in this research closes that gap in one of five ways:

1. Load the bionic library into a glibc process anyway. This is **libhybris**.
2. Teach Mesa the kbase UAPI. This is **Mesa on kbase**, see [page 3](03-mesa-on-kbase.md).
3. Keep the bionic library in an Android process and send it drawing commands over a socket. This is **remoting**, see [page 5](05-remoting.md).
4. Find a copy of Arm's closed library that was built for glibc. See [page 6](06-vendor-blobs.md).
5. Replace the kernel half with panfrost or panthor. This is what **mainline phone ports** do, see [page 4](04-mainline-phones.md).

## Mali generations

Arm numbers its GPU designs by architecture version. The version decides which drivers can run the GPU.

| Architecture | Family | Models | Job interface | Phone chips that use it |
|---|---|---|---|---|
| v4, v5 | Midgard | T720, T760, T830, T860, T880 | JM | Exynos 7870, Helio P20 |
| v6 | Bifrost | G71, G72 | JM | Exynos 8895, 9810, 9610 |
| v7 | Bifrost | G31, G51, G52, G76 | JM | Exynos 9820, 850, Helio G80 to G95 |
| v9 | Valhall | G57, G68, G77, G78 | JM | Dimensity 700 and 6000 series, Exynos 990 and 2100, Tensor G1 |
| v10, v11 | Valhall | G310, G610, G710, G615, G715 | CSF | Tensor G2 to G4, Dimensity 8000 and 9000 series |
| v12 to v14 | 5th Gen | G720, G725, G925, G1 | CSF | Dimensity 9300 and later |

**JM** (job manager) and **CSF** (command stream frontend) are two ways of feeding work to the GPU. In JM the kernel driver schedules each job. In CSF a firmware inside the GPU does the scheduling. They need different kernel code and different UAPI calls. Mainline splits them across two drivers: `panfrost` handles JM, `panthor` handles CSF.

## What upstream Mesa supports in December 2026

| Architecture | Panfrost OpenGL | PanVK Vulkan |
|---|---|---|
| v4 | GLES 2.0 | none |
| v5 | GLES 3.1 | none |
| v6, v7 | GLES 3.1 | 1.3, behind an opt-in variable |
| v9 | GLES 3.1 (G57 conformant) | **none** |
| v10, v12, v13 | GLES 3.1 (G610 conformant) | 1.4 (G610 conformant) |
| v11, v14 | GLES 3.1 | 1.4, behind an opt-in variable |

Sources: ✅ the Mesa Panfrost documentation page and `panvk_physical_device.c` on Mesa main, 5 December 2026.

Two gaps matter for phones:

- Upstream PanVK has no Vulkan for v9. That covers the G57, G77 and G78, which is most mid-range MediaTek chips, the Exynos 990 and 2100, and the Tensor G1.
- Upstream Mesa's model table has no entry for the G77, G78 or G710 at all (✅ `pan_model.c` on Mesa main). Mesa refuses a GPU it does not recognise, so every project that runs these GPUs carries a Mesa patch.

## Glossary

- **AHB (AHardwareBuffer):** Android's handle for a block of graphics memory that can be passed between processes.
- **bionic:** Android's C library. Android binaries and vendor drivers are linked against it.
- **DDK:** Arm's driver development kit. Releases are named `rXXpY`, for example `r38p1`. The kernel half and the userspace half of one release are meant to be used together.
- **dma-buf:** the Linux kernel's handle for a block of memory shared between drivers and processes. It is how a rendered frame travels from an app to a compositor without being copied.
- **dma-heap:** a kernel device (`/dev/dma_heap/system`) that hands out dma-bufs to any program that asks.
- **DRM:** Direct Rendering Manager, the mainline kernel's graphics subsystem. A DRM driver exposes a **render node** such as `/dev/dri/renderD128`.
- **GKI:** Generic Kernel Image, Google's common Android kernel from 5.10 onward. Vendor drivers load into it as modules.
- **ICD:** installable client driver. A Vulkan driver packaged so the Vulkan loader can find it through a small JSON file.
- **kbase:** short for `mali_kbase`, the vendor kernel driver.
- **libhybris:** a library that loads bionic libraries into glibc programs by bringing its own copy of Android's dynamic linker.
- **Mesa:** the open source graphics library that ships with every Linux distribution.
- **PID namespace:** the kernel feature that gives a container its own process ID numbering.
- **UAPI:** the set of `ioctl` calls a kernel driver accepts.
- **WSI:** window system integration. The part of a Vulkan driver that puts finished frames on screen.
- **Zink:** a Mesa driver that implements OpenGL by calling Vulkan. With Zink, a working Vulkan driver gives OpenGL as well.

---

Previous: [Overview](README.md) | Next: [The routes compared](02-routes.md)
