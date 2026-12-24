#!/system/bin/sh
# pkgfile.sh <signed-zip> <unsigned-out>
# 验证附加在 zip 末尾的 Ed25519 签名，并剥离出原始 zip。
set -u
IN="${1:-}"; OUT="${2:-}"
MAGIC="PORSCHE-PKG-SIG-V1"
BASE=$(cd "${0%/*}/.." 2>/dev/null && pwd)
V="$BASE/bin/cfs-verify"; KEYS="$BASE/engine_keys.conf"
[ -s "$IN" ] || { echo "ERROR:安装包不存在：$IN"; exit 1; }
[ -n "$OUT" ] || { echo "ERROR:缺少输出路径"; exit 1; }
[ -x "$V" ] || { echo "ERROR:模块缺少签名校验器"; exit 1; }
# 只在尾部找标记，避免扫描整个 80MB
_tailf="$OUT.tail.$$"
tail -c 2048 "$IN" > "$_tailf" 2>/dev/null || { rm -f "$_tailf"; echo "ERROR:读取包尾失败"; exit 1; }
_rel=$(grep -abo "$MAGIC" "$_tailf" 2>/dev/null | tail -n1 | cut -d: -f1)
[ -n "$_rel" ] || { rm -f "$_tailf"; echo "ERROR:没有压缩包签名（单文件签名标记缺失）"; exit 1; }
_sz=$(stat -c %s "$IN" 2>/dev/null | tr -dc '0-9')
_tail_sz=$(stat -c %s "$_tailf" 2>/dev/null | tr -dc '0-9')
_off=$((_sz - _tail_sz + _rel))
rm -f "$_tailf"
# 标记前有一个换行，剥离它；签名正文从 MAGIC 行开始
_strip=$_off
[ "$_strip" -gt 0 ] && _strip=$((_strip - 1))
head -c "$_strip" "$IN" > "$OUT" 2>/dev/null || { rm -f "$OUT"; echo "ERROR:剥离签名失败"; exit 1; }
_expected=$(tail -c +$((_off + 1)) "$IN" 2>/dev/null | sed -n '4p' | tr -d '\r\n ')
_kid=$(tail -c +$((_off + 1)) "$IN" 2>/dev/null | sed -n '2s/^ed25519://p' | tr -d '\r\n ')
_sig=$(tail -c +$((_off + 1)) "$IN" 2>/dev/null | sed -n '3p' | tr -d '\r\n ')
[ -n "$_expected" ] && [ -n "$_kid" ] && [ -n "$_sig" ] || { rm -f "$OUT"; echo "ERROR:压缩包签名格式不对"; exit 1; }
_got=$(sha256sum "$OUT" 2>/dev/null | awk '{print $1}')
[ "$_got" = "$_expected" ] || { rm -f "$OUT"; echo "ERROR:压缩包哈希不匹配（包被重新打包或损坏）"; exit 1; }
_pub=$(sed -n "s/^${_kid}=//p" "$KEYS" 2>/dev/null | head -n1 | tr -d '\r')
[ -n "$_pub" ] || [ "$_kid" != "ke8a0c97cbc65" ] || _pub="6510f3139b2bfea05c496053daf0484f15fd9349c4abde3dd5aeb5b6cfb432ba"
[ -n "$_pub" ] || { rm -f "$OUT"; echo "ERROR:不认识的签名密钥（$_kid）"; exit 1; }
_txt="$OUT.sha.$$"
printf '%s\n' "$_got" > "$_txt"
"$V" "$_txt" "$_sig" "$_pub" || { rm -f "$OUT" "$_txt"; echo "ERROR:压缩包签名无效"; exit 1; }
rm -f "$_txt"
echo "OK:zip-signature"
