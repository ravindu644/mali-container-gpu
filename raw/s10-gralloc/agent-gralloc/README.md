# Why createFromHandle refuses KWin's buffer on the S10 (gralloc.exynos9820.so)

Research notes, 2026-12-19. Binaries: `../gralloc.exynos9820.so` (sha256 a28b249e...ec2d), `../libexynosgraphicbuffer.so`,
`../android.hardware.graphics.mapper@2.0-impl-2.1.so`.

Labels: [bin] = read in the S10 binary (address given), [src] = read in source (path or URL), [inf] = inferred.

## Files here

- `gralloc.exynos9820.dis`, `mapper.dis`, `libexynosgraphicbuffer.dis`: llvm-objdump (NDK 27.2) disassembly.
- `derive.s`: `mali_gralloc_derive_format_and_size` cut out of the above.
- `src/lineage-slsi-linaro-exynos`: https://github.com/LineageOS/android_hardware_samsung_slsi-linaro_exynos (5790b0e), `gralloc/gralloc3` matches the binary (same `pad_align` signature).
- `src/exynos9810-hardware_samsung_slsi`: https://github.com/samsungexynos9810/hardware_samsung_slsi (19c1baa), `exynos/gralloc3/src`, older copy of the same code.
- REA (Hopper) pseudocode of `mali_gralloc_ion_map`: evidence `ev_0096abebf5b2805a50e250cb3c8c45bc2e9ab3d31d7662c08de08f1291161dde`, agrees with the disassembly.

## 1. Size formula (linear BGRA/RGBA/RGBX 8888)

```
alloc_w     = align(w, 16)                         format table align_w = 16
byte_stride = align(alloc_w * 4, 64)               hw_align 64 for RGB, cpu_align 16 px * 4 = 64
alloc_h     = align(h, 16)                         format table align_h = 16, no usage changes it
size        = byte_stride * alloc_h + 256 + (w % 128 ? 512 : 0)     -> handle int `size`
fd0 bytes   = round_up(size, 4096)                 ION rounds to pages
fd1         = 4096, the shared attribute region (always the last fd, never mmapped by gralloc_map)
```

1080x2140: stride 4352, alloc_h 2144, size = 9,330,688 + 768 = 9,331,456, fd0 = 9,334,784 (2279 pages). Matches what Zygone saw.

Evidence:
- [bin] `formats` table at 0x5ce0, 28-byte entries: ids 0x1 RGBA, 0x2 RGBX, 0x3 RGB888, 0x4 RGB565, 0x5 BGRA, 0x16 FP16,
  0x2b 1010102 all have align_w 16, align_h 16, align_w_cpu 16, tile 1. Only BLOB/RAW/DEPTH/Y410 have align_h 1 or 2.
- [bin] tail of derive at 0xb24c..0xb268: `add x10, x8, #0x100` (EXT_SIZE, "MFC requires EXT_SIZE padding"), then
  `tst w9, #0x7f` on the width and `add x8, x8, #0x300` (EXT_SIZE + MSCL_EXT_SIZE 512) when width % 128 != 0.
  Stored to descriptor +0x30 (size). Layer count multiply at 0xb204..0xb248.
- [src] `mali_gralloc_bufferallocation.cpp`: `get_pixel_w_h()` aligns height to `format.align_h`, `calc_allocation_size()`
  body = byte_stride * alloc_height, `mali_gralloc_derive_format_and_size()` adds `EXT_SIZE` (256) and `MSCL_EXT_SIZE` (512)
  under `GRALLOC_MSCL_ALIGN_RESTRICTION`.

## 2. What import checks

AHardwareBuffer_createFromHandle(CLONE) -> GraphicBufferMapper::importBuffer -> IMapper 2.1 importBuffer, then validateBufferSize.
Mapper is AOSP passthrough `Gralloc1HalImpl` [bin, symbol names in mapper .so].

a) importBuffer -> `mali_gralloc1_import_buffer` -> `native_handle_clone`, `private_handle_t::validate` (magic 0x3141592,
   numFds + numInts), `mali_gralloc_reference_retain` -> `mali_gralloc_ion_map` -> `gralloc_map`:
   for every ion fd (numFds - 1, so fd0 only): `mmap(0, hnd->sizes[i], RW, SHARED, fds[i], 0)`; failure fails the import.
   [bin] 0xd680..0xd964: mmap length = `ldrsw [hnd + 0x88 + 4*i]`, fd = `[hnd + 0xc + 4*i]`.
   The kernel refuses an mmap longer than the dma-buf: `dma_buf_mmap_internal` returns -EINVAL when
   `vm_pgoff + vma_pages > dmabuf->size >> PAGE_SHIFT` [src, ~/Documents/Kernels/M62-backport/drivers/dma-buf/dma-buf.c:136].
   So the real fd must be >= round_up(handle size, 4096). **This is the check that fails today** (9,334,784 > 9,314,304).
   mmap is skipped when: AFBC (`hnd+0x108` is_compressible), HFR flag (flags bit 6), or producer_usage has
   PROTECTED (bit 14), SECURE_CAMERA_RESERVED (bit 31) or NOZEROED (bit 58): mask 0x0400000080004000 at 0xd85c [bin].
   CPU usage bits do not matter: the mmap happens with or without them.
b) validateBufferSize -> `mali_gralloc1_validate_buffer_size` [bin ~0x107e0..0x10944]: derives size again from the
   createFromHandle desc (w, h, format, usage) and fails if `derived > hnd->size` (`ldrsw [hnd+0x88]`, "Buf size mismatch"),
   then requires `hnd->stride ([hnd+0x94]) == desc stride`. It does not look at the fd. It is ">=", not exact.
c) `import_exynos_ion_handles` failing is not fatal [src, mali_gralloc_reference.cpp].

`size` and `sizes[0]` are one union, so the int that b) needs to be big is the same int that a) mmaps.

private_handle_t offsets (64-bit, [bin] confirmed for 0x24, 0x38, 0x47, 0x64, 0x88, 0x94, 0x108):
0x0c fds[5], 0x20 magic, 0x24 flags, 0x28 width, 0x2c height, 0x38 producer_usage, 0x40 consumer_usage,
0x58 plane_info[3] (offset, byte_stride, alloc_width, alloc_height...), 0x64 plane_info[0].alloc_height (= vstride,
`ExynosGraphicBufferMeta::get_vstride` reads +0x64 [bin libexynosgraphicbuffer 0x30cc]), 0x88 size/sizes[3], 0x94 stride.

## 3. Can Zygone choose format/usage/height for an exact fd match? No.

- Every linear RGB format has align_h 16 and every allocation gets +256 (+512 when w % 128). No usage changes either.
- For a 1080-wide shell the fd is round_up(4352*align16(H) + 768, 4096). With H = 2140 that is 2279 pages, with
  H <= 2128 at most 2262 pages; the guest has 2274. No H gives 2274, and H = 2128 shows 12 fewer lines than the guest.
- Rewriting the copied `size` int down to the guest's size passes the mmap but fails validateBufferSize (derived 9,331,456).

What does work on Zygone's side without Mesa, with caveats:

- Allocate the shell with usage bit 58 (gralloc1 PRODUCER_USAGE_PRIVATE_9 = Samsung NOZEROED = AHB `VENDOR_14`).
  gralloc_map then skips the mmap, validateBufferSize passes because the shell's `size` was derived for the same w/h.
  The shell's own ION buffer gets ION_FLAG_NOZEROED (8) [bin 0xc754..0xc778] and cannot be mmapped (ion_mmap -EACCES,
  [src] M62-backport ion.c:322), which does not matter since its memory is thrown away.
  Caveats [inf, not tested]: bit 58 means nothing standard, on other vendors it may mean something else, so it must be
  gated to this gralloc; the picture cannot be CPU-locked (bases[0] stays 0); Zygone's "same size" fd search has to
  pick fd0 by another rule.
- Remaining risk for the overlay: DECON checks `src.f_w * src.f_h * 4 <= dma_buf->size`
  ([src] M62-backport drivers/video/fbdev/exynos/dpu20/decon_core.c:1764). If the HWC fills f_h from vstride
  (plane_info[0].alloc_height = 2144) the overlay needs 1088*2144*4 = 9,330,688 bytes and the guest's 9,314,304 is
  refused at present. Whether this HWC uses vstride is [inf] (HWC binary not pulled). Rewriting +0x64 to the guest
  height would dodge it, but that is more layout poking.

## 4. What a guest buffer must be for this gralloc

```
stride_bytes == align(align(w, 16) * 4, 64)
dmabuf_size  >= round_up(stride_bytes * align(h, 16) + 256 + (w % 128 ? 512 : 0), 4096)
```

Simple rule for a Mesa patch: allocate align(h, 16) lines and one extra page. That always covers the formula, and it also
covers the DECON vstride check. For 1080x2140: 9,334,784 bytes (20,480 more than now). If the export is exactly this size,
Zygone's current `lines = size / stride` gives 2144, the shell gets the same fd size, and its exact-match search works as is.
