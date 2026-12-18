#!/system/bin/sh
# Plain chroot into the Droidspaces "Debian 13" image, in the host PID namespace, so
# /dev/mali0 can be opened without the kbase PID-namespace fix.
#
#   su -M -c 'sh /data/local/tmp/debian-chroot.sh mount'
#   su -M -c 'sh /data/local/tmp/debian-chroot.sh run glxinfo -B'
#   su -M -c 'sh /data/local/tmp/debian-chroot.sh shell'
#   su -M -c 'sh /data/local/tmp/debian-chroot.sh umount'
#
# Use su -M: every caller must share one mount namespace, because the ext4 image must
# never be mounted twice. For the same reason, do not start this container in Droidspaces
# while it is mounted here.
BB=/data/local/Droidspaces/bin/busybox
IMG=/data/local/Droidspaces/Containers/Debian-13/rootfs.img
R=/data/local/tmp/debian
X11=/data/data/com.termux/files/usr/tmp/.X11-unix
# What libhybris has to see to load the vendor driver.
ANDROID_DIRS="/system /system_ext /product /vendor /odm /apex /linkerconfig"

die() { echo "debian-chroot: $*" >&2; exit 1; }
mounted() { grep -q " $1 " /proc/self/mounts; }

# Recursive bind, then slave: an unmount on our side must never reach the host's copy.
bind() {
  [ -e "$1" ] || return 0
  mounted "$2" && return 0
  mkdir -p "$2"
  $BB mount --rbind "$1" "$2" && $BB mount --make-rslave "$2" || die "bind $1 failed"
}

do_mount() {
  [ "$(id -u)" = 0 ] || die "run as root"
  if ! mounted "$R"; then
    losetup -a 2>/dev/null | grep -q "$IMG" &&
      die "$IMG is already on a loop device (started in Droidspaces, or mounted from another namespace)"
    mkdir -p "$R"
    # The system mount: BusyBox cannot allocate a loop device on Android.
    mount -t ext4 -o loop,rw,noatime "$IMG" "$R" || die "mounting the image failed"
  fi
  mounted "$R/proc" || mount -t proc proc "$R/proc" || die "mounting proc failed"
  bind /sys "$R/sys"
  bind /dev "$R/dev"
  for d in $ANDROID_DIRS; do bind "$d" "$R$d"; done
  bind "$X11" "$R/tmp/.X11-unix"
}

do_umount() {
  for d in /tmp/.X11-unix $ANDROID_DIRS /dev /sys /proc; do
    mounted "$R$d" && $BB umount -l "$R$d"
  done
  # Not lazy: if something still runs in the chroot this fails loudly and the image stays mounted.
  mounted "$R" && { umount "$R" || die "$R is busy, something is still running in the chroot"; }
  # mount -o loop sets no autoclear here, so free the loop device ourselves or it stays attached.
  for l in $(losetup -a 2>/dev/null | grep "$IMG" | cut -d: -f1); do losetup -d "$l"; done
  echo "unmounted"
}

do_run() {
  do_mount
  if [ $# -eq 0 ]; then set -- /bin/bash -l; else set -- /bin/bash -lc "$*"; fi
  exec chroot "$R" /usr/bin/env -i HOME=/root USER=root TERM="${TERM:-xterm}" LANG=C.UTF-8 \
    TMPDIR=/tmp PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin "$@"
}

case "$1" in
  mount)  do_mount; echo "mounted at $R" ;;
  umount) do_umount ;;
  run)    shift; do_run "$@" ;;
  shell)  do_run ;;
  *)      die "usage: $0 mount | umount | shell | run CMD..." ;;
esac
