# A16 as root, detached: swap the stock mali_kbase_mt6835 for the patched one (pid namespace fix), Android's UI
# stopped meanwhile. Puts the stock module back if the patched one does not load. Always ends with start.
O=/data/local/tmp/kb; rm -rf $O; mkdir -p $O; L=$O/log.txt
st() { echo "$1: refcount=$(cat /sys/module/mali_kbase_mt6835/refcnt 2>/dev/null) src=$(cat /sys/module/mali_kbase_mt6835/srcversion 2>/dev/null) crashing='$(getprop sys.init.updatable_crashing)' sf=$(pidof surfaceflinger) ss=$(pidof system_server)" >> $L; }
st before
kill -TERM $(pgrep -f 'zygone-guard start') 2>/dev/null; sleep 4
stop; sleep 4; st stopped
for p in /proc/[0-9]*; do ls -l $p/fd 2>/dev/null | grep -q mali0 && echo "holder $(basename $p) $(cat $p/comm)" >> $L; done
if [ "$(cat /sys/module/mali_kbase_mt6835/refcnt)" = 0 ]; then
  rmmod mali_kbase_mt6835 >> $L 2>&1; echo "rmmod rc=$?" >> $L
  insmod /data/local/tmp/mali_kbase_mt6835.ko >> $L 2>&1; rc=$?; echo "insmod patched rc=$rc" >> $L
  if [ $rc != 0 ]; then insmod /vendor_dlkm/lib/modules/mali_kbase_mt6835.ko >> $L 2>&1; echo "insmod stock rc=$?" >> $L; fi
  sleep 1; st swapped
else
  echo "refcount not 0, nothing swapped" >> $L
fi
start; sleep 30; st started
dmesg | grep -iE "mali|kbase" | tail -25 > $O/dmesg.txt; chmod -R a+rX $O
