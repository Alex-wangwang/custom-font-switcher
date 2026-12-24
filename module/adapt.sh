#!/system/bin/sh
# Third-party font adaptation store and per-app switches.
# Data lives under /data/adb/custom_font_lib/adapt so module updates do not
# overwrite user profiles.
set +e

MODDIR="${MODDIR:-$(cd "$(dirname "$0")" 2>/dev/null && pwd)}"
LIBROOT="${LIBROOT:-/data/adb/custom_font_lib}"
AROOT="$LIBROOT/adapt"
THIRD="$AROOT/thirdparty"
ICONS="$AROOT/icons"
ICON_PNG="$ICONS/png"
ICON_WEB="$MODDIR/webroot/icons"
ICON_VER="$ICONS/version"
GOOGLE="$AROOT/google"
PROFILES="$THIRD/profiles"
LOCAL="$THIRD/local"
SCAN="$THIRD/scan"
CONFIG="$AROOT/config.conf"
ADAPT_SERVER="${ADAPT_SERVER:-https://fontadapt-api.2188366745q.workers.dev}"
ADAPT_MANIFEST="${ADAPT_MANIFEST:-https://fontadapt-prod.oss-cn-hangzhou.aliyuncs.com/fontadapt/manifest.json}"
PM="${PM:-pm}"
AM="${AM:-am}"

CORE_RE='^(android|android\..*|com\.android\.systemui|com\.android\.packageinstaller|com\.google\.android\.packageinstaller|.*\.overlay(\..*)?)$'
GOOGLE_RE='^(com\.google\.android\..*|com\.android\.vending|com\.android\.chrome)$'

mkdir -p "$PROFILES" "$LOCAL" "$SCAN" 2>/dev/null

pkg_ok() {
  case "$1" in ''|*[!a-zA-Z0-9._]*) return 1 ;; esac
  return 0
}

is_core() {
  printf '%s' "$1" | grep -Eq "$CORE_RE"
}

is_google() {
  printf '%s' "$1" | grep -Eq "$GOOGLE_RE"
}

app_label() {
  CLASSPATH="$MODDIR/tools/appquery.dex" app_process /system/bin com.fontswitcher.appquery.Main "$1" 2>/dev/null | cut -f2 | head -n1
}

app_dir() {
  printf '/data/user/0/%s/files' "$1"
}

ensure_app_dir() {
  _d=$(app_dir "$1")
  mkdir -p "$_d" 2>/dev/null || return 1
  _owner=$(stat -c '%u:%g' "$_d" 2>/dev/null)
  [ -n "$_owner" ] && chown "$_owner" "$_d" 2>/dev/null
  return 0
}

write_flag() {
  _pkg="$1"; _name="$2"; _d=$(app_dir "$_pkg")
  ensure_app_dir "$_pkg" || return 1
  : > "$_d/$_name" 2>/dev/null || return 1
  chmod 644 "$_d/$_name" 2>/dev/null
  _owner=$(stat -c '%u:%g' "$_d" 2>/dev/null)
  [ -n "$_owner" ] && chown "$_owner" "$_d/$_name" 2>/dev/null
  return 0
}

profile_for() {
  _pkg="$1"
  if [ -f "$LOCAL/$_pkg.conf" ]; then
    printf '%s\n' "$LOCAL/$_pkg.conf"
  elif [ -f "$PROFILES/$_pkg.conf" ]; then
    printf '%s\n' "$PROFILES/$_pkg.conf"
  fi
}

conf_val() {
  sed -n "s/^$2=//p" "$1" 2>/dev/null | head -n1 | tr -d '\r'
}

status_one() {
  _pkg="$1"
  _f=$(profile_for "$_pkg")
  _allow=0; [ -f "$(app_dir "$_pkg")/fontbridge_allow" ] && _allow=1
  _off=0; [ -f "$(app_dir "$_pkg")/fontbridge_off" ] && _off=1
  _src=""
  if [ -n "$_f" ]; then
    _src=$(conf_val "$_f" source); [ -n "$_src" ] || _src=local
  fi
  printf '{"pkg":"%s","adapted":%s,"source":"%s","allow":%s,"off":%s}\n' \
    "$_pkg" "$([ -n "$_f" ] && echo true || echo false)" "$_src" \
    "$([ "$_allow" = 1 ] && echo true || echo false)" \
    "$([ "$_off" = 1 ] && echo true || echo false)"
}

cmd_status() {
  _pkg="$1"; pkg_ok "$_pkg" || { echo "bad package"; return 1; }
  status_one "$_pkg"
}

cmd_set() {
  _pkg="$1"; _on="$2"; pkg_ok "$_pkg" || return 1
  is_core "$_pkg" && { echo "system core is blocked"; return 1; }
  case "$_on" in
    1|on|true)
      write_flag "$_pkg" fontbridge_allow || return 1
      rm -f "$(app_dir "$_pkg")/fontbridge_off" 2>/dev/null
      ;;
    0|off|false)
      write_flag "$_pkg" fontbridge_off || return 1
      rm -f "$(app_dir "$_pkg")/fontbridge_allow" 2>/dev/null
      ;;
    *) echo "bad state"; return 1 ;;
  esac
  "$AM" force-stop "$_pkg" >/dev/null 2>&1
  status_one "$_pkg"
}

pkg_version() {
  "$PM" list packages --show-versioncode 2>/dev/null | sed -n "s/^package:$1 versionCode:\([0-9][0-9]*\).*/\1/p" | head -n1
}

cmd_save() {
  _pkg="$1"; _fam="$2"; _paths="$3"; _ver="$4"; _src="${5:-local}"
  pkg_ok "$_pkg" || return 1
  case "$_ver" in ''|0|*[!0-9]*) _ver=$(pkg_version "$_pkg"); [ -n "$_ver" ] || _ver=1 ;; esac
  is_core "$_pkg" && return 1
  is_google "$_pkg" && return 1
  [ -n "$_fam$_paths" ] || { echo "empty profile"; return 1; }
  _dir="$LOCAL"; [ "$_src" = remote ] && _dir="$PROFILES"
  mkdir -p "$_dir" 2>/dev/null
  _f="$_dir/$_pkg.conf"
  {
    printf 'pkg=%s\n' "$_pkg"
    printf 'families=%s\n' "$_fam"
    printf 'paths=%s\n' "$_paths"
    printf 'versionCode=%s\n' "$_ver"
    printf 'source=%s\n' "$_src"
  } > "$_f.tmp.$$" 2>/dev/null || return 1
  mv -f "$_f.tmp.$$" "$_f" 2>/dev/null || return 1
  ensure_app_dir "$_pkg" || return 1
  _appconf="$(app_dir "$_pkg")/fontbridge_profile.conf"
  cp -f "$_f" "$_appconf" 2>/dev/null || return 1
  chmod 644 "$_appconf" 2>/dev/null
  _owner=$(stat -c '%u:%g' "$(app_dir "$_pkg")" 2>/dev/null)
  [ -n "$_owner" ] && chown "$_owner" "$_appconf" 2>/dev/null
  rm -f "$(app_dir "$_pkg")/fontbridge_scan" 2>/dev/null
  status_one "$_pkg"
}

cmd_remove() {
  _pkg="$1"; pkg_ok "$_pkg" || return 1
  rm -f "$LOCAL/$_pkg.conf" "$PROFILES/$_pkg.conf" 2>/dev/null
  rm -f "$(app_dir "$_pkg")/fontbridge_profile.conf" 2>/dev/null
  cmd_set "$_pkg" 0 >/dev/null 2>&1
  status_one "$_pkg"
}

cmd_list() {
  _mode="${1:-all}"
  _tmpd="${TMPDIR:-/tmp}/fontadapt-list.$$"
  mkdir -p "$_tmpd" 2>/dev/null || return 1
  trap 'rm -rf "$_tmpd"' EXIT
  "$PM" list packages 2>/dev/null | sed 's/^package://' | sort > "$_tmpd/pkgs" 2>/dev/null
  "$PM" list packages -s 2>/dev/null | sed 's/^package://' | sort > "$_tmpd/sys" 2>/dev/null
  ls -1 "$LOCAL" 2>/dev/null | sed 's/\.conf$//' | sort > "$_tmpd/local" 2>/dev/null
  ls -1 "$PROFILES" 2>/dev/null | sed 's/\.conf$//' | sort > "$_tmpd/remote" 2>/dev/null
  awk -v mode="$_mode" -v sysfile="$_tmpd/sys" -v localfile="$_tmpd/local" \
      -v remotefile="$_tmpd/remote" -v appbase="/data/user/0" '
    BEGIN {
      while ((getline x < sysfile) > 0) sys[x]=1;
      while ((getline x < localfile) > 0) local[x]=1;
      while ((getline x < remotefile) > 0) remote[x]=1;
    }
    {
      pkg=$0;
      if (pkg ~ /^(android|android\..*|com\.android\.systemui|com\.android\.packageinstaller|com\.google\.android\.packageinstaller|.*\.overlay(\..*)?)$/) next;
      if (pkg ~ /^(com\.google\.android\..*|com\.android\.vending|com\.android\.chrome)$/) next;
      ad=(pkg in local); src="";
      if (ad) src="local";
      else if (pkg in remote) { ad=1; src="remote"; }
      if (mode == "adapted" && !ad) next;
      if (mode == "unadapted" && ad) next;
      allow=0; off=0;
      if (ad) {
        allow = (system("test -f " appbase "/" pkg "/files/fontbridge_allow") == 0);
        off = (system("test -f " appbase "/" pkg "/files/fontbridge_off") == 0);
      }
      printf "{\"pkg\":\"%s\",\"adapted\":%s,\"source\":\"%s\",\"allow\":%s,\"off\":%s,\"system\":%s}\n", pkg, (ad?"true":"false"), src, (allow?"true":"false"), (off?"true":"false"), ((pkg in sys)?"true":"false");
    }
  ' "$_tmpd/pkgs"
}

cmd_google() {
  if [ -f "$GOOGLE/google.list" ]; then
    cat "$GOOGLE/google.list"
  elif [ -f "$MODDIR/adapt/google/google.list" ]; then
    cat "$MODDIR/adapt/google/google.list"
  else
    cat <<'EOF'
com.android.vending
com.google.android.gms
com.android.chrome
com.google.android.gms
com.google.android.apps.bard
com.google.android.googlequicksearchbox
com.google.android.gm
com.google.android.youtube
com.google.android.apps.maps
com.google.android.apps.photos
com.google.android.apps.translate
EOF
  fi
}

cmd_scan() {
  sh "$MODDIR/fontbridge.sh" scan "$1" || return 1
  "$AM" start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p "$1" >/dev/null 2>&1 || \
    monkey -p "$1" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  return 0
}

cmd_scan_log() {
  sh "$MODDIR/fontbridge.sh" scan-log "$1"
}

cmd_config() {
  case "$1" in
    set-server)
      [ -n "$2" ] || return 1
      _old=$(cat "$CONFIG" 2>/dev/null | grep -v '^server=')
      { printf '%s\n' "$_old"; printf 'server=%s\n' "$2"; } > "$CONFIG.tmp.$$" 2>/dev/null
      mv -f "$CONFIG.tmp.$$" "$CONFIG" 2>/dev/null; chmod 644 "$CONFIG" 2>/dev/null; echo OK ;;
    set-manifest)
      [ -n "$2" ] || return 1
      _old=$(cat "$CONFIG" 2>/dev/null | grep -v '^manifest=')
      { printf '%s\n' "$_old"; printf 'manifest=%s\n' "$2"; } > "$CONFIG.tmp.$$" 2>/dev/null
      mv -f "$CONFIG.tmp.$$" "$CONFIG" 2>/dev/null; chmod 644 "$CONFIG" 2>/dev/null; echo OK ;;
    set)
      [ -n "$2" ] || return 1
      _old=$(cat "$CONFIG" 2>/dev/null | grep -v '^server=')
      { printf '%s\n' "$_old"; printf 'server=%s\n' "$2"; } > "$CONFIG.tmp.$$" 2>/dev/null
      mv -f "$CONFIG.tmp.$$" "$CONFIG" 2>/dev/null; chmod 644 "$CONFIG" 2>/dev/null; echo OK ;;
    *) cat "$CONFIG" 2>/dev/null ;;
  esac
}

server_url() {
  printf '%s\n' "$ADAPT_SERVER"
}

manifest_url() {
  printf '%s\n' "$ADAPT_MANIFEST"
}

adapt_device() {
  _id=$(sed -n 's/^device=//p' "$CONFIG" 2>/dev/null | head -n1)
  if [ -z "$_id" ]; then
    _id=$(cat /proc/sys/kernel/random/uuid 2>/dev/null | tr -d '-')
    [ -n "$_id" ] || _id="dev$(date +%s)"
    mkdir -p "$AROOT" 2>/dev/null
    { cat "$CONFIG" 2>/dev/null | grep -v '^device='; printf 'device=%s\n' "$_id"; } > "$CONFIG.tmp.$$" 2>/dev/null
    mv -f "$CONFIG.tmp.$$" "$CONFIG" 2>/dev/null
    chmod 600 "$CONFIG" 2>/dev/null
  fi
  printf '%s\n' "$_id"
}

cmd_sync_manifest() {
  _url=$(manifest_url)
  _tmp="$THIRD/manifest.json.tmp.$$"
  curl -fsSL --max-time 30 "$_url" -o "$_tmp" 2>&1 || { rm -f "$_tmp"; echo "同步失败"; return 1; }
  grep -q '"schema"' "$_tmp" 2>/dev/null || { rm -f "$_tmp"; echo "同步失败：清单格式不对"; return 1; }
  mv -f "$_tmp" "$THIRD/manifest.json" 2>/dev/null || return 1
  chmod 644 "$THIRD/manifest.json" 2>/dev/null
  echo "OK：已更新社区清单"
}

cmd_cleanup() {
  # 线上已经不存在（removed / delisted / 已失效）的 profiles 条目，
  # 从 profiles/ 移回 local/；这样删除/下架后不会留下“社区适配”幽灵。
  _m="$THIRD/manifest.json"
  [ -s "$_m" ] || return 0
  _moved=0
  for _f in "$PROFILES"/*.conf; do
    [ -f "$_f" ] || continue
    _pkg=${_f##*/}; _pkg=${_pkg%.conf}
    [ -n "$_pkg" ] || continue
    grep -Fq "\"pkg\":\"$_pkg\"" "$_m" 2>/dev/null && continue
    mkdir -p "$LOCAL" 2>/dev/null
    sed 's/^source=.*/source=local/' "$_f" > "$LOCAL/$_pkg.conf.tmp.$$" 2>/dev/null || continue
    mv -f "$LOCAL/$_pkg.conf.tmp.$$" "$LOCAL/$_pkg.conf" 2>/dev/null || continue
    rm -f "$_f" 2>/dev/null
    _moved=$((_moved + 1))
  done
  echo "OK：已清理 $_moved 个失效社区配置"
}

cmd_reconcile() {
  # 线上已经有这个应用的适配时，把本地 local/<pkg>.conf 迁移到 profiles/。
  # 上传者成功后、或别的用户上传后本机点同步，都走这里。
  _m="$THIRD/manifest.json"
  [ -s "$_m" ] || return 0
  _moved=0
  for _f in "$LOCAL"/*.conf; do
    [ -f "$_f" ] || continue
    _pkg=${_f##*/}; _pkg=${_pkg%.conf}
    [ -n "$_pkg" ] || continue
    grep -Fq "\"pkg\":\"$_pkg\"" "$_m" 2>/dev/null || continue
    mkdir -p "$PROFILES" 2>/dev/null
    sed 's/^source=.*/source=community/' "$_f" > "$PROFILES/$_pkg.conf.tmp.$$" 2>/dev/null || continue
    mv -f "$PROFILES/$_pkg.conf.tmp.$$" "$PROFILES/$_pkg.conf" 2>/dev/null || continue
    rm -f "$_f" 2>/dev/null
    _moved=$((_moved + 1))
  done
  echo "OK：已迁移 $_moved 个本地适配到社区适配"
}

cmd_promote() {
  _pkg="$1"
  pkg_ok "$_pkg" 2>/dev/null || return 1
  _lf="$LOCAL/$_pkg.conf"
  [ -f "$_lf" ] || return 0
  mkdir -p "$PROFILES" 2>/dev/null
  _tmp="$PROFILES/$_pkg.conf.tmp.$$"
  sed 's/^source=.*/source=community/' "$_lf" > "$_tmp" 2>/dev/null || return 1
  mv -f "$_tmp" "$PROFILES/$_pkg.conf" 2>/dev/null || return 1
  rm -f "$LOCAL/$_pkg.conf" 2>/dev/null
  echo "OK：已从本地适配转为社区适配"
}

cmd_upload() {
  _pkg="$1"; pkg_ok "$_pkg" || { echo "bad package"; return 1; }
  _f=$(profile_for "$_pkg")
  [ -n "$_f" ] || { echo "没有本地适配"; return 1; }
  _fam=$(conf_val "$_f" families)
  _paths=$(conf_val "$_f" paths)
  _ver=$(conf_val "$_f" versionCode)
  [ -n "$_ver" ] || _ver=$(pkg_version "$_pkg")
  [ -n "$_ver" ] || _ver=1
  _label=$(app_label "$_pkg")
  [ -n "$_label" ] || _label="$_pkg"
  _label=$(printf '%s' "$_label" | tr '\n\t' '  ' | sed 's/\\/\\\\/g; s/"/\\"/g')
  _fj='[]'
  [ -n "$_fam" ] && _fj="[\"$(printf '%s' "$_fam" | sed 's/,/","/g')\"]"
  _pj='[]'
  [ -n "$_paths" ] && _pj="[\"$(printf '%s' "$_paths" | sed 's/,/","/g')\"]"
  _json=$(printf '{"pkg":"%s","name":"%s","versionCode":%s,"versionName":"","profile":{"families":%s,"paths":%s,"mode":"replace"}}' \
    "$_pkg" "$_label" "$_ver" "$_fj" "$_pj")
  curl -sS --max-time 30 -A "FontAdapt/1.0" -X POST "$ADAPT_SERVER/v1/submit" \
    -H 'Content-Type: application/json' \
    -H "X-Device-Id: $(adapt_device)" \
    --data-binary "$_json" 2>&1
}

cmd_vote() {
  [ -n "$1" ] && [ -n "$2" ] || return 1
  _json=$(printf '{"profileHash":"%s","vote":"%s"}' "$1" "$2")
  curl -sS --max-time 30 -A "FontAdapt/1.0" -X POST "$ADAPT_SERVER/v1/vote" \
    -H 'Content-Type: application/json' \
    -H "X-Device-Id: $(adapt_device)" \
    --data-binary "$_json" 2>&1
}

cmd_export() {
  _pkg="$1"; pkg_ok "$_pkg" || return 1
  _f=$(profile_for "$_pkg")
  [ -n "$_f" ] || return 1
  _fam=$(conf_val "$_f" families)
  _paths=$(conf_val "$_f" paths)
  _ver=$(conf_val "$_f" versionCode)
  [ -n "$_ver" ] || _ver=$(pkg_version "$_pkg")
  [ -n "$_ver" ] || _ver=1
  _label=$(app_label "$_pkg")
  [ -n "$_label" ] || _label="$_pkg"
  _label=$(printf '%s' "$_label" | tr '\n\t' '  ' | sed 's/\\/\\\\/g; s/"/\\"/g')
  _fj='[]'
  [ -n "$_fam" ] && _fj="[\"$(printf '%s' "$_fam" | sed 's/,/","/g')\"]"
  _pj='[]'
  [ -n "$_paths" ] && _pj="[\"$(printf '%s' "$_paths" | sed 's/,/","/g')\"]"
  printf '{"pkg":"%s","name":"%s","versionCode":%s,"versionName":"","profile":{"families":%s,"paths":%s,"mode":"replace"}}\n' \
    "$_pkg" "$_label" "$_ver" "$_fj" "$_pj"
}

cmd_icons_get() {
  [ "$#" -gt 0 ] || return 0
  _cache="$ICONS/icons.tsv"
  [ -s "$_cache" ] || return 0
  _want="$ICONS/.want.$$"
  : > "$_want" 2>/dev/null || return 0
  for _p in "$@"; do printf '%s\n' "$_p" >> "$_want"; done
  awk -F '\t' 'NR==FNR{want[$0]=1;next} want[$1]{print}' "$_want" "$_cache"
  rm -f "$_want"
}

cmd_icons_build_bg() {
  mkdir -p "$ICONS" 2>/dev/null
  [ -e "$ICONS/.building" ] && return 0
  : > "$ICONS/.building" 2>/dev/null
  (
    _tmp="$ICONS/.icons.$$"
    _pkgs=$(pm list packages 2>/dev/null | sed 's/^package://' | tr '\n' ' ')
    if [ -n "$_pkgs" ]; then
      CLASSPATH="$MODDIR/tools/appquery.dex" app_process /system/bin \
        com.fontswitcher.appquery.Main -i $_pkgs > "$_tmp" 2>/dev/null
      if [ -s "$_tmp" ]; then
        mv -f "$_tmp" "$ICONS/icons.tsv"
        chmod 644 "$ICONS/icons.tsv" 2>/dev/null
        mkdir -p "$ICON_PNG" "$ICON_WEB" 2>/dev/null
        rm -f "$ICON_WEB"/*.png 2>/dev/null
        _ok=0
        while IFS="$(printf '\t')" read -r _p _n _b64; do
          case "$_p" in ''|*/*) continue ;; esac
          [ -n "$_b64" ] || continue
          if printf '%s' "$_b64" | base64 -d > "$ICON_PNG/$_p.png" 2>/dev/null; then
            chmod 644 "$ICON_PNG/$_p.png" 2>/dev/null
            cp -f "$ICON_PNG/$_p.png" "$ICON_WEB/$_p.png" 2>/dev/null && _ok=$((_ok+1))
          else
            rm -f "$ICON_PNG/$_p.png" 2>/dev/null
          fi
        done < "$ICONS/icons.tsv"
        date '+%s' > "$ICON_VER" 2>/dev/null
        chmod 644 "$ICON_VER" 2>/dev/null
      fi
      rm -f "$_tmp"
    fi
    rm -f "$ICONS/.building"
  ) >/dev/null 2>&1 &
}

cmd_icons_cache() {
  _mode="${1:-load}"
  mkdir -p "$ICONS" 2>/dev/null
  _cache="$ICONS/icons.tsv"
  if [ "$_mode" = "refresh" ] || [ "$_mode" = "rebuild" ]; then
    # 后台重建，不阻塞 WebUI；旧缓存先继续用。
    rm -f "$ICONS/.building" 2>/dev/null
    cmd_icons_build_bg
    # rebuild 不把 6MB TSV 回传给 WebUI，避免卡顿。
    [ "$_mode" = "refresh" ] && [ -s "$_cache" ] && cat "$_cache"
    return 0
  fi
  if [ -s "$_cache" ]; then
    cat "$_cache"
    return 0
  fi
  # 首次没有缓存：后台生成，本次先返回空，UI 先显示列表。
  cmd_icons_build_bg
  return 0
}


cmd_labels() {
  shift
  _icons=0
  [ "$1" = "--icons" ] && { _icons=1; shift; }
  [ "$#" -gt 0 ] || return 0
  if [ "$_icons" = 1 ]; then set -- -i "$@"; fi
  CLASSPATH="$MODDIR/tools/appquery.dex" app_process /system/bin com.fontswitcher.appquery.Main "$@" 2>/dev/null
}

case "${1:-}" in
  list) cmd_list "${2:-all}" ;;
  status) cmd_status "$2" ;;
  set) cmd_set "$2" "$3" ;;
  save) cmd_save "$2" "$3" "$4" "$5" "${6:-local}" ;;
  remove) cmd_remove "$2" ;;
  google) cmd_google ;;
  scan) cmd_scan "$2" ;;
  labels) cmd_labels "$@" ;;
  icons-load) cmd_icons_cache load ;;
  icons-get) shift; cmd_icons_get "$@" ;;
  icons-refresh) cmd_icons_cache refresh ;;
  icons-rebuild) cmd_icons_cache rebuild ;;
  icons-status) [ -s "$ICON_VER" ] && cat "$ICON_VER" || echo 0 ;;
  export) cmd_export "$2" ;;
  upload) cmd_upload "$2" ;;
  promote) cmd_promote "$2" ;;
  reconcile) cmd_reconcile ;;
  cleanup) cmd_cleanup ;;
  sync) cmd_sync_manifest ;;
  vote) cmd_vote "$2" "$3" ;;
  manifest) [ -f "$THIRD/manifest.json" ] && cat "$THIRD/manifest.json" ;;
  config-get) server_url ;;
  device-get) adapt_device ;;
  manifest-get) manifest_url ;;
  scan-log) cmd_scan_log "$2" ;;
  config) cmd_config "$2" "$3" ;;
  *) echo "usage: adapt.sh list [all|adapted|unadapted] | status <pkg> | set <pkg> on|off | save <pkg> <families> <paths> [version] [source] | remove <pkg> | scan <pkg> | scan-log <pkg> | google | config [set URL]"; exit 2 ;;
esac
