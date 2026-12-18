# Mali GPU acceleration for Linux containers on Android

Research date: 6 December 2026. Lab phone: Samsung Galaxy A16 5G (MediaTek MT6835, Mali-G57 MC2), read-only tests.

> [!TIP]
> **The 30-second version.** A Mali phone's kernel driver is Arm's `mali_kbase`, and until this year nothing built for a normal Linux distribution could talk to it. That changed between August and December 2026: community forks of Mesa's PanVK driver now speak kbase directly, the way Turnip speaks Qualcomm's KGSL. Prebuilt packages for glibc and musl containers were published on 5 December 2026. No libhybris and no new kernel are needed. The catch is that all of it is months old, self-reported and unreviewed, and that some kbase releases break inside a PID namespace until the kernel is patched. The working Mali phones under postmarketOS (now called Nura) do something else entirely: they replace the kernel, which a container on Android cannot do.

## Facts to remember

| Question | Answer | Status |
|---|---|---|
| Do Panfrost and PanVK need a newer kernel? | Upstream, yes: Linux 5.4 at least, 6.14 for the lab phone's GPU ID. The kbase forks, no. | ✅ |
| What decides whether a phone works? | Its kbase release and GPU model. Not its kernel version. | ✅ |
| Lab phone's GPU | Mali-G57, 2 cores, r0p1, product ID `0x9093`, Job Manager | ✅ |
| Lab phone's kbase | `r38p1-01eac0`, UK version 11.38, which is Arm's r43p0 code level | ✅ |
| Does a Mesa fork claim that exact chip? | Yes, two, both as Android or Termux builds | ⚠️ |
| Is there a glibc build? | Yes. Source in one fork, prebuilt for 17 distributions in another | ✅ exists, ⚠️ untested on G57 |
| Has it been run in Droidspaces? | One fork lists "Debian 13 in DroidSpaces" on a Pixel 7 (Mali-G710) | ⚠️ |
| Which kbase releases break in a PID namespace? | Arm's r43p0 and r44p0, and vendor trees built from them, the lab phone included | ✅ |
| Is kbase support in upstream Mesa? | No. Two maintainers say they are not against it. No merge request exists. | ✅ |
| How did the Pixel 6 and Galaxy S20 get Mali under postmarketOS? | Mainline kernel plus panfrost plus a patched Mesa, in unofficial trees. The official ports have no GPU. | ✅ official, ⚠️ unofficial |
| Can a container swap kbase for panfrost? | No. Android draws its own screen through kbase. | ⚠️ inferred |
| Slowest fallback that works everywhere | VirGL through ANGLE, which Droidspaces already has | ✅ |

## What this repository holds

The research pages above and below, and what was made for them: the scripts that ran on the phones
(`raw/device/`), the guests' systemd drop-ins for each Mesa build (`raw/neurax-ci-*/`, and the Galaxy S10's in
`raw/device/s10-dropins/`), the kernel changes for the Galaxy A16 and the Galaxy S10 (`raw/kernel/`), and the
benchmark logs and screenshots.

Left out, so `raw/sources.md` names files that are not here: the Mesa CI builds (they are in the Actions of
ravindu644/mesa-for-android-container), the patched kbase module, third-party clones and saved web pages, vendor
libraries, and full kernel logs.

Status marks: ✅ seen in the named source. ⚠️ self-reported by the project, or seen only by a research subagent, or inferred. ❌ not confirmed and left out of conclusions.

## The answer in four lines

1. **Use Mesa on kbase** as the main route. Start with the PanVK packages from [Mesa for Android Container](https://github.com/lfdevs/mesa-for-android-container), which Droidspaces already recommends for Adreno.
2. **Fix the kernel first** on phones whose kbase has the PID namespace bug. The lab phone is one.
3. **Keep VirGL as the fallback**, and look at Venus to replace it on newer drivers.
4. **Drop the other routes.** libhybris costs too much per phone, vendor glibc libraries cover too few GPUs, and mainline kernels cannot host Android.

## Pages

1. [How Mali graphics is put together](01-how-mali-graphics-works.md): the two driver halves, the two stacks, Mali generations, and a glossary.
2. [The routes compared](02-routes.md): all five routes on one table, the kernel-version question, and what to test first.
3. [Mesa on kbase](03-mesa-on-kbase.md): the PanVK and Panfrost forks that drive `/dev/mali0`, who made them and what they claim.
4. [Mainline phones](04-mainline-phones.md): how the Pixel 6, Pixel 7 and Galaxy S20 got Mali, and why it does not transfer.
5. [Remoting](05-remoting.md): VirGL, Venus, kumquat and Vortek, with measured costs.
6. [Vendor libraries for glibc](06-vendor-blobs.md): Arm's closed driver built for Linux boards, and four reasons it mostly fails on phones.
7. [The kernel side](07-kernel-side.md): kbase versions by phone, the PID namespace bug and its fixes, MediaTek's structure change.
8. [The lab phone](08-lab-phone.md): everything read from the Galaxy A16.
9. [Risks and open questions](09-risks-and-open-questions.md): the bad news, what was not confirmed, and names that look alike.
10. [References](references.md): every source and the fact-check table.

Raw material is in [`raw/`](raw/sources.md): saved pages, cloned repositories and the phone's output.

---

Next: [How Mali graphics is put together](01-how-mali-graphics-works.md)
