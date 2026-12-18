# 5. Remoting: let an Android process do the drawing

Remoting leaves the vendor driver where it works, in a bionic process on the Android side. The container sends that process a stream of drawing commands over a Unix socket and gets pixels or buffer handles back.

Its strength is that it needs nothing from the kernel and nothing GPU-specific. Its weakness is always the same: getting the finished frame back to the screen without copying it.

## The options side by side

| | What travels over the socket | Guest driver in the container | Works on Mali today | How the frame comes back |
|---|---|---|---|---|
| **VirGL** | OpenGL commands | Mesa `virpipe` | Yes, through ANGLE | Read back over the socket, a CPU copy |
| **Venus** | Vulkan commands | Mesa `venus` | Yes, with Android patches | CPU copy over vtest |
| **gfxstream / kumquat** | Vulkan commands | Mesa `gfxstream` | Headless only | Not working yet |
| **Vortek** | Vulkan commands | Winlator's own ICD | Yes | One GPU copy on the Android side |
| **In-process wrapper** | nothing, same process | none | Bionic clients only | Direct |

## VirGL

VirGL is what Droidspaces offers for Mali today.

- **How it works.** `virgl_test_server_android` runs in Termux. Mesa's `virpipe` driver in the container sends it a serialized OpenGL stream. The server replays the stream on Android's OpenGL ES (✅ Termux `virglrenderer` package recipe).
- **Mali needs ANGLE in the middle.** Mali's vendor OpenGL ES does not work with the server directly. On a Mali-G715 it fails with `EGL_BAD_ACCESS` (✅ Termux issue 23042, January 2025). The working chain is app, virpipe, socket, server, ANGLE, Vulkan, Mali. That is the `--angle-vulkan` flag in the Droidspaces documentation.
- **Presentation is a readback.** The server never puts anything on screen. The guest pulls the pixels back over the socket (✅ Mesa `virgl_vtest_winsys.c`).
- **It does the work twice.** Shaders are compiled in the guest and again on the host, and one host thread decodes every client's stream, so several OpenGL apps slow each other down (✅ Collabora blog, 15 January 2025).

Measured on a Mali-G57 MC2: glmark2 scored 55 through VirGL in a PRoot Debian, against 187 for Zink running natively in Termux on the same tablet (⚠️ self-reported, r/termux, February 2025).

Termux maintainers answered "No" when asked whether virpipe performance can improve (✅ Termux issue 17579, August 2023).

## Venus

Venus is the Vulkan counterpart of VirGL. It is a thin transport: the guest sends Vulkan calls nearly unchanged, so there is no second shader compile. Upstream describes it as able to get "close to" host performance (✅ Collabora blog, 15 January 2025).

**It does not need a virtual machine.** The Mesa documentation calls `virgl_test_server --venus` with `VN_DEBUG=vtest` in the guest "the simplest way to test Venus" (✅ Mesa Venus docs). One Termux guide says Venus "needs a virtio-gpu device that doesn't exist on Android". That is wrong for the vtest mode.

**It is packaged in Termux** (✅ termux-packages pull requests 27906, 30848, 31351):

1. `--venus` in the `virglrenderer` package since 6 January 2026.
2. A mode that uses Android's own Vulkan library since August 2026.
3. A guest driver package, `mesa-vulkan-icd-virtio`.

**What the host driver must have:** Vulkan 1.1 plus external memory extensions. The Mesa docs list "ARM Mali (Proprietary) r32p0 or later" among tested drivers.

**The Mali catch.** One project that built this for Mali phones found that "Mali on Android can import dma-bufs but cannot export any memory" (⚠️ DroidDeck `mali-venus.md`, October 2026). Unpatched upstream therefore hangs. There are two workarounds in use:

- **Termux** allocates an `AHardwareBuffer` and imports that.
- **DroidDeck** allocates from `/dev/dma_heap/system-uncached` and imports that.

**The presentation catch.** Venus over vtest has no dma-buf import on the guest side (✅ Mesa `vn_renderer_vtest.c`). The guest cannot hand a rendered buffer to a compositor, so it falls back to a software path with a CPU copy per frame.

Measured by DroidDeck on a Pixel 9 Pro (Mali-G715), a Unity game through DXVK at 720p (⚠️ self-reported prototype):

- 35 to 40 frames per second at first, 45 to 52 after tuning.
- The `memcpy` out of the readback buffer took 7 to 10 ms per frame from uncached memory, about 400 MB/s. After moving the readback to cached memory it took about 1.3 ms.

**OpenGL on top.** Zink over Venus is upstream's planned replacement for VirGL. On Mali it runs into the vendor driver's missing features, covered below.

## gfxstream and kumquat

gfxstream is Google's Vulkan remoting stack, used by the Android emulator. **Kumquat** is a server from the rutabaga project that speaks the same protocol over a socket with no virtual machine (✅ rutabaga_gfx README).

One project runs it for containers. **kqprobe-android** puts the kumquat server in an Android app and names Droidspaces as its target (⚠️ README, 31 August 2026):

- Verified on a MediaTek MT6991, where `vulkaninfo` in the container reports "Virtio-GPU GFXStream (Mali-G925-Immortalis MC12)".
- No zero-copy: the app cannot open `/dev/udmabuf`, so memory falls back to memfd.
- On-screen swapchains are untested.
- It needs a patched guest Mesa.

It also makes a claim worth testing: vendor Vulkan libraries "are only resolvable through the system `libvulkan.so` loader in an *app* linker namespace", so "a root/shell daemon cannot enumerate them". If true, any remoting server for Droidspaces has to live in an app, not in the root daemon.

## Vortek and the Wine launchers

Winlator is an Android app that runs Windows games through Wine in a glibc environment. Its author wrote **Vortek** because Mali had no Turnip.

- **Design.** A Vulkan ICD in the glibc guest serializes every call into shared-memory ring buffers. A bionic renderer inside the app calls the system Vulkan library (✅ "Vortek Internals", June 2025).
- **Presentation.** The server imports the X window's `AHardwareBuffer` as a Vulkan image and does one GPU copy into it. There is no CPU readback (✅ Vortek server source, `xwindow_swapchain.c`). This is the closest any remoting stack gets to zero-copy.
- **Source.** Client and server are public under LGPL-2.1 (✅ brunodev85/vortek and winlator-app). A claim elsewhere that "Vortek itself is closed source" is out of date.
- **Mali support** arrived in Winlator 10.0 on 28 February 2025.

Vortek is tied to Winlator's own X server and process model. Using it from a container would mean porting both ends.

**In-process wrappers** take a different road. Launchers such as GameNative ship their Linux userland built for bionic, so a small Mesa driver can `dlopen` Android's Vulkan library in the same process. This does not apply to a glibc or musl container. "The distro's Vulkan loader can't load an Android wrapper driver from inside the container" (✅ termux-desktop docs, August 2026).

[ZenFox3/Mali_Termux-WSI](https://github.com/ZenFox3/Mali_Termux-WSI) is the widest example of this kind. It runs in Termux, opens the vendor Mali driver from Android's `sphal` linker namespace, and wraps it in replacement `libvulkan`, `libEGL`, `libGL`, `libgbm` and `libdrm` libraries plus a VA-API driver on Android's MediaCodec. Its only glibc path is a build flag on the Vulkan library that switches to libhybris: "In a glibc guest, libhybris' `hybris_dlopen` is used instead" (✅ README and makefile, 6 December 2026). In a glibc container it is therefore the libhybris route, not a new one.

## What the vendor Vulkan driver lacks

Every remoting route ends at Arm's closed Vulkan driver, so its gaps become the container's gaps.

| DDK release | Android | Vulkan | Usable for Venus |
|---|---|---|---|
| r14 to r16 | 8 to 9 | mostly 1.0 | No |
| r18 to r24 | 10 | 1.1, no dma-buf import extension | Only through AHardwareBuffer |
| r26 to r52 | 11 to 15 | 1.1, or 1.3 from r38 on Valhall | Yes |
| r53 and later | 16 and later | 1.3 or 1.4 | Yes |

Source: ⚠️ a subagent's tally of vulkan.gpuinfo.org reports, queried 6 December 2026.

Missing features that Zink and DXVK ask for (✅ gpuinfo report 53328 for a G57 MC2 on r49p1; ✅ the lab phone's own dump agrees on extensions):

- `fillModeNonSolid`, `shaderClipDistance` and BC texture compression are absent in nearly every Mali report.
- `VK_EXT_robustness2` appears only from about r53.
- The driver's shader compiler crashes on geometry shaders that Zink generates, at `cmpbe_v2_compile_multiple_shaders` (⚠️ DroidDeck, on G610 r38p1 and G615 r44p1).

You met the same limits through libhybris: your own notes cap OpenGL at 3.1 and hide geometry shaders for the same crash.

This is the main argument for [Mesa on kbase](03-mesa-on-kbase.md) over any route that keeps Arm's Vulkan driver. The Mesa forks implement those missing features themselves.

## Where remoting fits

- **As the fallback.** It is the only route that works when a phone's kbase version is not supported by any Mesa fork, or when `/dev/mali0` cannot be opened from the container.
- **Venus over VirGL.** On drivers from r26 onward, Venus removes VirGL's double work. It is already packaged in Termux, next to the VirGL server Droidspaces starts today.
- **Not for the oldest phones.** Drivers at Vulkan 1.0 cannot host Venus or ANGLE-on-Vulkan. Those phones stay on VirGL with OpenGL ES, or software rendering.

No one has published a head-to-head of VirGL, Venus, a wrapper and native on one Mali device.

---

Previous: [Mainline phones](04-mainline-phones.md) | Next: [Vendor libraries for glibc](06-vendor-blobs.md)
