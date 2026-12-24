#!/system/bin/sh
# GMS/Play 下载字体缓存封堵：清空缓存目录后 bind 一个只读空目录。
# 只在用户明确开启 Google 字体兼容时执行；关闭/卸载时解除。
set +e

LIBROOT="${LIBROOT:-${LIB:-/data/adb/custom_font_lib}}"
STATEDIR="$LIBROOT/state"
MODDIR="${MODDIR:-${0%/*}}"
SEAL="$STATEDIR/gms-empty"
STAGE="/data/local/tmp/cfs-gms-empty"
JOURNAL="$STATEDIR/gms_seal.targets"
FLAG="$STATEDIR/gms_seal_on"
LOG="$STATEDIR/gms_seal.log"
MNT=${MNT:-/system/bin/mount}
UMNT=${UMNT:-/system/bin/umount}

mkdir -p "$STATEDIR" 2>/dev/null

blog() {
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" "$*" >> "$LOG" 2>/dev/null
}

targets() {
  printf '%s\n' \
    "/data/data/com.google.android.gms/files/fonts" \
    "/data/data/com.android.vending/files/fonts"
  for u in /data/user/*/com.google.android.gms/files/fonts \
           /data/user/*/com.android.vending/files/fonts \
           /data/user_de/*/com.google.android.gms/files/fonts \
           /data/user_de/*/com.android.vending/files/fonts; do
    [ -d "$u" ] && printf '%s\n' "$u"
  done
}

ns_pids() {
  printf '1 '
  for p in $(pidof zygote64 zygote zygote_secondary zygote64_32 zygote_ocomp \
                 com.google.android.gms com.google.android.gms.persistent \
                 com.android.vending com.android.chrome com.chrome.beta \
                 com.chrome.dev com.chrome.canary 2>/dev/null); do
    printf '%s ' "$p"
  done
}

same_mount() {
  [ "$(stat -c '%d:%i' "$STAGE" 2>/dev/null)" = "$(stat -c '%d:%i' "$1" 2>/dev/null)" ]
}

mount_target() {
  _t="$1"
  [ -d "$_t" ] && [ ! -L "$_t" ] || return 1
  [ -d "$STAGE" ] || return 1
  _ok=0
  for _pid in $(ns_pids); do
    if [ "$_pid" = "1" ]; then
      _pre=""
    else
      _pre="nsenter -t $_pid -m --"
    fi
    $_pre "$MNT" --bind "$STAGE" "$_t" >/dev/null 2>&1 || \
      $_pre "$MNT" -o bind "$STAGE" "$_t" >/dev/null 2>&1 || continue
    $_pre "$MNT" -o remount,bind,ro "$_t" >/dev/null 2>&1 || \
      $_pre "$MNT" -o bind,remount,ro "$_t" >/dev/null 2>&1
    if [ "$_pid" = "1" ]; then
      same_mount "$_t" && _ok=1
    else
      _pre stat -c '%d:%i' "$_t" 2>/dev/null | grep -q "^$(stat -c '%d:%i' "$STAGE" 2>/dev/null)$" && _ok=1
    fi
  done
  [ "$_ok" = 1 ]
}

unmount_target() {
  _t="$1"
  _done=0
  for _pid in $(ns_pids); do
    if [ "$_pid" = "1" ]; then _pre=""; else _pre="nsenter -t $_pid -m --"; fi
    $_pre "$UMNT" -l "$_t" >/dev/null 2>&1 && _done=1
    $_pre "$UMNT" "$_t" >/dev/null 2>&1 && _done=1
  done
  [ "$_done" = 1 ]
}

purge_target() {
  _t="$1"
  [ -d "$_t" ] && [ ! -L "$_t" ] || return 0
  find "$_t" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + 2>/dev/null
}

do_on() {
  mkdir -p "$SEAL" "$STAGE" 2>/dev/null
  chmod 555 "$SEAL" "$STAGE" 2>/dev/null
  find "$SEAL" -mindepth 1 -delete 2>/dev/null
  find "$STAGE" -mindepth 1 -delete 2>/dev/null
  : > "$JOURNAL" 2>/dev/null
  _n=0
  targets | sort -u > "$STATEDIR/gms_seal.list.$$" 2>/dev/null
  while IFS= read -r _t; do
    [ -n "$_t" ] || continue
    # 同一开机内可能重复执行（开启后再被 service 复查）；
    # 已经封堵过的目录不能再清空或重复 bind。
    if same_mount "$_t"; then
      printf '%s\n' "$_t" >> "$JOURNAL" 2>/dev/null
      _n=$((_n + 1))
      continue
    fi
    # 先清空目标，再挂只读空目录；否则解除封堵后旧缓存会重新出现。
    purge_target "$_t"
    if mount_target "$_t"; then
      printf '%s\n' "$_t" >> "$JOURNAL" 2>/dev/null
      _n=$((_n + 1))
    fi
  done < "$STATEDIR/gms_seal.list.$$"
  rm -f "$STATEDIR/gms_seal.list.$$"
  : > "$FLAG"
  if [ "$_n" -gt 0 ]; then
    blog "sealed=$_n"
    printf 'OK：已封堵 %s 个 Google 字体缓存目录\n' "$_n"
    return 0
  fi
  # 当前还没下载过字体也要留下启用标志：后台 guard 会在缓存目录出现后补封。
  blog "armed=0"
  printf 'OK：缓存封堵已待命（当前没有可封堵目录）\n'
  return 0
}

do_off() {
  if [ -f "$JOURNAL" ]; then
    while IFS= read -r _t; do
      [ -n "$_t" ] || continue
      unmount_target "$_t"
    done < "$JOURNAL"
  fi
  rm -f "$JOURNAL" "$FLAG" "$STATEDIR/gms_seal.list."* 2>/dev/null
  rm -rf "$SEAL" "$STAGE" 2>/dev/null
  blog "off"
  printf 'OK：Google 字体缓存已解除封堵\n'
}

do_status() {
  _m=0
  [ -f "$JOURNAL" ] && _m=$(grep -c . "$JOURNAL" 2>/dev/null)
  printf 'flag=%s sealed=%s\n' "$([ -f "$FLAG" ] && echo 1 || echo 0)" "${_m:-0}"
}

case "${1:-status}" in
  on|force) do_on ;;
  off) do_off ;;
  status) do_status ;;
  diag) do_status; [ -f "$LOG" ] && tail -n 5 "$LOG" ;;
  *) echo "用法: sh gms_seal.sh on|off|status|diag"; exit 2 ;;
esac
