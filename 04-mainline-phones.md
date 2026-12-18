# 4. Mainline phones: how the Pixel 6 and Galaxy S20 got Mali

The working Mali phones you have seen under postmarketOS all did the same thing. They threw away the vendor kernel, booted a mainline one, and let `panfrost` or `panthor` own the GPU. None of them runs on an Android kernel, and none of them keeps Android.

> [!NOTE]
> postmarketOS renamed itself to **Nura** on 27 September 2026. It is the same project, not a fork. "From now on this project is known as Nura!" (✅ nura.eco blog, 27 September 2026). The old wiki address redirects to wiki.nura.eco. Package names still say `postmarketos`.

## The recipe every port follows

1. **Boot a mainline or close-to-mainline kernel** for the chip. This is the large part and takes a community years.
2. **Add a GPU node to the device tree**: the register address, three interrupts, a clock, a power domain and voltage supplies.
3. **Make the power and clock work.** On phones these are often controlled by firmware, not by Linux. Ports stub them out and rely on whatever state the bootloader left.
4. **Add the GPU model to the kernel driver** if panfrost does not know it. Mainline panfrost has no entry for the G77 or G78 (✅ torvalds/linux master, 6 December 2026).
5. **Add the GPU model to Mesa** for the same reason.
6. **Use a software-drawn display.** Most of these ports have no working display driver, so the GPU renders and a plain framebuffer shows the result.

## Pixel 6, 7 and 8

**The official Nura port has no GPU.** The Pixel 6, 6 Pro and 6a wiki pages list 3D as "N" or blank. The kernel package is a close-to-mainline 7.3-rc6 fork with panfrost built in, but its panfrost has no G78 entry (✅ wiki.nura.eco device pages, October 2026; pmaports at commit 6c101c52).

**Unofficial trees do have it**, all from October and November 2026 (⚠️ self-reported):

- **Pixel 6, TheNoswad/pixel6-mainline-nura.** An overlay on a personal mainline tree plus 38 patches and a patched Mesa. It lists "Display, touch, GPU (OpenGL ES, panfrost)". Its README says it is unofficial, AI-assisted, and that "none of it is sent upstream".
- **Pixel 6 Pro, omamobile.** Arch Linux ARM on mainline 7.3-rc6 plus patches. GPU status is "partial". The kernel needed a new device tree binding, the G78 model ID, and a quirk to force 64-bit page tables. Without the quirk, "every fragment job faulted".
- **Pixel 7 Pro, omamobile.** Mali-G710 on panthor, with OpenGL ES 3.1 and Vulkan 1.4 from PanVK.

The Pixel 7 Pro write-up shows what a port has to work around:

- **Clock:** a fixed 151 MHz stub, because Google's kernel never sets GPU clock rates from Linux. A firmware interface called ACPM does it.
- **Power:** no power domain driver. The port depends on the bootloader leaving the GPU powered, and passes `pd_ignore_unused clk_ignore_unused` to keep the kernel from turning it off.
- **Firmware:** Arm's generic CSF firmware from linux-firmware. Google's own firmware file "is a kbase-ABI blob" and must not be used with panthor.
- **Risk:** reading one GPU power register through `/dev/mem` crashed the phone during the research.

## Galaxy S20 (Exynos 990, Mali-G77)

**The official Nura port has no GPU.** The Exynos 990 wiki page says the "GPU can initialize however it does not have an userspace driver in Mesa" (✅ wiki.nura.eco, 14 May 2026). The S20 pages list 3D as "N", and the devices are not packaged.

**Two personal repositories report it working** (⚠️ self-reported):

- **Bentlybro/z3s-mainline-linux** (S20 Ultra, July 2026) runs Debian on a 6.12 mainline fork and says outright "This is not postmarketOS". Its fixes: the G77 added to panfrost, a new power domain configuration because the stock one timed out, a fixed 800 MHz clock stub, and a G77 entry in Mesa. A later note in the same write-up says accelerated KWin "is not stable".
- **bshbsh404/galaxy-s20fe-mainline-linux** (S20 FE, September 2026) carries 24 kernel patches and 15 Mesa patches.

## Where the official wiki says 3D works

These are the Mali phones where Nura's own wiki marks 3D as working (✅ wiki pages, September to November 2026). Every one is on a mainline or close-to-mainline kernel with panfrost.

| Chip | GPU | Example phone | Kernel |
|---|---|---|---|
| Exynos 7870 | T830 | Galaxy J6, J7 2016 | mainline 6.15 plus patches |
| Exynos 850 | G52 | Galaxy A21s | mainline fork 7.2.0 |
| MediaTek MT6785 | G76 | Redmi Note 8 Pro | mainline fork 6.16.4 |
| MediaTek MT6768 | G52 | Redmi 9 | mainline fork 6.16.0, "GPU sometimes works" |
| MediaTek MT6757 | T880 | Xperia XA1 Ultra | mainline fork 6.18.0 |
| Unisoc UMS9230 | G57 | Jolla C2 | close-to-mainline 7.2-rc6 |

The same GPU on a vendor kernel gets nothing. The Redmi Note 10S has the same G76 as the Redmi Note 8 Pro, runs downstream 4.14, and is marked 3D "N".

MediaTek phone chips with no mainline GPU support at all include the MT6835, the lab phone's chip. It has no device tree in mainline Linux.

## What Nura does on a vendor kernel

Nothing with the GPU.

- **Policy:** the downstream category is "only advised to be used as a step towards using mainline" (✅ Nura device categorization docs).
- **libhybris:** "libhybris has been dropped from Nura" (✅ wiki.nura.eco Hybris page, 22 October 2026).
- **Vendor libraries:** the 3D acceleration wiki page lists only lima and panfrost for Mali.
- **Result:** no Mali device on a downstream kernel is marked as having working 3D in the wiki's device table. The fallback is software rendering.

## The libhybris distributions

Ubuntu Touch, Droidian, FuriOS and Sailfish OS keep the Android kernel and reach the GPU through libhybris (✅ libhybris README, 9 September 2025). Their documented limits match what you ran into:

- **OpenGL ES only.** A FuriLabs maintainer: "phone GPUs don't support OpenGL, they support OpenGLES". Apps that ask for desktop OpenGL fail (✅ FuriLabs issue tracker, issue 5, June 2024).
- **Per-toolkit forks.** FuriLabs maintains its own forks of GTK 3, GTK 4, Qt 6, Mutter and wlroots.
- **No standard buffer path.** A 2025 FOSDEM talk by a UBports developer explains that libhybris compositors must talk to Android's hardware composer service, because Android's graphics buffers "don't translate over one to one" to dma-bufs (✅ FOSDEM 2025).

FuriLabs is building GBM and DRM look-alikes on top of libhybris, not leaving it (⚠️ inferred from its May 2026 repositories).

## Why none of this transfers to a container

A container on Android cannot swap the kernel's GPU driver. Android's own screen is drawn through `mali_kbase`, and if kbase lets go of the GPU, `/dev/mali0` goes away and Android has no driver.

Doing it anyway would mean running Android itself on Mesa, as GloDroid does on development boards. No one has published that for a retail Exynos, MediaTek or Tensor phone.

The lab phone shows the size of the kernel work. Its 5.15 kernel has a panfrost that knows Midgard and Bifrost only, the MediaTek symbol list lacks the DRM scheduler and shared-memory helpers panfrost needs, and the chip has no mainline device tree (✅ android13-5.15 common kernel source). No backport of panfrost or panthor to any Android phone kernel was found.

The useful thing mainline ports give a container is indirect. Their Mesa patches for the G77, G78 and G710 model tables are the same patches the kbase forks on [page 3](03-mesa-on-kbase.md) carry.

---

Previous: [Mesa on kbase](03-mesa-on-kbase.md) | Next: [Remoting](05-remoting.md)
