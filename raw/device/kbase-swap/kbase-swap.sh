# Galaxy A16 as root, detached (setsid sh kbase-swap.sh &): swap the stock mali_kbase_mt6835 for the patched
# one (pid namespace fix, kernel commit 8fc369499) without flashing. Puts the stock module back if the patched
# one does not load, and always starts everything again.
#
# Stopping Android's UI brings kbase's refcount to 0, but that is not enough: the hardware composer and the
# media and camera HALs still hold sync_file fences that kbase made, and when one is closed after rmmod its
# lock points into the unloaded module (kernel panic, 13 October and 18 December 2026). So they stop too, as
# in the swap that worked on 13 October.
KO=${1:-/data/local/tmp/mali_kbase_mt6835.ko}
HALS="vendor.hwcomposer-3-1 vendor.gralloc-4-0 gpu camerahalserver cameraserver media media.swcodec
android-hardware-media-c2-hal-1-2 samsung-software-media-c2-hal-1-0 vendor.media.omx
vender.mediatek.hardware.pq_aidl-default"
O=/data/local/tmp/kb; rm -rf $O; mkdir -p $O; L=$O/log.txt
st() { echo "$1: refcount=$(cat /sys/module/mali_kbase_mt6835/refcnt 2>/dev/null) src=$(cat /sys/module/mali_kbase_mt6835/srcversion 2>/dev/null) crashing='$(getprop sys.init.updatable_crashing)' sf=$(pidof surfaceflinger) ss=$(pidof system_server)" >> $L; }
st before
stop; for s in $HALS; do stop $s; done; sleep 4; st stopped
for p in /proc/[0-9]*; do
  f=$(ls -l $p/fd 2>/dev/null | grep -cE 'mali0|sync_file'); [ "$f" != 0 ] && echo "holder $(basename $p) $(cat $p/comm) $f" >> $L
done
if [ "$(cat /sys/module/mali_kbase_mt6835/refcnt)" = 0 ]; then
  rmmod mali_kbase_mt6835 >> $L 2>&1; echo "rmmod rc=$?" >> $L
  insmod $KO >> $L 2>&1; rc=$?; echo "insmod patched rc=$rc" >> $L
  if [ $rc != 0 ]; then insmod /vendor_dlkm/lib/modules/mali_kbase_mt6835.ko >> $L 2>&1; echo "insmod stock rc=$?" >> $L; fi
  sleep 1; st swapped
else
  echo "refcount not 0, nothing swapped" >> $L
fi
for s in $(echo $HALS | tr ' ' '\n' | sed -n '1!G;h;$p'); do start $s; done; start; sleep 30; st started
dmesg | grep -iE "mali|kbase" | tail -25 > $O/dmesg.txt; chmod -R a+rX $O
