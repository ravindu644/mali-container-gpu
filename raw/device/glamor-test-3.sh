# In the A16's Debian 13 guest: does Xwayland's glamor start on Zink over PanVK with the third fork build
# (adds the Zink semaphore fix) in /opt/mali-mesa? the running desktop is stopped meanwhile and started again after.
M=/opt/mali-mesa; L=$M/usr/lib/aarch64-linux-gnu
export XDG_RUNTIME_DIR=/run/user/0 WAYLAND_DISPLAY=/run/zygone/wayland-0
G="LD_LIBRARY_PATH=$L LIBGL_DRIVERS_PATH=$L/dri GBM_BACKENDS_PATH=$L/gbm __EGL_VENDOR_LIBRARY_FILENAMES=$M/usr/share/glvnd/egl_vendor.d/50_mesa.json VK_DRIVER_FILES=$M/usr/share/vulkan/icd.d/panfrost_icd.aarch64.json PANVK_KBASE_DRM_NODE=/dev/dri/renderD128 MESA_LOADER_DRIVER_OVERRIDE=zink GALLIUM_DRIVER=zink"
systemctl stop zygone-plasma-mobile zygone-xfce zygone-x; sleep 3
env $G Xwayland :2 -fullscreen -noreset > /root/glamor-xw.log 2>&1 &
XW=$!; sleep 6
echo "xwayland alive: $(kill -0 $XW 2>/dev/null && echo yes || echo no)"
grep -vE "MESA: info|WARNING: panvk" /root/glamor-xw.log | grep -iE "glamor|EE|fatal|segment|error" | head -12
if kill -0 $XW 2>/dev/null; then
  DISPLAY=:2 env $G glxinfo -B 2>&1 | grep -E "renderer string|core profile version|DRI3|Error" | head -4
  DISPLAY=:2 env $G timeout 40 glmark2 --fullscreen -b build:use-vbo=true -b texture -b shading:shading=phong -b refract 2>&1 | grep -E "FPS|Score"
fi
kill $XW 2>/dev/null; sleep 1
systemctl start zygone-plasma-mobile; sleep 8; systemctl is-active zygone-plasma-mobile
