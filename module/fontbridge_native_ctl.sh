#!/system/bin/sh
# FontBridge Native WebView controller. Runs from the main module via ksuExec,
# without nested su. It writes the runtime config and restarts the CDP daemon
# from /data/local/tmp so the toggle takes effect immediately.
CONF=/data/local/tmp/fontbridge_native.conf
DEX=/data/local/tmp/cdpd.dex
LOG=/data/local/tmp/cdp.log
[ -f "$CONF" ] || {
  printf '%s\n' 'enabled=1' 'all=1' 'webview_debug=1' 'webview=1' 'exclude=' > "$CONF"
}
case "${1:-restart}" in
  on)  WEB=1 ;;
  off) WEB=0 ;;
  restart) WEB=$(sed -n 's/^webview=//p' "$CONF" | head -n1); WEB=${WEB:-1} ;;
  *) echo "usage: $0 on|off|restart"; exit 2 ;;
esac
sed -i "s/^webview=.*/webview=$WEB/" "$CONF" 2>/dev/null
if grep -q '^webview=' "$CONF" 2>/dev/null; then :; else echo "webview=$WEB" >> "$CONF"; fi
sed -i "s/^webview_debug=.*/webview_debug=$WEB/" "$CONF" 2>/dev/null
if [ "$WEB" = "0" ]; then
  # Keep the daemon alive so it can remove the injected stylesheet from
  # already-open pages, then stop attaching.
  echo "OK:webview=0"
  exit 0
fi
pkill -f com.fontswitcher.cdpd.CdpDaemon 2>/dev/null
sleep 1
if [ "$WEB" = "1" ] && [ -f "$DEX" ]; then
  CLASSPATH="$DEX" /system/bin/app_process /system/bin com.fontswitcher.cdpd.CdpDaemon >> "$LOG" 2>&1 &
  echo $! > /data/local/tmp/cdp.pid
fi
echo "OK:webview=$WEB"
