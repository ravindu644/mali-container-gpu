# 2. The routes compared

There are five ways to give a Linux container a Mali GPU. They differ in who talks to the kernel driver and in what has to change on the phone.

## Side by side

| | A. Mesa on kbase | B. Remoting | C. Vendor library for glibc | D. libhybris | E. Mainline kernel |
|---|---|---|---|---|---|
| Userspace driver | Mesa PanVK or Panfrost, patched | Android's own, in an Android process | Arm's closed library, built for Linux boards | Android's own, loaded into glibc | Mesa, unpatched or lightly patched |
| Kernel driver | the phone's kbase | the phone's kbase | the phone's kbase | the phone's kbase | panfrost or panthor |
| Android keeps running | yes | yes | yes | yes | **no** |
| Kernel change | a PID namespace fix on some kbase releases | none | the same fix, plus more on MediaTek | the same fix | a whole new kernel |
| GPU coverage | arch v6 to v14 claimed | anything with a working Android driver | G31, G52, G57, G71, G72, G310, G610 only | any | whatever mainline supports for that chip |
| Depends on kernel version | no | no | no | no | yes, needs a current kernel |
| Frame reaches the screen by | dma-buf to Termux:X11 | a CPU copy | dma-buf, through a patched layer | dma-buf, through patched compositor | normal Linux paths |
| Proven on a phone, in a container | one report (G710) | yes, widely | one report (G610 library on a G710) | your own work | not applicable |
| Page | [3](03-mesa-on-kbase.md) | [5](05-remoting.md) | [6](06-vendor-blobs.md) | below | [4](04-mainline-phones.md) |

## A. Mesa on kbase

The open driver, taught to speak the vendor kernel driver's language. It is the same idea as Turnip on KGSL.

- **For:** native speed with no process in between. Mesa implements the features Arm's Vulkan driver lacks, so Zink and DXVK have what they ask for. Prebuilt glibc and musl packages exist since 5 December 2026.
- **Against:** months old, self-reported, not upstream, and largely written with AI tools. The authors warn of kernel panics from containers.
- **Decides whether it works on a phone:** the kbase release and GPU model, not the kernel version.

## B. Remoting

The Android driver stays in an Android process. The container sends it commands.

- **For:** no kernel change and no GPU-specific code. VirGL works on every phone with OpenGL ES. Venus is packaged in Termux.
- **Against:** every frame is copied by the CPU on the way back. Arm's Vulkan driver lacks features that Zink needs.
- **Decides whether it works:** the Android driver's Vulkan version. Drivers before r26 cannot host Venus properly.

## C. Vendor library for glibc

Arm builds its closed driver for Linux boards too. Those builds are glibc libraries that speak kbase.

- **For:** Arm's own optimised code, no libhybris.
- **Against:** public builds exist for a short list of GPUs. Each is locked to a hardware revision. MediaTek phone kernels change a kbase structure in a way that breaks them. They expect a DRM render node that phones do not have.
- **Decides whether it works:** whether a build exists for the exact GPU, and whether the phone vendor changed kbase.

## D. libhybris

The route you already took. Your own notes are the best source on it, so this is a summary of what they record for the Galaxy A16:

- It worked: KWin, Wayland apps and X11 apps on the GPU, Vulkan 1.3, glmark2 at 133 against 61 for software rendering.
- It cost: a kernel fix, 23 patches on libhybris, 5 on Mesa, 3 on the compositor backend, a gralloc shim and a session wrapper.
- It capped out at OpenGL 3.1, because the vendor shader compiler crashes on Zink's geometry shaders.
- It is tied to one Android version's bionic and one compositor.

The projects that ship libhybris for a living report the same shape of problem: OpenGL ES only, and a private fork of every toolkit. See [page 4](04-mainline-phones.md).

## E. Mainline kernel

Replace the vendor kernel so `panfrost` or `panthor` owns the GPU. This is how every working Mali phone under postmarketOS (now Nura) does it.

- **For:** unpatched upstream drivers.
- **Against:** Android cannot run on that kernel, so this is not a container route. It needs years of kernel work per chip.

## Does PanVK or Panfrost need a newer kernel?

Upstream, yes. With the kbase forks, no.

- Mainline `panfrost` first appeared in Linux 5.2. Current Mesa refuses a panfrost older than UAPI 1.1, which means Linux 5.4 (✅ `panfrost_kmod.c` and a survey of kernel tags).
- Support for the lab phone's GPU ID, `0x9093`, entered mainline panfrost in Linux 6.14.
- `panthor`, for CSF GPUs, first appeared in Linux 6.10.
- The kbase forks need none of that. They run on the kbase driver the phone already has. One of them lists a Galaxy S10e, whose stock kernel is 4.14, as tested.

## Is there one route that works on every Mali phone from kernel 4.14?

Not today. The closest to it is a pair:

1. **Mesa on kbase** where a fork supports the phone's kbase release. On Job Manager GPUs that currently means kbase UAPI 11.22 or newer in the widest fork. Support for older drivers is marked work in progress.
2. **Remoting** everywhere else. VirGL through ANGLE is the floor. Venus replaces it on drivers from r26.

"From kernel 4.14" is the wrong axis. A 4.14 Exynos 9820 kernel carries six kbase releases and picks one by Android version: r19p0 on Android 10, r26p0 on 11, r32p1 from 12 (✅ LineageOS Exynos 9820 kernel `Kconfig`). The same phone can be in or out of range depending on its ROM.

## What to test first

The evidence gaps are specific, so the tests are too.

1. **Lab phone, route A.** With the PID namespace fix in the kernel, extract the Debian 13 PanVK package from Mesa for Android Container into a container that has GPU access. Run `vulkaninfo`, then `vkcube` on Termux:X11, then `glxinfo` through Zink. This settles whether the MT6835 claim holds under glibc.
2. **A 4.14 or 4.19 phone with a Bifrost GPU.** Read its kbase release first. This settles the old-kernel question.
3. **A Wayland compositor on route A.** Nobody has reported one working. One Anland fork ([eMoonT/anland-mali](https://github.com/eMoonT/anland-mali)) wires PanVK on kbase into the KWin and niri launchers, for CSF GPUs only. Its change log says no graphics test was run on a real device, and its pull request to Anland was closed unmerged on 4 December 2026. It says KWin needs version 6.8 or newer to start without a DRM render node.
4. **Venus from the Termux package**, as the candidate to replace VirGL for phones where route A fails.

---

Previous: [How Mali graphics is put together](01-how-mali-graphics-works.md) | Next: [Mesa on kbase](03-mesa-on-kbase.md)
