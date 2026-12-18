# S10 gralloc size mismatch: the Mesa side and prior art

Agent notes, 2026-12-19. Read-only research, nothing applied. Mesa fork at
`~/Documents/Git/forks/mesa-for-android-container`, branch `zygone/wayland-dmabuf`, HEAD `5c22007`.
Labels: [code] = read in code (file:line), [web] = URL, [inferred] = my reasoning.

## The numbers

- KWin buffer: stride ALIGN(1080*4, 64) = 4352; 4352*2140 = 9,313,280; page-aligned = 9,314,304. [code: pan_mod.c:986, pan_layout.c:181]
- Shell: ALIGN(2140,16) = 2144; 4352*2144 = 9,330,688 (exactly 2278 pages); + 4096 = 9,334,784. One data point fits
  `ALIGN(h,16) * stride + 4096`. [inferred, formula belongs to the gralloc RE agent]

## Allocation path, GBM to kbase dma-buf

1. `gbm_dri_bo_create` src/gbm/backends/dri/gbm_dri.c:905, always adds `__DRI_IMAGE_USE_SHARE` (:958), calls
   `dri_create_image` (:1041).
2. `dri_create_image` src/gallium/frontends/dri/dri2.c:869, SHARE -> `PIPE_BIND_SHARED` (:940-941),
   `resource_create_with_modifiers` (:1002) or `resource_create` (:1007).
3. Zink: `zink_resource_create_with_modifiers` zink_resource.c:2186 -> `resource_create` :1987 ->
   `resource_object_create` :1896 (`.shared = bind & PIPE_BIND_SHARED` :1914) -> `create_image` :1764 ->
   `setup_image_pnext` :1611 (VkExternalMemoryImageCreateInfo DMA_BUF :1636; modifier LIST for our own
   allocations :1665, EXPLICIT only for imports with a whandle :1644-1663).
4. `get_image_memory_requirement` :1055 (called :1878) -> `vkGetImageMemoryRequirements2`.
5. PanVK layout: `panvk_image_init_layouts` panvk_image.c:573 -> `pan_image_layout_init` pan_layout.c:67 ->
   `pan_mod_linear_init_slice_layout` pan_mod.c:927, row stride = ALIGN(w*bpp, 64) at :986 (64-byte minimum from :981),
   data_size_B = ALIGN(size, 4096) at pan_layout.c:181 (non-explicit path only).
6. `panvk_GetImageMemoryRequirements2` panvk_image.c:1492, size = `panvk_image_get_total_size()` :1514-1525.
7. Zink `allocate_bo` zink_resource.c:1188: `allocationSize = reqs->size` :1195, VkExportMemoryAllocateInfo
   :1214-1222, `zink_bo_create(reqs->size, ...)` :1313 -> zink_bo.c:570 -> `bo_create_internal` :238 ->
   `vkAllocateMemory` zink_bo.c:292.
8. `panvk_AllocateMemory` panvk_device_memory.c:58: exportable -> `shareable` -> `pan_kmod_bo_alloc(dev, NULL vm,
   allocationSize)` :120-140.
9. `kbase_kmod_bo_alloc` kbase_kmod.c:2910: no exclusive vm + dma_heap_fd (ION fd on 4.14) ->
   `kbase_kmod_bo_alloc_dmabuf` :2788, `.len = ALIGN_POT(size, page)` :2795, ION_IOC_ALLOC :2799-2809, then
   `kbase_kmod_import_dmabuf` :2819 / :2567 (BO size = va_pages * page, :2677).
10. Export: `zink_resource_get_handle` zink_resource.c:2451 -> `vkGetMemoryFdKHR` :2507 ->
    panvk_device_memory.c:465 -> `kbase_kmod_bo_export` kbase_kmod.c:3265.

## Where to pad

Image-aware, in PanVK memory requirements (step 6), for images whose layout PanVK chose itself. Zink then
allocates the bigger size end to end; layout, stride and descriptors stay. A constant pad in
`kbase_kmod_bo_alloc_dmabuf` (step 9) cannot produce the exact gralloc size, and Zygone's `adopt()` needs an
exact match (layer.c:203-205 compares the shell fd size with the guest fd size for equality).

With the pad, Zygone's current adopt() works unchanged for stride >= 4096:
lines = 9,334,784 / 4352 = 2144, shell(2144) = 9,334,784 = guest size. [inferred]

See the patch draft and risks in the agent report (copied below).

## Prior art

- Anland: Android allocates (dequeue from ANativeWindow), Linux imports the dma-buf. Finds the pixel fd by
  `lseek >= stride*4*height`. consumers/anland_v5/android_consumer/app/src/main/jni/native_consumer.c:421-489. [code]
- NEURAX-FX/panvk-kbase-android (zenithblue-oss is the same project): only the AHB -> PanVK import direction
  (patch 008, fd discovery + allocationSize from lseek), and 0133 gets dma-bufs from gralloc BLOBs on kernels
  without dma-heap. Nothing on Exynos gralloc sizes. Copies in neurax-patches/, HEAD in neurax-HEAD.txt. [code]
- Termux:X11: Android side `AHardwareBuffer_allocate` + `AHardwareBuffer_sendHandleToUnixSocket`; foreign fds
  are mmapped memfd (LORIEBUFFER_FD), never wrapped as gralloc. termux-x11/buffer.c:180-203, :356-365. [code]
- Mesa u_gralloc: cros, qcom, imapper4/5, libdrm, fallback. Only reads handles (import), no Exynos rules. [code]
- Google gchips gralloc4 (Tensor, Exynos lineage): linear RGB = byte_stride*alloc_height + EXT_SIZE (256);
  height-16 alignment only on Exynos YUV paths. Does not match the S10 number, so the S10 gralloc3 differs. [web]
  https://android.googlesource.com/platform/hardware/google/gchips/+/c8a041c524c5d4f14ea90b241140173951e19129/gralloc4/src/core/mali_gralloc_bufferallocation.cpp
- Old exynos5430 gralloc adds `ext_size` after page alignment. [web]
  https://git.cryptomilk.org/projects/android/android_hardware_samsung_slsi_exynos5430.git/tree/gralloc/gralloc.cpp?h=MOBICORE
- libhybris/Halium: no source found on wrapping foreign dma-bufs into Exynos gralloc. [web, negative]

Conclusion: everyone else lets Android allocate and Linux import. Nobody found wraps a Linux-allocated
dma-buf into Exynos gralloc.

## Patch draft (not applied)

panvk_image.h, struct panvk_image (:35):

    /* Size gralloc would give this image, 0 unless PANVK_GRALLOC_PAD is set. */
    uint64_t gralloc_size_B;

panvk_image.c, top-level:

    DEBUG_GET_ONCE_BOOL_OPTION(gralloc_pad, "PANVK_GRALLOC_PAD", false)

panvk_image.c, end of the plane loop in panvk_image_init_layouts() (after :647):

    /* A linear dma-buf the Android side wraps into a gralloc buffer must be as
     * large as gralloc would make it (Exynos 9820: rows to 16, plus a page).
     * Only the memory grows; stride and layout stay. Imports keep their size. */
    if (debug_get_option_gralloc_pad() && !explicit_info &&
        image->plane_count == 1 &&
        image->vk.drm_format_mod == DRM_FORMAT_MOD_LINEAR &&
        (image->vk.external_handle_types &
         VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT)) {
       const struct pan_image_slice_layout *s =
          &image->planes[0].plane.layout.slices[0];
       image->gralloc_size_B =
          ALIGN_POT((uint64_t)s->tiled_or_linear.row_stride_B *
                    ALIGN_POT(image->vk.extent.height, 16), 4096) + 4096;
    }

panvk_image.c:1525 in panvk_GetImageMemoryRequirements2():

    pMemoryRequirements->memoryRequirements.size =
       MAX2(size, image->gralloc_size_B);
