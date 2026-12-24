#!/system/bin/sh
# 后台轻量守卫：Google 后续重新创建字体缓存时补一次只读封堵。
# 不轮询 dumpsys，只检查缓存目录；每 20 秒一次，退出条件由 gms_seal_on 控制。
set +e

LIBROOT="${LIBROOT:-${LIB:-/data/adb/custom_font_lib}}"
STATEDIR="$LIBROOT/state"
MODDIR="${MODDIR:-${0%/*}}"
FLAG="$STATEDIR/gms_seal_on"
PIDFILE="$STATEDIR/gms_guard.pid"
LOG="$STATEDIR/gms_guard.log"

if [ ! -f "$FLAG" ]; then exit 0; fi
if [ -f "$PIDFILE" ]; then
  _old=$(cat "$PIDFILE" 2>/dev/null)
  case "$_old" in ''|*[!0-9]*) ;; *) kill -0 "$_old" 2>/dev/null && exit 0 ;; esac
fi
echo $$ > "$PIDFILE" 2>/dev/null

have_files() {
  for _d in /data/data/com.google.android.gms/files/fonts \
            /data/data/com.android.vending/files/fonts \
            /data/user/*/com.google.android.gms/files/fonts \
            /data/user/*/com.android.vending/files/fonts \
            /data/user_de/*/com.google.android.gms/files/fonts \
            /data/user_de/*/com.android.vending/files/fonts; do
    [ -d "$_d" ] && [ ! -L "$_d" ] || continue
    if find "$_d" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null | grep -q .; then
      return 0
    fi
  done
  return 1
}

pkg_stamp() {
  for _f in /data/system/users/0/package-restrictions.xml \
            /data/system/packages.xml; do
    stat -c %Y "$_f" 2>/dev/null || printf '0'
    printf ':'
  done
}

_last_stamp=$(pkg_stamp)
_tick=0
# 5 分钟检查一次包状态；每次只 stat 两个文件。缓存仍然 20 秒检查。
PKG_CHECK_TICKS=${PKG_CHECK_TICKS:-15}
while [ -f "$FLAG" ]; do
  if have_files; then
    _out=$(sh "$MODDIR/gms_seal.sh" on force 2>&1)
    printf '%s guard: %s\n' "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" \
      "$(printf '%s' "$_out" | tr '\n' ' ' | cut -c1-180)" >> "$LOG" 2>/dev/null
  fi
  _tick=$((_tick + 1))
  # 每 60 秒只 stat 两个 PackageManager 数据库；只有 GMS 更新/组件状态
  # 真正变化时才跑一次较慢的 reconcile。平时开销只有两次 stat。
  if [ $((_tick % PKG_CHECK_TICKS)) -eq 0 ]; then
    _now=$(pkg_stamp)
    if [ "$_now" != "$_last_stamp" ]; then
      _last_stamp="$_now"
      sleep 3
      if command -v timeout >/dev/null 2>&1; then
        timeout 120 sh "$MODDIR/google_font.sh" reconcile >/dev/null 2>&1
      else
        sh "$MODDIR/google_font.sh" reconcile >/dev/null 2>&1
      fi
      printf '%s guard: package db changed, reconcile done\n' \
        "$(date '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" >> "$LOG" 2>/dev/null
    fi
  fi
  sleep 20
done
rm -f "$PIDFILE" 2>/dev/null
