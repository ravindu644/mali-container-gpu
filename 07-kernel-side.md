# 7. The kernel side: what kbase decides

Routes A, C and D all open `/dev/mali0` from inside the container. Three properties of the phone's kbase driver decide whether that works: its UAPI version, whether it survives a PID namespace, and whether the phone vendor changed its structures.

## The kernel version is not the variable

A phone's Linux version says little about its Mali driver. Vendor kernels carry several kbase releases side by side and select one at build time.

| Chip | Kernel | kbase releases in the tree | Which one is built |
|---|---|---|---|
| Exynos 9820 | 4.14 | r10p0 to r26p0, r32p1 | r16p0 before Android 10, r19p0 on 10, r26p0 on 11, r32p1 from 12 |
| Exynos 9611 | 4.14 | r16p0 to r38p1 | r38p1 from Android 13 |
| Exynos 850 | 4.19 | r19p0 to r38p1 | r32p1 up to Android 12, r38p1 from 13 |
| MediaTek MT6768 | 4.14 | r14p0 to r20p0 | r20p0 |
| MediaTek MT6853 | 4.14 | up to Valhall r25p0 | Valhall r25p0 |
| MediaTek MT6835 | 5.15 | r32p1, r37p0, r38p0, r38p1 | r38p1 |
| Tensor G1, Android 12 | 5.10 | | r32p1 |
| Tensor G1, Android 15 | 5.10 | | r48p0 |

Sources: ✅ Exynos 9820 `Kconfig` in the LineageOS kernel; ✅ MT6835 module source; ✅ Pixel `Kbuild` files; other rows ⚠️ subagent, from LineageOS and Xiaomi kernel trees.

A 4.14 phone on Android 12 has a newer Mali driver than a 4.14 phone on Android 10. Ask "which kbase release", not "which kernel".

To read it on a phone, as root:

```
cat /sys/module/mali_kbase*/version
cat /sys/class/misc/mali0/device/gpuinfo
```

On the lab phone the first prints `r38p1-01eac0 (UK version 11.38)`.

## UAPI versions

Each kbase release has a two-part UAPI version, called the UK version. Job Manager drivers use major 11. CSF drivers use major 1. The two are separate protocols with different `ioctl` numbering, so a JM userspace cannot talk to a CSF kernel.

Arm's own releases, read from the kernel driver tarballs on developer.arm.com (✅):

| Arm release | JM UAPI | Date |
|---|---|---|
| r32p0 | 11.31 | July 2021 |
| r36p0 | 11.34 | February 2022 |
| r37p0, r38p0, r38p1, r39p0 | 11.35 | 2022 |
| r41p0 | 11.36 | November 2022 |
| r43p0 | 11.38 | March 2023 |
| r44p0 | 11.39 | May 2023 |
| r48p0 | 11.43 | February 2024 |
| r51p0 | 11.48 | August 2024 |
| r53p0 | 11.49 | December 2024 |
| r54p0 | no JM code | January 2025 |

r53p0 is the last Arm release with Job Manager support.

> [!WARNING]
> A vendor's release label is not Arm's. MediaTek's "r38p1" for the MT6835 declares UAPI 11.38, which is the level of Arm's r43p0. Arm's own r38p1 is 11.35. Trust the UK version, not the name.

Midgard GPUs (the T series) have their own release numbering. A Midgard r26p0 is UAPI 11.11 (⚠️ kawanakaiku README) and has nothing to do with a Bifrost r26p0.

## The PID namespace bug

This is the bug your earlier work found on the lab phone. It is now known to at least three other projects.

**What happens.** When a program opens `/dev/mali0`, kbase creates a context and records which process owns it. Affected releases do this:

```c
kctx->tgid = current->tgid;
...
pid_struct = find_get_pid(kctx->tgid);
```

`current->tgid` is the process ID as the host sees it. `find_get_pid()` looks a number up in the caller's own PID namespace. Inside a container the two numberings differ. The lookup fails, or finds the wrong process.

**Which releases.** In Arm's own tarballs the namespace-dependent lookup is in exactly two releases (✅ read from all 14 tarballs from r36p0 to r48p0):

| Arm release | Context creation | In a PID namespace |
|---|---|---|
| r42p0 and earlier | no lookup | works |
| **r43p0, r44p0** | `find_get_pid(kctx->tgid)` | **fails** |
| r45p0 and later | `get_pid(task_tgid(current))` | works |

Vendors move this code around, so the label does not tell you:

- MediaTek's MT6835 "r38p1" has it, because it is Arm's r43p0 code (✅ MT6835 kernel source).
- Google's Pixel tree has it in the Android 14 branch labelled r38p1 and in r44p1. It is gone by r47p0 (✅ Pixel `mali_kbase_context.c` at 12 branches).
- Google's Android 13 branches, also labelled r38p1, do not have it.

The quick test is the UK version: **JM 11.38 or 11.39, or CSF 1.18 to 1.20, means check the source.** The certain test is `grep -rn find_get_pid` in the driver's `context/` directory.

**How it fails.** On the lab phone, context creation aborts with "Failed to get pid pointer" and the driver is unusable from the container. On a Pixel 7 it is worse: a kernel panic and reboot (⚠️ mali_fxxker README).

**Newer drivers are not automatically safe.** The Pixel 7 report is on r54p3, long after Arm's fix. The failure there is in Google's own frequency-scaling code, which repeats the mistake (⚠️ mali_fxxker README). Any vendor addition that looks a process up by number can do the same.

**A plain chroot is not affected.** A chroot has no PID namespace of its own. The same Pixel 7 report says "a plain chroot works".

### The published fixes

| Fix | Target | How |
|---|---|---|
| Your own patch | MT6835, r38p1 | keeps a reference to `current->group_leader` instead of looking the number up |
| [yoshi3jp kernel commit 87003e5](https://github.com/yoshi3jp/android_kernel_samsung_a25ex_mt6835/commit/87003e599eaf2b67bb93523021ca70e7c51f7dca) | MT6835, r38p1 | changes the stored numbers to `task_pid_nr(...)` |
| [funnymdzz/mali_fxxker](https://github.com/funnymdzz/mali_fxxker) | Pixel 7, r54p3 | binary-patches the stock module and rebuilds `vendor_dlkm` and `vbmeta` |

> [!WARNING]
> The second fix may not do what its message says. `task_pid_nr()` returns the global process ID, which is the same number `current->tgid` already held. The commit message describes storing "namespace-visible PID numbers", which would be `task_pid_vnr()`. This is a reading of the patch, not a test of it. The PanVK fork's documentation links to this commit as a reference fix.

Arm's own fix, from r45p0, is the smallest: take the `struct pid` of the current process directly with `get_pid(task_tgid(current))`, which involves no number and no namespace.

### Where the fix has to go

- **GKI phones (5.10 and later):** kbase is a module in `vendor_dlkm`. The fix replaces that one module.
- **Older phones (4.14, 4.19):** kbase is usually built into the kernel image, so the fix is a kernel rebuild.

Either way this is a per-phone kernel change. It is the one part of route A that cannot be shipped as a userspace package.

## MediaTek's atom layout

MediaTek phone kernels append a `frame_nr` field to the job atom structure. A userspace driver that submits Arm's standard layout is refused. Details are on [page 6](06-vendor-blobs.md).

For route A this is handled: the Mesa forks probe the atom size at start. For route C it is a likely failure.

## Old drivers

The widest Mesa fork marks kbase before UAPI 11.22 as work in progress. Those drivers use a 48-byte atom (✅ zenithblue patch text: "the r1x/r2x drivers of most Mali-G71 and G72").

That puts Android 10-era drivers such as r19p0 and r20p0 outside route A for now. One separate fork targets UAPI 11.11 on a Mali-T880 (⚠️ kawanakaiku).

## Device node access

- **File permissions.** On the lab phone `/dev/mali0` is world read-write.
- **What Droidspaces does.** In `--gpu` mode it mirrors `/dev/mali*` and everything in `/dev/dma_heap` into the container's private `/dev`, owned by a GPU group (✅ `src/hw/gpu.c`). The plumbing route A needs is already there.
- **SELinux.** The node's type is `gpu_device`. Whether policy lets the container's domain issue every kbase `ioctl` was not tested. The PanVK fork's documentation warns that "seeing a device node does not guarantee that its ioctls are permitted".

---

Previous: [Vendor libraries for glibc](06-vendor-blobs.md) | Next: [The lab phone](08-lab-phone.md)
