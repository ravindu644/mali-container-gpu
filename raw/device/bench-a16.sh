# Galaxy A16 as root, detached, Zygone already running: Plasma 6.3.6 desktop on Zink/PanVK (Mesa fork in
# /opt/mali-mesa, PANVK_KBASE_EXTRES=1), Dolphin dragged in a circle by a fake finger, as 60hz/bench.sh on the M14.
# Usage: bench-a16.sh find   (start Plasma and Dolphin, screenshot to place the drag)
#        bench-a16.sh run X Y R   (drag a circle of radius R around X,Y twice for 6 s, then restore Plasma Mobile)
cd /data/local/tmp; DS=/data/local/Droidspaces/bin/droidspaces; O=/data/local/tmp/b16; mkdir -p $O; TOUCH=/dev/input/event9
if [ "$1" = find ]; then
  rm -rf $O; mkdir -p $O
  echo "before: crashing='$(getprop sys.init.updatable_crashing)' mitigation=$(getprop crashrecovery.boot_mitigation_count) sf=$(pidof surfaceflinger)" > $O/README.txt
  $DS -n "Debian 13" --stdin run sh -s <<'G' >> $O/README.txt 2>&1
mkdir -p /etc/systemd/system/zygone-plasma.service.d
cp /etc/systemd/system/zygone-plasma-mobile.service.d/mali.conf /etc/systemd/system/zygone-plasma.service.d/mali.conf
systemctl daemon-reload
for k in BorderSnapZone WindowSnapZone CenterSnapZone; do HOME=/root kwriteconfig6 --file kwinrc --group Windows --key $k 0; done
systemctl stop zygone-plasma-mobile zygone-xfce zygone-x 2>/dev/null; systemctl start --no-block zygone-plasma
for i in $(seq 30); do sleep 2; pgrep -x plasmashell >/dev/null && break; done; sleep 14
cat > /tmp/in-session <<'P'
#!/usr/bin/python3
import os, sys, subprocess
pid = subprocess.run(['pgrep', '-x', 'plasmashell'], capture_output=True, text=True).stdout.split()[0]
env = dict(x.split('=', 1) for x in open(f'/proc/{pid}/environ').read().split('\0') if '=' in x)
os.execvpe(sys.argv[1], sys.argv[1:], env)
P
chmod 755 /tmp/in-session; pkill -x dolphin; sleep 1; (setsid /tmp/in-session dolphin --new-window /root >/dev/null 2>&1 &); sleep 10
K=$(pgrep -x kwin_wayland); tr '\0' '\n' < /proc/$K/environ | grep -E "PANVK_KBASE_EXTRES|GALLIUM_DRIVER"
G
  screencap -p $O/find.png; chmod -R a+rX $O; exit 0
fi
X=$2; Y=$3; R=$4; N=$(dumpsys SurfaceFlinger --list | grep -m1 -oE "zygone picture#[0-9]+")
echo "layer $N circle $X,$Y r$R" >> $O/README.txt
# One drag of 13 s, finger down the whole time, measured as two halves of 6 s. PIN (env) fixes the GPU's OPP
# index for the run (0 = 1072 MHz), and -1 hands it back to MediaTek's governor after.
[ -n "$PIN" ] && echo $PIN > /proc/gpufreqv2/fix_target_opp_index
echo "pin '${PIN:-none}': $(head -1 /proc/gpufreqv2/fix_target_opp_index)" >> $O/README.txt
./drag $TOUCH $X $((Y-R)) $X $((Y+R)) 13 circle & D=$!
sleep 0.5
for r in 1 2; do
  dumpsys SurfaceFlinger --latency-clear "$N"
  for i in 1 2 3 4 5 6; do sleep 0.9; dumpsys SurfaceFlinger --latency "$N" > $O/lat-$r-$i.txt; echo "gpu $(cat /sys/kernel/ged/hal/current_freqency) util $(cat /sys/kernel/ged/hal/gpu_utilization)" >> $O/gpu-$r.txt; done
  [ $r = 1 ] && { screencap -p $O/proof.png; top -b -n 1 -d 1 -o PID,%CPU,NAME -s 2 | grep -E "kwin|dolphin|plasmashell|surfaceflinger|composer" > $O/cpu-$r.txt; }
done
wait $D
[ -n "$PIN" ] && echo -1 > /proc/gpufreqv2/fix_target_opp_index
echo "after pin: $(head -1 /proc/gpufreqv2/fix_target_opp_index)" >> $O/README.txt
$DS -n "Debian 13" run 'pkill -x dolphin; systemctl stop zygone-plasma; for k in BorderSnapZone WindowSnapZone CenterSnapZone; do HOME=/root kwriteconfig6 --file kwinrc --group Windows --key $k --delete; done; systemctl start zygone-plasma-mobile'
echo "after: crashing='$(getprop sys.init.updatable_crashing)' mitigation=$(getprop crashrecovery.boot_mitigation_count) sf=$(pidof surfaceflinger)" >> $O/README.txt
dmesg | grep -iE "kbase|mali" | grep -iE "error|fail|fault" | tail -5 >> $O/README.txt; chmod -R a+rX $O
