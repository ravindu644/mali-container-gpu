# Galaxy A16 as root, detached, patched kbase loaded: vkcube on PanVK in the Debian 13 container, shown by
# Zygone with Android's UI up. XFCE is stopped meanwhile and started again at the end.
cd /data/local/tmp; DS=/data/local/Droidspaces/bin/droidspaces; O=/data/local/tmp/vk; rm -rf $O; mkdir -p $O; L=$O/log.txt
echo "before: sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)'" >> $L
pgrep -f 'zygone-guard start' > /dev/null || setsid ./zygone-guard start -n 'Debian 13' > $O/start.txt 2>&1 < /dev/null &
sleep 8
$DS -n 'Debian 13' run 'systemctl stop zygone-xfce zygone-x' >> $L 2>&1; sleep 4
$DS -n 'Debian 13' run '. /run/zygone/env; VK_DRIVER_FILES=/opt/lfdevs-panvk/icd.json timeout 25 vkcube --wsi wayland' > $O/vkcube.txt 2>&1 &
for t in 4 8 12 16; do sleep 4; screencap -p $O/cube-$t.png; done
wait
dumpsys SurfaceFlinger --list | grep -c 'zygone p' >> $L
echo "after: sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)'" >> $L
dmesg | grep -iE "mali|kbase" | tail -15 > $O/dmesg.txt
$DS -n 'Debian 13' run 'systemctl start zygone-x zygone-xfce'
chmod -R a+rX $O
