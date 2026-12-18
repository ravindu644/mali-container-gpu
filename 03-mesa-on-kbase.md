# 3. Mesa on kbase: the open driver on the phone's own kernel

This is the Mali equivalent of Turnip on Adreno. Mesa's Mali drivers are given a new backend that speaks the kbase UAPI, so they open `/dev/mali0` directly. No libhybris, no kernel swap, no Android process in the middle.

> [!WARNING]
> Everything on this page outside upstream Mesa is third-party work published between August and December 2026. Results are self-reported by the authors. None of it was run for this research. Several authors state that the code was written with heavy use of AI tools.

## The precedent: Turnip and KGSL

Qualcomm phones have the same split as Mali phones. The vendor kernel driver is KGSL and the mainline one is `msm`. Mesa's Turnip driver has a KGSL backend upstream, in `src/freedreno/vulkan/tu_knl_kgsl.cc`, built with `-Dfreedreno-kmds=kgsl`. It was merged on 21 September 2020 (⚠️ subagent, Mesa merge request 4479). That backend is why a glibc container can drive an Adreno GPU on a stock kernel today.

Mali had no such backend. Mesa keeps its kernel-specific code behind an abstraction called `pan_kmod`, which has two real backends, `panfrost` and `panthor` (✅ `pan_kmod.c` on Mesa main, 5 December 2026).

## First attempt: Panfork (2021 to 2023, dead)

Panfork was a Mesa fork by the developer icecream95 with a kbase backend in `src/panfrost/base/`. It was built for the Rockchip RK3588 (Mali-G610) while that board had only a vendor kernel.

- Its kbase code served the OpenGL driver only. Nothing in its Vulkan directory refers to kbase (✅ ROCKNIX mirror of the source, last commit 20 November 2023).
- It picked one of three kbase dialects at run time: a legacy one, JM and CSF.
- The author took the repository down. Its README now says "Use upstream instead" (✅ gitlab.com/panfork/mesa, 11 August 2024).
- A 2026 Termux build of it reports about 1 frame per second on the G57 and G52, with job errors (⚠️ tokokudo/panfork README).

Panfork is not a route for the lab phone.

## Second wave: PanVK on kbase (August 2026 onward)

Starting in August 2026, at least a dozen repositories appeared that add a kbase backend to current Mesa, most of them for PanVK. They copy from each other and credit each other. These are the ones that matter for a container.

| Project | Covers | Built for | Evidence on the lab phone's GPU class |
|---|---|---|---|
| [JimVulkan/mali-panvk](https://github.com/JimVulkan/mali-panvk) | Bifrost, Valhall JM, CSF, on Mesa 27.0-devel | Android (bionic) only | Tested on G57 (Helio G99) |
| [zenithblue-oss/panvk-kbase-android](https://github.com/zenithblue-oss/panvk-kbase-android) | arch v6 to v14 in one driver, on Mesa 26.3-devel | Android; a glibc target is described | Tested on a Lenovo tablet with the **MT6835**, same GPU ID as the lab phone |
| [apexspan-svg/mesa-panvk-mali-g57](https://github.com/apexspan-svg/mesa-panvk-mali-g57) | G57 MC2 only | Termux (bionic) | Targets the **MT6835**, kbase UAPI 11.38, the lab phone's exact numbers |
| [SaicharanKandukuri/tensor-g1-proot-gpu](https://github.com/SaicharanKandukuri/tensor-g1-proot-gpu) | G78 (JM), G710 and G925 (CSF) | **glibc**: chroot, PRoot, containers | None for G57 |
| [Alhkxsj/mesa](https://github.com/Alhkxsj/mesa) | CSF only, G720 and G925 | **glibc**: "Debian 13 chroot / Linux containers" | None, CSF only |
| [lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container) | whatever zenithblue covers | **glibc and musl**: prebuilt for 17 distributions | None published |

All rows are ⚠️ self-reported, read from each README on 6 December 2026.

### What they claim

- **JimVulkan/mali-panvk** lists Vulkan 1.4, with geometry shaders, tessellation and transform feedback emulated through compute jobs, and `VK_EXT_robustness2`, which Zink and DXVK require. Its test list includes the Galaxy S10e (G76, Exynos 9820), a phone whose stock kernel is 4.14, and the Galaxy S20 (G77, Exynos 990). It needs "no root and no custom kernel". It presents through Android's gralloc, so it is an Android app driver, not a Linux one.
- **zenithblue-oss** reports 41 of 41 of its own tests passing on nine devices from the Galaxy S9 (G72) to the Galaxy Tab S12 (G1-Ultra), on builds dated 29 to 31 October 2026. Its kbase backend file says it targets kbase r32p0 to r44p0.
- **apexspan-svg** reports, on the MT6835: vkmark 248 at 640x480, glmark2 through Zink 132, and OpenGL 3.2 through Zink. It measured a WebGL aquarium demo at 15 to 25 frames per second against about 3 for VirGL on the same phone.
- **SaicharanKandukuri** is the one built for this use case. Details below.

### The glibc one, in detail

The `research/pixel6a-panvk-v9-jm` branch of SaicharanKandukuri/tensor-g1-proot-gpu was last pushed on 29 October 2026. Its documentation says it is "intended for arm64 Linux environments such as chroot, PRoot, DroidSpaces, and similar containers running on Android".

What it contains:

1. **PanVK on kbase**, built with `-Dpanfrost-kmds=kbase` on Ubuntu 24.04. It installs a normal Vulkan ICD.
2. **Panfrost OpenGL on kbase**, a direct Gallium driver for the Tensor G1's JM interface. It does not go through Zink.
3. **An X11 presentation path with no DRM device.** The driver allocates the swapchain image from `/dev/dma_heap/system`, imports it into kbase, and passes the same dma-buf to Termux:X11 through a private DRI3 request.

Its tested list:

- Mali-G78 (Pixel 6a), Ubuntu 24.04 in PRoot. Marked experimental.
- Mali-G710 (Pixel 7), **Debian 13 in DroidSpaces**. `vkcube`, `vkmark` and Minecraft's Vulkan backend at 1920x1080.
- Mali-G925. `vulkaninfo` and `vkmark`.

Its measured numbers, from one Pixel 7 session: vkmark at 1920x1080 reached 570 frames per second with dma-buf presentation and 36 with the shared-memory fallback.

Its stated limits:

- OpenGL through Zink on the Tensor G1 branch stops at OpenGL 2.1. "Vulkan applications are the more complete path today."
- The fast X11 path needs an X server that implements the private request. For the direct OpenGL path it names a patched Termux:X11 fork.
- It warns that running kbase from a container "can expose kernel-driver bugs and may cause a kernel panic or device reboot". See [page 7](07-kernel-side.md).

> [!NOTE]
> The README says releases contain packages for Debian 13, Ubuntu 26.04 and Arch. The GitHub releases list for that repository was empty on 6 December 2026 (❌ not confirmed).

### The packaged one: Mesa for Android Container

[lfdevs/mesa-for-android-container](https://github.com/lfdevs/mesa-for-android-container) is the project the Droidspaces documentation already points to for Turnip on Adreno. Its README now lists "Experimental support: Adreno 845/850, **Mali GPU**" (✅ README, pushed 5 December 2026).

- Its guide, "Experimental support for Mali GPU hardware acceleration (PanVK kbase)", was posted on 1 December 2026 (✅ discussion 132).
- Its `dev/mali-main` branch is based on the zenithblue-oss patch stack at commit `cf70e02`.
- Release `panvk-27.0.0-devel-20261025-r1`, published 5 December 2026, has prebuilt packages for 17 distributions, among them Debian 13, Ubuntu 24.04 and 26.04, Fedora 43 to 45, Arch, Alpine 3.24 and 3.25, and NixOS (✅ release notes).
- Installation is one `tar` extraction into the container's root, then `ldconfig`.
- It is Vulkan only. OpenGL comes from Zink, with these variables:

  ```
  MESA_LOADER_DRIVER_OVERRIDE=zink
  GALLIUM_DRIVER=zink
  VK_DRIVER_FILES=/usr/share/vulkan/icd.d/panfrost_icd.aarch64.json
  ```

The same author opened the Termux packaging pull request for this driver on the same day.

What is not known: the discussion had no replies on 6 December 2026, so there are no user reports. The guide does not say which GPUs were tested or how frames reach the screen. The project's Adreno builds carry patches for Termux:X11 DRI3 and Anland; whether the PanVK build has them is not stated.

### Other approaches in the same wave

- **A libdrm that pretends.** manoedinata/mesa-kbase-j4lte leaves Mesa 24.3.4 unmodified and replaces libdrm with a shim that presents `/dev/mali0` as a panfrost render node. It targets a Mali-T720 on kbase r29p0 (⚠️ README, 11 November 2026).
- **Panfrost OpenGL on old kbase.** kawanakaiku/mesa-panfrost-kbase covers JM UAPI 11.11 to 11.31 and was verified on a Mali-T880 with Android 9 only (⚠️ README, 5 December 2026).
- **Termux packaging.** A draft pull request to add the zenithblue driver to Termux was opened on 1 December 2026. Its author says the full diff is over 100,000 lines (✅ termux-packages pull request 33780).

## Where upstream Mesa stands

Upstream has no kbase backend and no merge request for one, as of 6 December 2026.

Two maintainers have said they are not against one:

- 23 December 2024, Erik Faye-Lund of Collabora: "No plans for that, no. If it's useful, and someone decides to work on it, I'm not against merging something like that, assuming the code is sane." (✅ Mesa issue 12360)
- 31 August 2026, Boris Brezillon, on adding job submission to the `pan_kmod` abstraction: "I'm not opposed to abstracting those". He answered a proposal for a draft merge request with "Sounds like a plan" on 1 September 2026 (✅ Mesa issue 16219).

Two things stand between the forks and upstream:

1. The Panfrost documentation has an AI policy that asks developers "to refrain from using AI to generate patches" (✅ Mesa docs, Panfrost page). Most of the forks say they were built that way.
2. Upstream PanVK has no v9 support at all, so a kbase backend alone would not give the G57, G77 or G78 a Vulkan driver.

## What this means for a container

- The kernel version does not matter to this route. The **kbase release** does. A fork works on a phone if it knows that phone's kbase UAPI version and GPU model.
- The lab phone's exact combination (MT6835, G57 MC2, kbase UAPI 11.38) is claimed working by two Android builds. No glibc result has been published for a G57.
- Prebuilt glibc and musl packages exist as of 5 December 2026, from the same stack that claims the MT6835. They are five days old and have no published test reports.
- One source-only glibc build names Droidspaces as a tested environment, on a different GPU (G710, CSF).
- A desktop needs more than Vulkan. The compositor has to import and export dma-bufs, and the forks' presentation paths were written for Termux:X11. Nobody has reported a Wayland compositor working on this route. One Anland fork ([eMoonT/anland-mali](https://github.com/eMoonT/anland-mali)) wires PanVK on kbase into the KWin and niri launchers, for CSF GPUs only. Its change log says no graphics test was run on a real device, and its pull request to Anland was closed unmerged on 4 December 2026.

---

Previous: [The routes compared](02-routes.md) | Next: [Mainline phones](04-mainline-phones.md)
