# Galaxy A16 as root, detached: watch Plasma Mobile on Zink/PanVK through Zygone for $1 seconds while someone uses
# it. Frame timing of Zygone's picture layer, CPU, errors from Mesa, kbase and Zygone, health of Android.
T=${1:-240}; O=/data/local/tmp/mon; rm -rf $O; mkdir -p $O; DS=/data/local/Droidspaces/bin/droidspaces
L=$(dumpsys SurfaceFlinger --list | grep -m1 -oE "zygone picture#[0-9]+")
echo "layer=$L start=$(date +%s) sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)' mitigation=$(getprop crashrecovery.boot_mitigation_count)" > $O/info.txt
dmesg -c > /dev/null 2>&1; logcat -c
end=$(( $(date +%s) + T )); i=0
while [ $(date +%s) -lt $end ]; do
  echo "== $(date +%s%3N)" >> $O/latency.txt; dumpsys SurfaceFlinger --latency "$L" >> $O/latency.txt
  i=$((i+1)); [ $((i % 4)) = 0 ] && { echo "== $(date +%s)" >> $O/cpu.txt; top -b -n 1 -d 1 -o PID,%CPU,NAME -s 2 | grep -E "kwin|plasmashell|surfaceflinger|composer|firefox|Web Content|zygone" >> $O/cpu.txt; }
  sleep 1
done
echo "end=$(date +%s) sf=$(pidof surfaceflinger) crashing='$(getprop sys.init.updatable_crashing)' mitigation=$(getprop crashrecovery.boot_mitigation_count)" >> $O/info.txt
dmesg > $O/dmesg.txt 2>&1; logcat -d -s zygone:* > $O/zygone.txt
$DS -n 'Debian 13' run "journalctl --since '-$((T+30))s' --no-pager | grep -iE 'kbase|panvk|zink|MESA|kwin_core|segfault|core dump' | grep -viE 'MESA: info|not a conformant' | tail -200" > $O/journal.txt 2>&1
chmod -R a+rX $O
