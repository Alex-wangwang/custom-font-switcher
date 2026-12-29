#!/system/bin/sh
# Optional FontBridge Native add-on.
# Stage a signed Native ZIP into /data/local/tmp; post-fs-data copies it into
# the main module before Zygisk Next starts, so KSU still shows only one module.
set -u

MODDIR="${0%/*}"
IN="${1:-}"
STAGE="/data/local/tmp/fontbridge-native-stage"
STATE="/data/local/tmp/fontbridge-native-state.txt"
REMOVE="/data/local/tmp/fontbridge-native-remove"
CLEAN="/data/local/tmp/.fb-native-clean.$$.zip"
PROP="/data/local/tmp/.fb-native-prop.$$"
MPROP="/data/local/tmp/.fb-native-mprop.$$"
trap 'rm -f "$CLEAN" "$PROP" "$MPROP"' EXIT

if [ "$1" = "boot" ]; then
  if [ -f "$REMOVE" ]; then
    rm -rf "$MODDIR/zygisk" "$MODDIR/native-service.sh" "$MODDIR/native.prop" \
           "$MODDIR/bin/cdpd.dex" "$MODDIR/system/etc/fontbridge_native.conf" \
           "$MODDIR/system/etc/fontbridge_native.version" 2>/dev/null
    rm -f "$REMOVE" "$STAGE/ready" 2>/dev/null
    rm -rf "$STAGE" 2>/dev/null
    printf 'installed=0\n' > "$STATE" 2>/dev/null
    chmod 644 "$STATE" 2>/dev/null
    exit 0
  fi
  if [ -d "$STAGE" ] && [ -f "$STAGE/ready" ]; then
    mkdir -p "$MODDIR/zygisk" "$MODDIR/bin" "$MODDIR/system/etc" 2>/dev/null
    cp -f "$STAGE/zygisk/arm64-v8a.so" "$MODDIR/zygisk/arm64-v8a.so" 2>/dev/null
    cp -f "$STAGE/zygisk/armeabi-v7a.so" "$MODDIR/zygisk/armeabi-v7a.so" 2>/dev/null
    cp -f "$STAGE/native-service.sh" "$MODDIR/native-service.sh" 2>/dev/null
    cp -f "$STAGE/native.prop" "$MODDIR/native.prop" 2>/dev/null
    cp -f "$STAGE/bin/cdpd.dex" "$MODDIR/bin/cdpd.dex" 2>/dev/null
    cp -f "$STAGE/system/etc/fontbridge_native.version" "$MODDIR/system/etc/fontbridge_native.version" 2>/dev/null
    # Do not overwrite an existing user config; Native service syncs the current
    # /data/local/tmp config to the module overlay on boot.
    if [ -f "$STAGE/system/etc/fontbridge_native.conf" ] && [ ! -f "$MODDIR/system/etc/fontbridge_native.conf" ]; then
      cp -f "$STAGE/system/etc/fontbridge_native.conf" "$MODDIR/system/etc/fontbridge_native.conf" 2>/dev/null
    fi
    chmod 755 "$MODDIR/native-service.sh" 2>/dev/null
    chmod 644 "$MODDIR/native.prop" "$MODDIR/zygisk/"*.so "$MODDIR/bin/cdpd.dex" "$MODDIR/system/etc/fontbridge_native."* 2>/dev/null
    rm -rf "$STAGE" 2>/dev/null
    _v=$(sed -n 's/^version=//p' "$MODDIR/native.prop" 2>/dev/null | head -n1 | tr -d '\r')
    {
      echo "installed=1"
      echo "embedded=1"
      echo "version=${_v:-1.0}"
      echo "abi=arm64 armv7"
    } > "$STATE" 2>/dev/null
    chmod 644 "$STATE" 2>/dev/null
  fi
  exit 0
fi

[ -s "$IN" ] || { echo "ERROR:没有安装包"; exit 1; }
OUT=$(sh "$MODDIR/bin/pkgfile.sh" "$IN" "$CLEAN" 2>&1) || { echo "ERROR:$OUT"; exit 1; }
unzip -p "$CLEAN" native.prop > "$PROP" 2>/dev/null || { echo "ERROR:缺 native.prop"; exit 1; }
ID=$(sed -n 's/^id=//p' "$PROP" | head -n1 | tr -d '\r')
MAGIC=$(sed -n 's/^magic=//p' "$PROP" | head -n1 | tr -d '\r')
KIND=$(sed -n 's/^kind=//p' "$PROP" | head -n1 | tr -d '\r')
[ "$ID" = "fontbridge_native" ] || { echo "ERROR:不是 FontBridge Native（id=$ID）"; exit 1; }
[ "$MAGIC" = "fontbridge-native" ] || { echo "ERROR:插件标记不对"; exit 1; }
[ "$KIND" = "zygisk-module" ] || { echo "ERROR:不是 Zygisk 模块"; exit 1; }
unzip -p "$CLEAN" module.prop > "$MPROP" 2>/dev/null || { echo "ERROR:缺 module.prop"; exit 1; }
MID=$(sed -n 's/^id=//p' "$MPROP" | head -n1 | tr -d '\r')
[ "$MID" = "fontbridge_native" ] || { echo "ERROR:module.prop id=$MID"; exit 1; }

rm -rf "$STAGE" 2>/dev/null
mkdir -p "$STAGE/zygisk" "$STAGE/bin" "$STAGE/system/etc" 2>/dev/null || { echo "ERROR:无法创建暂存目录"; exit 1; }
unzip -p "$CLEAN" zygisk/arm64-v8a.so > "$STAGE/zygisk/arm64-v8a.so" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺 arm64 zygisk"; exit 1; }
unzip -p "$CLEAN" zygisk/armeabi-v7a.so > "$STAGE/zygisk/armeabi-v7a.so" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺 armv7 zygisk"; exit 1; }
unzip -p "$CLEAN" service.sh > "$STAGE/native-service.sh" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺 service.sh"; exit 1; }
unzip -p "$CLEAN" native.prop > "$STAGE/native.prop" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺 native.prop"; exit 1; }
unzip -p "$CLEAN" bin/cdpd.dex > "$STAGE/bin/cdpd.dex" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺 cdpd.dex"; exit 1; }
unzip -p "$CLEAN" system/etc/fontbridge_native.version > "$STAGE/system/etc/fontbridge_native.version" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:缺版本标记"; exit 1; }
[ -f /data/local/tmp/fontbridge_native.conf ] && cp -f /data/local/tmp/fontbridge_native.conf "$STAGE/system/etc/fontbridge_native.conf" 2>/dev/null
touch "$STAGE/ready" 2>/dev/null || { rm -rf "$STAGE"; echo "ERROR:无法写入暂存标记"; exit 1; }
NV=$(sed -n 's/^version=//p' "$PROP" | head -n1 | tr -d '\r')
_inst=0; [ -f "$MODDIR/native.prop" ] && _inst=1
{
  echo "installed=$_inst"
  echo "pending=1"
  echo "version=${NV:-1.0}"
  echo "abi=arm64 armv7"
} > "$STATE" 2>/dev/null
chmod 644 "$STATE" 2>/dev/null
echo "OK:Native 已校验并暂存，重启后生效"
exit 0
