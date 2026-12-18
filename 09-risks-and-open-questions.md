# 9. Risks, criticism and open questions

The good news in this research is recent and thinly tested. This page collects everything that should make you cautious.

## Risks of the Mesa-on-kbase route

1. **Kernel panics.** The one fork built for containers warns that running kbase from a container "can expose kernel-driver bugs and may cause a kernel panic or device reboot". A Pixel 7 on kbase r54p3 panics when a context is created from a PID namespace (⚠️ mali_fxxker README).
2. **It is not conformant.** The drivers need `PAN_I_WANT_A_BROKEN_VULKAN_DRIVER=1` to load. That variable name is upstream Mesa's own label for an untested configuration.
3. **Every result is self-reported.** No project published conformance test results. The largest one uses its own 41-test app.
4. **The largest project contradicts itself on the lab phone's chip.** Its README says the MT6835 tablet passes 41 of 41 tests on builds from 29 to 31 October 2026. Its profile file for the same tablet, dated 4 October 2026, says "PanProbe 1/17 pass, not in universal ICD". The likely reading is that the profile is stale. That is an inference.
5. **Most of the code was written with AI tools.** Several READMEs say so. One Termux packaging request carries an "Assisted-by: Codex" tag and a diff of over 100,000 lines. The kbase backend file in the largest stack has a "Copyright © 2026 Collabora, Ltd." header that the project's history does not explain.
6. **It may never go upstream.** Mesa's Panfrost page asks developers "to refrain from using AI to generate patches". No merge request for a kbase backend exists.
7. **Forks die.** Panfork, the 2021 attempt at the same idea, was taken down by its author in 2024 with the note "Use upstream instead".
8. **Global side effects.** One fork has a GPU frequency control that it describes as "global to the device and is not restored automatically when an application exits".
9. **Wrong output is possible.** A project that bundles one of these drivers says it "can draw wrong or, on some phones, make the phone restart" (⚠️ tessera-linux-mali README).

## Risks of the other routes

- **Remoting** depends on Arm's closed Vulkan driver, whose shader compiler crashes on geometry shaders that Zink generates. A crash in the server process takes down every client's rendering (⚠️ DroidDeck).
- **Vendor libraries for glibc** come with a licence that prohibits reverse engineering. Redistribution inside a GPL project is an open legal question.
- **Any route that opens `/dev/mali0`** hands the container the full kbase `ioctl` interface. For Droidspaces this changes nothing in principle, since container root is already host root, but it is a second kernel attack surface for a non-root user in the GPU group.
- **Kernel fixes are per phone.** The PID namespace fix has to be rebuilt for every kbase build. On Pixels it means rewriting `vendor_dlkm` and `vbmeta`, and the tool that does it warns that a mistake "can make the phone unbootable".

## What was not confirmed

| Claim | Why it is not confirmed |
|---|---|
| Release packages for Debian, Ubuntu and Arch in SaicharanKandukuri/tensor-g1-proot-gpu | The README describes them. The repository's releases list was empty on 6 December 2026. |
| Any Mesa-on-kbase driver working on the lab phone under glibc | Not run. Both MT6835 reports are Android or Termux builds. |
| The yoshi3jp kernel commit fixing the PID namespace bug | The patch uses `task_pid_nr()`, which returns the same number as before. Not tested. |
| Vendor Vulkan libraries only loading inside an app process | One project's claim (kqprobe-android). No test of a root process was found. |
| The Odroid forum report of a Rockchip library on an Amlogic board | The page returned HTTP 403. |
| Whether the PanVK packages from Mesa for Android Container include Termux:X11 or Anland presentation patches | Not stated in the guide. |

## Open questions

1. Does PanVK on kbase run on the MT6835 under glibc, in a container with its own PID namespace, once the kernel is fixed?
2. Can a Wayland compositor run on it? KWin through Anland needs the driver to import dma-bufs that the Android side allocated and to render into them. No one has reported it working. One Anland fork has the wiring for CSF GPUs but states it was not tested on a real device (⚠️ eMoonT/anland-mali).
3. Does the SELinux policy on Samsung and MediaTek phones allow every kbase `ioctl` from the container's domain?
4. How do the routes compare on one device? No one has measured VirGL, Venus, PanVK on kbase and the native Android driver on the same Mali phone.
5. Which kbase releases below UAPI 11.22 can the forks be made to support? This decides the Android 10-era phones.
6. Is Midgard (T series) reachable at all? Only OpenGL forks exist for it, and upstream PanVK has no Midgard support.
7. Will the proposed upstream merge request for a kbase backend appear, and will it be accepted without the AI-written forks' code?

## Do not confuse

- **panfrost** (lower case) is the mainline kernel driver. **Panfrost** is also Mesa's OpenGL driver. The Mesa driver can run on a different kernel driver. That is the whole idea of route A.
- **PanVK** is Mesa's Vulkan driver for Mali. **Panthor** is the mainline kernel driver for CSF GPUs. **Panfork** is a dead 2021 Mesa fork.
- **`libGLES_mali.so`** is Arm's driver built for Android. **`libmali.so`** is the same driver built for Linux boards. Only the second loads in a glibc program.
- **MediaTek's kbase "r38p1"** is not Arm's r38p1. It is at the level of Arm's r43p0.
- **Midgard r26p0** and **Bifrost r26p0** are different drivers with different UAPI versions.
- **G57 product ID `0x9093`** (MT6835, MT8188) and **`0x9091`** (MT8195) are different hardware variants.
- **VirGL** remotes OpenGL. **Venus** remotes Vulkan. Both come from the same `virglrenderer` server.
- **Vortek** is Winlator's own Vulkan remoting. It is unrelated to Venus.
- **A wrapper driver** loads Android's Vulkan library in the same process and works only for bionic programs. It is not remoting.
- **Termux:X11** is an X server on Android. **Anland** is a separate protocol and app for showing a Wayland compositor's output.
- **Nura** is postmarketOS under its new name, since 27 September 2026.
- **The Android kernel version** (4.14, 5.15) and the **kbase release** (r32p1, r38p1) vary independently.

---

Previous: [The lab phone](08-lab-phone.md) | Next: [References](references.md)
