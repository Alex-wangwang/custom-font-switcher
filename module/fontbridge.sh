#!/system/bin/sh
# FontBridge companion controller. No UI; the module WebUI calls this.
set +e

MODDIR="${MODDIR:-$(cd "$(dirname "$0")" 2>/dev/null && pwd)}"
LIBROOT="${LIBROOT:-/data/adb/custom_font_lib}"
PKG="com.fontswitcher.fontbridge"
LSP_PKG="org.lsposed.manager"
APK="$MODDIR/fontbridge/fontbridge-v1.0.apk"

# LSPosed 的 manager 包名在不同分支/地区版本可能不同。
# 旧逻辑只看 org.lsposed.manager，会把已装 LSPosed 的机器误判成未安装。
lsp_installed() {
  [ -n "$(pm path --user 0 org.lsposed.manager 2>/dev/null)" ] && return 0
  [ -n "$(pm path --user 0 com.android.lsposed.manager 2>/dev/null)" ] && return 0
  ls -d /data/adb/lspd >/dev/null 2>&1 && return 0
  ls /data/adb/lspd/config/modules_config.db >/dev/null 2>&1 && return 0
  pm list packages 2>/dev/null | grep -qiE 'lsposed|lspd' && return 0
  ls /data/adb/modules 2>/dev/null | grep -qiE 'lsposed|lspd' && return 0
  return 1
}

apk_version() {
  dumpsys package "$PKG" 2>/dev/null | sed -n 's/.*versionName=\([^ ]*\).*/\1/p' | head -n1
}

is_installed() {
  [ -n "$(pm path "$PKG" 2>/dev/null)" ]
}

do_status() {
  _inst=0; is_installed && _inst=1
  _lsp=0; lsp_installed && _lsp=1
  _apk=0; [ -f "$APK" ] && _apk=1
  _ver=""
  [ "$_inst" = 1 ] && _ver="$(apk_version)"
  _latest=""
  if [ -f "$MODDIR/fontbridge/HOOK-META.json" ]; then
    _latest=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$MODDIR/fontbridge/HOOK-META.json" | head -n1)
  elif [ "$_apk" = 1 ]; then
    _latest=$(unzip -p "$APK" META-INF/xposed/module.prop 2>/dev/null | sed -n 's/^version=//p' | head -n1)
  fi
  printf 'installed=%s\nversion=%s\nlatest=%s\nlsposed=%s\napk=%s\n' \
    "$_inst" "$_ver" "$_latest" "$_lsp" "$_apk"
}

do_install() {
  if [ ! -f "$APK" ]; then
    echo "ERROR：模块里没有 FontBridge APK"
    return 1
  fi
  if [ -n "$(pm path "$PKG" 2>/dev/null)" ]; then
    echo "正在更新 FontBridge..."
  else
    echo "正在安装 FontBridge..."
  fi
  _out=$(pm install -r "$APK" 2>&1)
  _rc=$?
  printf '%s\n' "$_out"
  if [ "$_rc" != 0 ]; then
    case "$_out" in
      *INSTALL_FAILED_UPDATE_INCOMPATIBLE*|*signatures*)
        echo "提示：旧版签名不一致。先在设置里卸载旧 FontBridge，再点安装。" ;;
      *INSTALL_FAILED_VERSION_DOWNGRADE*)
        echo "提示：已安装版本更高，跳过降级。" ;;
    esac
    return "$_rc"
  fi
  echo "OK：FontBridge 已安装/更新"
  return 0
}

do_install_zip() {
  _zip="$1"
  case "$_zip" in *.zip|*.ZIP) ;; *) echo "ERROR：请选择 FontBridge 安装包 zip"; return 1 ;; esac
  [ -f "$_zip" ] || { echo "ERROR：找不到安装包"; return 1; }
  _tmp="/data/local/tmp/fontbridge-unzip.$$"
  rm -rf "$_tmp"; mkdir -p "$_tmp"
  unzip -oq "$_zip" -d "$_tmp" 2>/dev/null || { rm -rf "$_tmp"; echo "ERROR：解压失败"; return 1; }
  _apk=$(find "$_tmp" -type f -iname '*.apk' | head -n1)
  if [ -z "$_apk" ]; then rm -rf "$_tmp"; echo "ERROR：安装包里没有 APK"; return 1; fi
  _out=$(pm install -r "$_apk" 2>&1)
  _rc=$?
  printf '%s\n' "$_out"
  rm -rf "$_tmp"
  [ "$_rc" = 0 ] && echo "OK：FontBridge 已安装/更新"
  return "$_rc"
}

do_install_url() {
  _url="$1"
  case "$_url" in https://*) ;; *) echo "ERROR：下载地址无效"; return 1 ;; esac
  _tmp="/data/local/tmp/fontbridge-dl.zip"
  rm -f "$_tmp"
  echo "正在下载 FontBridge..."
  curl -fL --max-time 180 -A "FontAdapt/1.0" "$_url" -o "$_tmp" 2>&1 || {
    rm -f "$_tmp"; echo "ERROR：下载失败"; return 1;
  }
  do_install_zip "$_tmp"
  _rc=$?
  rm -f "$_tmp"
  return "$_rc"
}

do_changelog() {
  _f="$MODDIR/fontbridge/HOOK-CHANGELOG.md"
  if [ -f "$_f" ]; then cat "$_f"; else echo "暂无本地更新日志"; fi
}

do_install_file() {
  _f="$1"
  case "$_f" in *.apk|*.APK) ;; *) echo "ERROR：请选择 APK 文件"; return 1 ;; esac
  [ -f "$_f" ] || { echo "ERROR：找不到文件"; return 1; }
  _out=$(pm install -r "$_f" 2>&1)
  _rc=$?
  printf '%s\n' "$_out"
  [ "$_rc" = 0 ] && echo "OK：FontBridge 已安装/更新"
  return "$_rc"
}

do_uninstall() {
  if [ -z "$(pm path "$PKG" 2>/dev/null)" ]; then
    echo "OK：FontBridge 未安装"
    return 0
  fi
  _out=$(pm uninstall "$PKG" 2>&1)
  printf '%s\n' "$_out"
  case "$_out" in *Success*) echo "OK：FontBridge 已卸载" ; return 0 ;; esac
  return 1
}

do_check() {
  _inst=0; is_installed && _inst=1
  _bundled=""
  if [ -f "$MODDIR/fontbridge/HOOK-META.json" ]; then
    _bundled=$(sed -n 's/.*"version":"\([^"]*\)".*/\1/p' "$MODDIR/fontbridge/HOOK-META.json" | head -n1)
  elif [ -f "$APK" ]; then
    _bundled=$(unzip -p "$APK" META-INF/xposed/module.prop 2>/dev/null | sed -n 's/^version=//p' | head -n1)
  fi
  _cur=""; [ "$_inst" = 1 ] && _cur=$(apk_version)
  printf 'installed=%s\ncurrent=%s\nbundled=%s\n' "$_inst" "$_cur" "$_bundled"
  if [ "$_inst" = 1 ] && [ -n "$_bundled" ] && [ "$_cur" = "$_bundled" ]; then
    echo "OK：已是模块内置版本 v$_cur"
  elif [ -n "$_bundled" ]; then
    echo "提示：模块内置 v$_bundled，可点安装 / 更新"
  else
    echo "模块内没有安装包"
  fi
}

lsp_manager_pkg() {
  for _p in org.lsposed.manager com.android.lsposed.manager \
            org.lsposed.lspd com.android.lsposed io.github.lsposed.manager; do
    [ -n "$(pm path --user 0 "$_p" 2>/dev/null)" ] && { printf '%s' "$_p"; return 0; }
  done
  _p=$(pm list packages 2>/dev/null | sed 's/^package://' | \
       grep -Ei 'lsposed.*manager|manager.*lsposed|^org\.lsposed\.' | head -n1)
  [ -n "$_p" ] && { printf '%s' "$_p"; return 0; }
  return 1
}

lsp_manager_apk() {
  for _f in /data/adb/modules/zygisk_lsposed/manager.apk \
            /data/adb/modules/lsposed/manager.apk \
            /data/adb/lspd/manager.apk; do
    ls "$_f" >/dev/null 2>&1 && { printf '%s' "$_f"; return 0; }
  done
  _f=$(find /data/adb/modules -maxdepth 4 -type f -iname 'manager.apk' 2>/dev/null | head -n1)
  [ -n "$_f" ] && { printf '%s' "$_f"; return 0; }
  return 1
}

lsp_open_secret() {
  # LSPosed 官方 action.sh 的打开方式：通过 secret code 广播拉起管理器。
  # 某些 ROM/分身环境下直接 am start 会被 ActivityManager 判为不存在，
  # 但 LSPosed 自己注册的广播入口仍可用。
  _sdk=$(getprop ro.build.version.sdk 2>/dev/null)
  case "$_sdk" in ''|*[!0-9]*) _sdk=29 ;; esac
  if [ "$_sdk" -ge 29 ]; then
    am broadcast --user 0 -a android.telephony.action.SECRET_CODE \
      -d android_secret_code://5776733 android >/dev/null 2>&1
  else
    am broadcast --user 0 -a android.provider.Telephony.SECRET_CODE \
      -d android_secret_code://5776733 android >/dev/null 2>&1
  fi
}

do_open() {
  _mgr=$(lsp_manager_pkg)
  # 管理器已安装：先直接启动，速度快；失败再走 LSPosed 官方 secret code。
  if [ -n "$_mgr" ]; then
    if am start --user 0 -n "$_mgr/.ui.activity.MainActivity" >/dev/null 2>&1; then
      echo "OK：已打开 LSPosed（$_mgr）"
      return 0
    fi
    if am start --user 0 -a android.intent.action.MAIN \
         -c android.intent.category.LAUNCHER -p "$_mgr" >/dev/null 2>&1; then
      echo "OK：已打开 LSPosed（$_mgr）"
      return 0
    fi
    if lsp_open_secret; then
      echo "OK：已通过 LSPosed 快捷入口打开"
      return 0
    fi
  fi

  # 没有管理器才安装；已经安装过时绝不重复 pm install（之前就是这里慢）。
  _apk=$(lsp_manager_apk)
  if [ -n "$_apk" ]; then
    pm install -r --user 0 "$_apk" >/dev/null 2>&1
    sleep 1
    _mgr=$(lsp_manager_pkg)
    if [ -n "$_mgr" ]; then
      if am start --user 0 -n "$_mgr/.ui.activity.MainActivity" >/dev/null 2>&1; then
        echo "OK：已安装并打开 LSPosed（$_mgr）"
        return 0
      fi
      if lsp_open_secret; then
        echo "OK：已安装 LSPosed，已通过快捷入口打开"
        return 0
      fi
    fi
  fi

  # 最后兜底：逐个尝试常见包名，再试 secret code。
  for _p in org.lsposed.manager com.android.lsposed.manager \
            org.lsposed.lspd com.android.lsposed io.github.lsposed.manager; do
    pm enable --user 0 "$_p" >/dev/null 2>&1
    if am start --user 0 -n "$_p/.ui.activity.MainActivity" >/dev/null 2>&1; then
      echo "OK：已打开 LSPosed（$_p）"
      return 0
    fi
  done
  if lsp_open_secret; then
    echo "OK：已通过 LSPosed 快捷入口打开"
    return 0
  fi
  if [ -n "$_apk" ]; then
    echo "ERROR：已尝试安装 LSPosed 管理器，但启动失败。请从桌面打开 LSPosed"
  elif lsp_installed; then
    echo "ERROR：检测到 LSPosed，但没有找到可打开的管理器。请在系统里重新安装/启用 LSPosed 管理器"
  else
    echo "ERROR：没有找到 LSPosed 管理器"
  fi
  return 1
}

lsp_status() {
  # 诊断日志：WebUI 与 ADB 的 SELinux/mount 环境可能不同，保留最后一次真实输出。
  _out=$(CLASSPATH="$MODDIR/tools/appquery.dex" app_process /system/bin com.fontswitcher.appquery.Main --lsp 2>&1)
  _rc=$?
  {
    date '+%F %T' 2>/dev/null
    id 2>/dev/null
    id -Z 2>/dev/null
    echo "rc=$_rc"
    echo "out=$_out"
  } > "$LIBROOT/state/lsp-debug.log" 2>/dev/null
  chmod 644 "$LIBROOT/state/lsp-debug.log" 2>/dev/null
  printf '%s\n' "$_out"
}

restart_hook_apps() {
  # 字体切换后，已经开启适配的应用必须重启进程才会重新读 fontbridge.ttf。
  AM=${AM:-/system/bin/am}
  for _d in /data/user/*/*/files; do
    [ -d "$_d" ] || continue
    [ -f "$_d/fontbridge_allow" ] || [ -f "$_d/fontbridge_profile.conf" ] || continue
    _rest=${_d#/data/user/}
    _u=${_rest%%/*}
    _pkg=${_rest#*/}; _pkg=${_pkg%/files}
    case "$_pkg" in ''|*/*) continue ;; esac
    "$AM" force-stop --user "$_u" "$_pkg" >/dev/null 2>&1 || true
  done
  return 0
}

do_sync_font() {
  # ★ 启动早期 service.sh 可能还没把 pending_font 确认为 active_font；
  #   先读 pending，避免 Hook 永远同步到上一次字体。
  _id=""
  for _f in "$MODDIR/pending_font" "$MODDIR/active_font" "$LIBROOT/state/active_font"; do
    [ -f "$_f" ] || continue
    _v=$(cat "$_f" 2>/dev/null | tr -d '\r\n')
    case "$_v" in ''|none|*[!0-9a-zA-Z_]*) continue ;; esac
    _id="$_v"; break
  done
  case "$_id" in ''|*[!0-9a-zA-Z_]*)
    _id=$(sh "$MODDIR/fontctl.sh" status 2>/dev/null | sed -n 's/^A=//p' | head -n1 | tr -d '\r\n')
    ;;
  esac
  case "$_id" in ''|none|*[!0-9a-zA-Z_]*) echo "ERROR：读不到当前字体"; return 1 ;; esac
  _src="$LIBROOT/fonts/$_id.ttf"
  [ -f "$_src" ] || { echo "ERROR：字体文件不存在：$_src"; return 1; }
  _n=0
  for _pkg in com.android.vending com.google.android.gms com.android.chrome \
              com.google.android.gm com.google.android.apps.maps \
              com.google.android.apps.bard com.google.android.googlequicksearchbox \
              com.xingin.xhs com.tencent.mm; do
    _dir="/data/user/0/$_pkg/files"
    [ -d "$_dir" ] || continue
    _dst="$_dir/fontbridge.ttf"
    cp -f "$_src" "$_dst" 2>/dev/null || continue
    _owner=$(stat -c '%u:%g' "$_dir" 2>/dev/null)
    [ -n "$_owner" ] && chown "$_owner" "$_dst" 2>/dev/null
    chmod 644 "$_dst" 2>/dev/null
    _n=$((_n + 1))
  done
  # 适配页写入的 fontbridge_allow / profile 不在硬编码列表里时也要同步字体。
  for _dir in /data/user/*/*/files; do
    [ -d "$_dir" ] || continue
    [ -f "$_dir/fontbridge_allow" ] || [ -f "$_dir/fontbridge_profile.conf" ] || continue
    _dst="$_dir/fontbridge.ttf"
    cp -f "$_src" "$_dst" 2>/dev/null || continue
    _owner=$(stat -c '%u:%g' "$_dir" 2>/dev/null)
    [ -n "$_owner" ] && chown "$_owner" "$_dst" 2>/dev/null
    chmod 644 "$_dst" 2>/dev/null
    _n=$((_n + 1))
  done
  # Known third-party adaptations use explicit allow flags so LSPosed scope
  # alone cannot activate the hook.
  for _pkg in com.xingin.xhs com.tencent.mm; do
    _dir="/data/user/0/$_pkg/files"
    [ -d "$_dir" ] || continue
    : > "$_dir/fontbridge_allow" 2>/dev/null
    chmod 644 "$_dir/fontbridge_allow" 2>/dev/null
    _owner=$(stat -c '%u:%g' "$_dir" 2>/dev/null)
    [ -n "$_owner" ] && chown "$_owner" "$_dir/fontbridge_allow" 2>/dev/null
  done
  printf 'OK：已同步字体到 %s 个应用\n' "$_n"
  [ "${1:-0}" = "kill" ] && restart_hook_apps
  return 0
}

scan_app() {
  _pkg="$1"
  case "$_pkg" in ''|*[!a-zA-Z0-9._]*) echo "ERROR：包名不合法"; return 1 ;; esac
  _dir="/data/user/0/$_pkg/files"
  [ -d "$_dir" ] || { echo "ERROR：应用数据目录不存在：$_dir"; return 1; }
  : > "$_dir/fontbridge_scan" 2>/dev/null || { echo "ERROR：写扫描标记失败"; return 1; }
  rm -f "$_dir/fontbridge_scan.log" 2>/dev/null
  _owner=$(stat -c '%u:%g' "$_dir" 2>/dev/null)
  [ -n "$_owner" ] && chown "$_owner" "$_dir/fontbridge_scan" 2>/dev/null
  chmod 644 "$_dir/fontbridge_scan" 2>/dev/null
  am force-stop "$_pkg" >/dev/null 2>&1
  echo "OK：已开启 $_pkg 字体扫描。请打开该应用操作几秒，然后执行："
  echo "    sh $0 scan-log $_pkg"
}

scan_log() {
  _pkg="$1"
  case "$_pkg" in ''|*[!a-zA-Z0-9._]*) echo "ERROR：包名不合法"; return 1 ;; esac
  _f="/data/user/0/$_pkg/files/fontbridge_scan.log"
  [ -f "$_f" ] || { echo "没有扫描结果：$_f"; return 1; }
  cat "$_f"
}

scan_clear() {
  _pkg="$1"
  case "$_pkg" in ''|*[!a-zA-Z0-9._]*) echo "ERROR：包名不合法"; return 1 ;; esac
  rm -f "/data/user/0/$_pkg/files/fontbridge_scan" \
        "/data/user/0/$_pkg/files/fontbridge_scan.log" 2>/dev/null
  am force-stop "$_pkg" >/dev/null 2>&1
  echo "OK：已关闭 $_pkg 扫描"
}

do_info() {
  do_status
  echo "__LSP__"
  lsp_status
  echo "__REQ__"
  for _p in com.android.vending com.google.android.gms; do
    if [ -n "$(pm path "$_p" 2>/dev/null)" ]; then
      echo "$_p=1"
    else
      echo "$_p=0"
    fi
  done
}

case "${1:-status}" in
  sync-font) do_sync_font "${2:-0}" ;;
  scan) scan_app "$2" ;;
  scan-log) scan_log "$2" ;;
  scan-clear) scan_clear "$2" ;;
  status) do_status ;;
  info) do_info ;;
  install) do_install ;;
  uninstall) do_uninstall ;;
  install-url) do_install_url "$2" ;;
  install-file) do_install_file "$2" ;;
  install-zip) do_install_zip "$2" ;;
  changelog) do_changelog ;;
  check) do_check ;;
  lsp-status) lsp_status ;;
  open) do_open ;;
  apk-version)
    [ -f "$APK" ] && (unzip -p "$APK" META-INF/xposed/module.prop 2>/dev/null | sed -n 's/^version=//p' | head -n1)
    ;;
  *) echo "用法: sh fontbridge.sh status|install|open|apk-version"; exit 2 ;;
esac
