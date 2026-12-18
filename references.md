# References

All sources were fetched on 6 December 2026. Saved copies are under `raw/`. Paths below are relative to `raw/`.

Four research subagents gathered leads. A claim is marked ✅ only if the main pass found it in the saved source. Claims seen only by a subagent stay ⚠️.

## Fact-check table

| # | Claim | Source | Status |
|---|---|---|---|
| 1 | Lab phone: Mali-G57, 2 cores, r0p1, ID `0x9093`; kbase `r38p1-01eac0 (UK version 11.38)` | `device/probe2.txt` | ✅ |
| 2 | Lab phone: `/dev/mali0` world read-write; no render node; `CONFIG_DRM_PANFROST` not set | `device/probe1.txt` | ✅ |
| 3 | Lab phone: vendor Vulkan 1.3.219 with dma-buf and fd extensions, without `VK_EXT_robustness2` | `device/vkjson.json` | ✅ |
| 4 | Upstream PanVK loads v10, v12, v13 by default; v6, v7, v11, v14 behind an opt-in; nothing for v9 | `pages/agent-1/mesa-main-panvk_physical_device.c` | ✅ |
| 5 | Upstream Mesa model table has no G77, G78 or G710 | `pages/agent-1/mesa-main-pan_model.c` | ✅ |
| 6 | Upstream `pan_kmod` has panfrost and panthor backends, no kbase | `pages/agent-1/mesa-main-pan_kmod.c` | ✅ |
| 7 | Mesa refuses panfrost UAPI below 1.1 | `pages/agent-1/mesa-main-panfrost_kmod.c` | ✅ |
| 8 | panfrost UAPI 1.1 at Linux 5.4; G57 `0x9093` at 6.14; panthor at 6.10 | `pages/agent-1/kernel-tag-survey.txt` | ✅ |
| 9 | Panfrost docs ask developers not to submit AI-generated patches | `pages/agent-1/mesa-main-docs-drivers-panfrost.rst` | ✅ |
| 10 | Maintainers: "not against merging", "not opposed", "Sounds like a plan" | `pages/agent-1/fdo-mesa-issue-12360*.json`, `fdo-mesa-issue-16219*.json` | ✅ |
| 11 | Turnip's KGSL backend merged 21 September 2020 | subagent, Mesa merge request 4479 | ⚠️ |
| 12 | zenithblue stack: v6 to v14, MT6835 test tablet, kbase r32p0 to r44p0 target | `pages/agent-1/gh-zenithblue-*`, `repos/zenithblue-panvk-kbase-android` | ✅ that the project says so |
| 13 | zenithblue: 41/41 in README against 1/17 in the profile file | same | ✅ |
| 14 | apexspan fork targets MT6835, UAPI 11.38, with the quoted benchmark numbers | `pages/agent-1/gh-apexspan-svg_mesa-panvk-mali-g57-README.md` | ✅ that the project says so |
| 15 | SaicharanKandukuri fork: glibc build, "Debian 13 in DroidSpaces" on Pixel 7, 570 against 36 fps | `pages/agent-1/gh-Saicharan-tensor-g1-docs-panvk-kbase.md` | ✅ that the project says so |
| 16 | Its release packages exist | GitHub releases API returned an empty list | ❌ |
| 17 | Mesa for Android Container: Mali guide of 1 December 2026, release of 5 December 2026 with 17 packages | `pages/main/gh-lfdevs-*` | ✅ |
| 18 | JimVulkan/mali-panvk tested on Galaxy S10e, S20, S21 and others | `pages/agent-2/gh-JimVulkan_mali-panvk-README.md` | ✅ that the project says so |
| 19 | Termux packaging request: draft, over 100,000 lines, "Assisted-by: Codex" | `pages/agent-1/gh-termux-packages-pr-33780.html` | ✅ |
| 20 | Panfork's kbase code did not reach its Vulkan directory | `repos/rocknix-mesa-panfork` | ✅ |
| 21 | Arm releases r43p0 and r44p0 use `find_get_pid(kctx->tgid)`; r45p0 onward `get_pid(task_tgid(current))`; r42p0 and earlier neither | `repos/arm-kbase-tarballs/*.tar` | ✅ |
| 22 | Pixel tree: lookup present in Android 14 r38p1 and r44p1, gone by r47p0 | `pages/main/kbase-android-gs-*` | ✅ |
| 23 | MediaTek MT6835 "r38p1" declares UAPI 11.38; Arm r38p1 declares 11.35; Arm r43p0 declares 11.38 | `repos/moto-mt6835-modules`, `repos/arm-kbase-tarballs` | ✅ |
| 24 | MediaTek appends `u32 frame_nr` to the JM atom under `CONFIG_MALI_MTK_GPU_BM_JM` | `repos/moto-mt6835-modules/.../mali_base_jm_kernel.h` | ✅ |
| 25 | That flag is active in the lab phone's shipped module | inferred from module dependencies | ⚠️ |
| 26 | The Mesa forks probe for the MediaTek atom size | `repos/zenithblue-panvk-kbase-android/patches/jm-v7/004-*` | ✅ |
| 27 | kbase before UAPI 11.22 is work in progress in the zenithblue stack | `repos/zenithblue-panvk-kbase-android/patches/jm-v7-wip/0018-*` | ✅ |
| 28 | Pixel 7 panics from a PID namespace on r54p3; plain chroot works | `pages/main/gh-funnymdzz-mali_fxxker-README.md` | ⚠️ self-reported |
| 29 | yoshi3jp commit uses `task_pid_nr()` | `pages/main/gh-yoshi3jp-a25ex-87003e5.patch` | ✅ |
| 30 | That commit is therefore ineffective | reading of the patch, not tested | ⚠️ |
| 31 | Exynos 9820 kernel picks r19p0, r26p0 or r32p1 by Android version | `pages/agent-4/lineage-exynos9820-drivers-gpu-arm-Kconfig.html` | ✅ |
| 32 | Other chips' kbase releases in the page 7 table | subagent, LineageOS and Xiaomi trees | ⚠️ |
| 33 | Genio MT8188 library is r43p0, contains the hardware-lock message, opens `/dev/dri/renderD128` | `repos/blobs-agent4/genio-mt8188/r43p0/` | ✅ |
| 34 | Arm's Odroid packages require kernel driver "r37p0 or newer" | `repos/blobs-agent4/arm-odroid-n2plus-*` | ✅ |
| 35 | Catalogue of public glibc libraries; no G76, G77, G78, G68 | subagent | ⚠️ |
| 36 | Licence terms of the glibc libraries | subagent | ⚠️ |
| 37 | Rockchip G610 library on a G710 phone in a chroot | `pages/agent-4/gh-funnymdzz_libmali-g610-g710-chroot-README.md.html` | ⚠️ single self-report |
| 38 | postmarketOS renamed to Nura on 27 September 2026 | `pages/agent-2/nura-eco-blog-rename.html` | ✅ |
| 39 | "libhybris has been dropped from Nura" | `pages/agent-2/pmos-wiki-hybris.wikitext` | ✅ |
| 40 | Official Pixel 6 port: 3D blank or "N" | `pages/agent-2/pmos-wiki-oriole.wikitext` | ✅ |
| 41 | Exynos 990: "does not have an userspace driver in Mesa" | `pages/agent-2/pmos-wiki-exynos990.wikitext` | ✅ |
| 42 | Unofficial Pixel 6, Pixel 7 Pro and Galaxy S20 GPU bring-ups | `pages/agent-2/gh-thenoswad-*`, `gh-omamobile-*`, `gh-Bentlybro-*` | ⚠️ self-reported |
| 43 | Wiki table of Mali phones with working 3D, all on mainline kernels | subagent, wiki.nura.eco | ⚠️ |
| 44 | Android common kernel 5.15: panfrost without Valhall; MTK symbol list lacks `drm_sched_*` and `drm_gem_shmem_*` | subagent, `pages/agent-1/ack-android13-5.15-*` | ⚠️ |
| 45 | Venus over vtest is documented as "the simplest way to test Venus"; Mali r32p0 or later listed | `pages/agent-3/mesa-venus-rst-main.txt` | ✅ |
| 46 | Termux packages Venus with an Android Vulkan mode | `pages/agent-3/termux-virglrenderer-*` | ✅ |
| 47 | "Mali on Android can import dma-bufs but cannot export any memory"; DroidDeck frame timings | `pages/agent-3/droiddeck-docs-mali-venus.md` | ⚠️ self-reported |
| 48 | VirGL 55 against native Zink 187 in glmark2 on a G57 MC2 | `pages/agent-3/reddit-termux-mali-g57-1in8uo2.html` | ⚠️ self-reported |
| 49 | Mali vendor GLES fails under the VirGL server with `EGL_BAD_ACCESS` | `pages/agent-3/termux-issue-23042.html` | ✅ |
| 50 | kqprobe-android: kumquat server in an app, headless on MT6991 | `pages/agent-3/kqprobe-android-README.md` | ⚠️ self-reported |
| 51 | Vortek design, source availability and one-GPU-copy presentation | subagent, Vortek and Winlator source | ⚠️ |
| 52 | Driver feature tally by DDK release from vulkan.gpuinfo.org | subagent | ⚠️ |
| 53 | Droidspaces `--gpu` mirrors `/dev/mali*` and `/dev/dma_heap` | Droidspaces-OSS `src/hw/gpu.c` | ✅ |
| 54 | libhybris results on the Galaxy A16 | `repos/Droidspaces-Mali/README.md` | ✅ author's own record |

## Left out

- A claimed Odroid forum report of a Rockchip library on an Amlogic board. The page returned HTTP 403.
- Star counts as a measure of quality.
- Frame rates from game launchers that do not state the device or driver build.

## Could not reach

- **lore.kernel.org** returned a bot wall to every client, so no mailing list posts are cited. Mainline state was read from the kernel tree instead.
- **gitlab.freedesktop.org** and **wiki.nura.eco** block a browser user agent from curl. They were fetched through their APIs or with curl's default user agent.
- **GitLab issue comments** on virglrenderer returned HTTP 401. Only issue bodies were read there.
- **GitHub's unauthenticated API** rate limit cut one subagent off, so its repository dates come from one search snapshot.

## Sources

### The lab phone

- Samsung SM-A166P over adb, 6 December 2026. `device/probe1.txt`, `device/probe2.txt`, `device/vkjson.json`.

### Upstream Mesa and the kernel

- Mesa Panfrost documentation. https://docs.mesa3d.org/drivers/panfrost.html
- Mesa main at commit `aef7195d`, 5 December 2026. https://gitlab.freedesktop.org/mesa/mesa
- Mesa issue 12350, "panvk: Make support of Android Surfaceflinger Backend", 22 December 2024. https://gitlab.freedesktop.org/mesa/mesa/-/issues/12350
- Mesa issue 12360, 23 December 2024. https://gitlab.freedesktop.org/mesa/mesa/-/issues/12360
- Mesa issue 16219, "would a submission/fencing seam in pan_kmod_ops be acceptable upstream?", 30 August 2026. https://gitlab.freedesktop.org/mesa/mesa/-/issues/16219
- Linux kernel, `drivers/gpu/drm/panfrost` and `drivers/gpu/drm/panthor`, tags v5.1 to v7.3. https://github.com/torvalds/linux
- Collabora, "Release the panthor!", 4 March 2024. https://www.collabora.com/news-and-blog/news-and-events/release-the-panthor.html
- Android common kernel, branch `android13-5.15`. https://android.googlesource.com/kernel/common
- ChromeOS kernel patch "drm/panfrost: nerf driver by changing compat string", 9 December 2021. https://chromium.googlesource.com/chromiumos/third_party/kernel-rebase-patches

### Mesa on kbase

- zenithblue-oss/panvk-kbase-android, commit `cf70e02`, 31 October 2026. https://github.com/zenithblue-oss/panvk-kbase-android
- JimVulkan/mali-panvk. https://github.com/JimVulkan/mali-panvk
- apexspan-svg/mesa-panvk-mali-g57. https://github.com/apexspan-svg/mesa-panvk-mali-g57
- SaicharanKandukuri/tensor-g1-proot-gpu, branch `research/pixel6a-panvk-v9-jm`, 29 October 2026. https://github.com/SaicharanKandukuri/tensor-g1-proot-gpu
- Alhkxsj/mesa. https://github.com/Alhkxsj/mesa
- lfdevs/mesa-for-android-container, README, discussion 132 and release `panvk-27.0.0-devel-20261025-r1`. https://github.com/lfdevs/mesa-for-android-container
- termux-packages pull request 33780, 1 December 2026. https://github.com/termux/termux-packages/pull/33780
- kawanakaiku/mesa-panfrost-kbase. https://github.com/kawanakaiku/mesa-panfrost-kbase
- manoedinata/mesa-kbase-j4lte. https://github.com/manoedinata/mesa-kbase-j4lte
- tokokudo/panfork. https://github.com/tokokudo/panfork
- ROCKNIX/mesa-panfork, last commit 20 November 2023. https://github.com/ROCKNIX/mesa-panfork
- Panfork's retired repository. https://gitlab.com/panfork/mesa
- leo-snczki/tessera-linux-mali, branch `feat/mali-gpu`. https://github.com/leo-snczki/tessera-linux-mali
- SuperTurtleDev/anland, branches `legacy` and `main`, and pull request 148, closed unmerged 4 December 2026. https://github.com/SuperTurtleDev/anland
- eMoonT/anland-mali, `doc/MediaTek.md` and `CHANGES-dimensity.md`, 6 December 2026. https://github.com/eMoonT/anland-mali

### The kbase kernel driver

- Arm Valhall kernel driver tarballs, r31p0 to r54p0. https://developer.arm.com/downloads/-/mali-drivers/valhall-kernel
- Google Pixel Mali driver. https://android.googlesource.com/kernel/google-modules/gpu
- Motorola MT6835 vendor modules. https://github.com/BobTheBlinker/android_kernel_motorola_mt6835-modules
- LineageOS Exynos kernels. https://github.com/LineageOS/android_kernel_samsung_exynos9820
- funnymdzz/mali_fxxker, 14 July 2026. https://github.com/funnymdzz/mali_fxxker
- yoshi3jp, commit `87003e5`, 25 May 2026. https://github.com/yoshi3jp/android_kernel_samsung_a25ex_mt6835/commit/87003e599eaf2b67bb93523021ca70e7c51f7dca

### Vendor libraries for glibc

- MediaTek Genio libmali. https://gitlab.com/mediatek/aiot/rity/libmali
- Rockchip libmali mirror. https://github.com/JeffyCN/mirrors/tree/libmali
- CoreELEC opengl-meson. https://github.com/CoreELEC/opengl-meson
- Arm community forum threads 52612, 9200, 11151 and 57744. https://community.arm.com/support-forums/
- funnymdzz/libmali-g610-g710-chroot, 26 July 2026. https://github.com/funnymdzz/libmali-g610-g710-chroot
- Arm's Vulkan WSI layer. https://gitlab.freedesktop.org/mesa/vulkan-wsi-layer

### Mainline phones

- Nura rename announcement, 27 September 2026. https://nura.eco/blog/2026/09/27/nura-rename/
- Nura wiki: Pixel 6, Exynos 990, Exynos 7, Hybris, 3D Acceleration and device pages. https://wiki.nura.eco
- pmaports at commit `6c101c52`, 5 December 2026. https://gitlab.postmarketos.org/postmarketOS/pmaports
- TheNoswad/pixel6-mainline-nura. https://github.com/TheNoswad/pixel6-mainline-nura
- derekross/omamobile, `docs/DEVICES.md` and `device/cheetah/GPU-PLAN.md`. https://github.com/derekross/omamobile
- Bentlybro/z3s-mainline-linux, `docs/GPU_BRINGUP.md`, 27 July 2026. https://github.com/Bentlybro/z3s-mainline-linux
- libhybris README, 9 September 2025. https://github.com/libhybris/libhybris
- FuriLabs issue tracker, issue 5. https://github.com/FuriLabs/issue-tracker/issues/5
- FOSDEM 2025, "Mainline vs libhybris: technicalities down to the buffer". https://archive.fosdem.org/2025/schedule/event/fosdem-2025-4917-mainline-vs-libhybris-technicalities-down-to-the-buffer/

### Remoting

- Mesa Venus documentation. https://docs.mesa3d.org/drivers/venus.html
- Termux `virglrenderer` package and pull requests 27906, 30848, 31351. https://github.com/termux/termux-packages/tree/master/packages/virglrenderer
- Termux issues 17579 and 23042. https://github.com/termux/termux-packages/issues/23042
- Collabora, "The state of GFX virtualization using virglrenderer", 15 January 2025. https://www.collabora.com/news-and-blog/blog/2025/01/15/the-state-of-gfx-virtualization-using-virglrenderer/
- DroidDeck, `docs/development/mali-venus.md`. https://github.com/Droid-Deck/DroidDeck
- kqprobe-android, 31 August 2026. https://github.com/lakitu12/kqprobe-android
- rutabaga_gfx. https://github.com/magma-gpu/rutabaga_gfx
- "Vortek Internals", parts 1 and 2, 1 June 2025. https://dev.to/possiblyquestionable/vortek-internals-part-1-command-buffers-3n7h
- Vortek client and Winlator app source. https://github.com/brunodev85/vortek
- Termux:X11. https://github.com/termux/termux-x11
- ZenFox3/Mali_Termux-WSI, README and makefile, pushed 6 December 2026. https://github.com/ZenFox3/Mali_Termux-WSI
- vulkan.gpuinfo.org, report 53328. https://vulkan.gpuinfo.org/displayreport.php?id=53328
- r/termux, "Mali termux native help", February 2025 (Wayback copy). http://web.archive.org/web/20250320152836/https://www.reddit.com/r/termux/comments/1in8uo2/mali_termux_native_help/

### The earlier libhybris attempt

- ravindu644/Droidspaces-Mali at commit `4b8f978`, 14 October 2026. Read for what was tried and what was measured. None of its methods or code is used here. https://github.com/ravindu644/Droidspaces-Mali

---

Previous: [Risks and open questions](09-risks-and-open-questions.md) | Back to: [Overview](README.md)
