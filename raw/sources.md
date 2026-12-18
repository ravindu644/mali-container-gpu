# Sources (main agent)

Fetched 2026-12-06 unless noted. Subagent sources are under `pages/agent-N/`.

| Source | What it is | Path on disk |
|---|---|---|
| Lab phone SM-A166P over adb (shell user) | props, module list, /dev nodes, kernel config, vendor GPU libraries | `device/probe1.txt` |
| Lab phone SM-A166P over adb (root, read-only) | Mali gpuinfo, kbase version, DT compatible, DRM driver | `device/probe2.txt` |
| Lab phone `cmd gpu vkjson` | Vulkan version, driver info, device and instance extensions | `device/vkjson.json` |
| https://github.com/ravindu644/Droidspaces-Mali @ 4b8f978 (2026-10-14) | the earlier libhybris attempt, read for facts only | `repos/Droidspaces-Mali/` |
| https://android.googlesource.com/kernel/google-modules/gpu (branch list) | Google's public Pixel mali_kbase tree | `pages/main/gpu-refs.txt` |
| same repo, `mali_kbase/Kbuild` and `mali_kbase/context/mali_kbase_context.c` at 12 branches | kbase release name and the PID lookup in context creation, r32p1 to r52p0 | `pages/main/kbase-android-gs-*` |
| Droidspaces-OSS `Documentation/Graphics-and-Audio.md`, `src/hw/gpu.c` (local tree) | what the runtime does for GPU today | in the repo |

## Subagent material

| Folder | Angle | Files |
|---|---|---|
| `pages/agent-1/` | upstream Mesa and kernel, Mesa on kbase | 111 |
| `pages/agent-2/` | postmarketOS (Nura), mainline ports, libhybris distributions | 196 |
| `pages/agent-3/` | VirGL, Venus, gfxstream, Vortek, wrappers | 193 |
| `pages/agent-4/` | kbase UAPI, vendor glibc libraries | 76 |
| `pages/main/` | main-pass fetches: Pixel kbase source, kernel fixes, Mesa for Android Container | 33 |
| `repos/` | shallow clones and tarballs read as source, nothing executed | |

The full source list with dates and the fact-check table is in `../references.md`.
