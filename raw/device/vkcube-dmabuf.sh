# Galaxy A16 as root, detached, patched kbase and vgem loaded: vkcube on the PanVK build with NEURAX's dma-buf
# patches (/opt/neurax-panvk), shown by Zygone with Android's UI up. Does Zygone get dma-bufs, does it show them
# without a copy, and how does SurfaceFlinger compose them. XFCE is stopped meanwhile.
cd /data/local/tmp; DS=/data/local/Droidspaces/bin/droidspaces; O=/data/local/tmp/vd; rm -rf $O; mkdir -p $O; L=$O/log.txt
MODE=${1:-dmabuf}   # dmabuf, or shm for PANVK_WSI_WAYLAND_DMABUF=0 as the control
ENV="VK_DRIVER_FILES=/opt/neurax-panvk/icd.json PANVK_KBASE_DRM_NODE=/dev/dri/renderD128"
[ "$MODE" = shm ] && ENV="$ENV PANVK_WSI_WAYLAND_DMABUF=0"
echo "mode=$MODE before: sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)' kbase=$(cat /sys/module/mali_kbase_mt6835/srcversion) dri=$(ls /dev/dri | tr '\n' ' ')" >> $L
pgrep -f 'zygone-guard start' > /dev/null || { setsid ./zygone-guard start -n 'Debian 13' > $O/start.txt 2>&1 < /dev/null & sleep 8; }
$DS -n 'Debian 13' run 'systemctl stop zygone-xfce zygone-x' >> $L 2>&1; sleep 4; logcat -c
$DS -n 'Debian 13' run ". /run/zygone/env; $ENV timeout 25 vkcube --wsi wayland" > $O/vkcube.txt 2>&1 &
sleep 12; dumpsys SurfaceFlinger > $O/sf.txt
for p in $(pgrep -f zygone.Screen); do echo "screen $p: $(for f in /proc/$p/fdinfo/*; do awk '/^exp_name:/{print $2}' $f; done | sort | uniq -c | tr '\n' ' ')" >> $L; done
for t in 14 17 20; do sleep 2; screencap -p $O/cube-$t.png; done
wait
echo "copied=$(logcat -d -s zygone:* | grep -c copied)" >> $L
grep -A1 "zygone picture" $O/sf.txt | grep -oE "composition=[A-Z]+" | sort | uniq -c >> $L
echo "after: sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)'" >> $L
logcat -d -s zygone:* > $O/logcat.txt
$DS -n 'Debian 13' run 'systemctl start zygone-x zygone-xfce'
chmod -R a+rX $O
