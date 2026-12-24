#!/system/bin/sh
# ===========================================================================
# metricsfix.sh —— 让默认 sans-serif 槽位沿用原厂字体的垂直度量
#
# 背景：CFS 卸载/挂载字体时是把导入字体重叠到槽位上。字体自带的 hhea/OS-2
# 和 head 外框可能与目标槽位原厂字体不同。HyperOS 状态栏时钟使用
# MitypeVF，网速/默认 UI 使用 MiSansVF_Overlay，换字体后会整体上移/下移。
#
# 做法：
#   1. 在字体还没挂载时，记录默认 sans-serif（fonts.xml 里 400/500 字重）
#      以及 HyperOS 状态栏/数字回退字体（MitypeVF、MiSansLatinVF 等）的原厂度量；
#   2. 应用字体时，只为这些槽位生成一份“目标度量”的字体副本；
#   3. 计划里这些槽位改挂副本，其余槽位仍然挂原字体。
#
# 注意：Android 的 FontMetrics.top/bottom 会用到 head.yMin/yMax，只同步
# hhea/OS-2 不够。导入字体自己的 head 外框通常比原厂大（例如 -452..974），
# TextView 居中后仍会把文字向上推。所以 head.yMin/yMax 也必须一起复制。
#
# 默认开启，settings.conf 里 metrics_align=0 可关闭。
# ===========================================================================

MF_LIB="${LIB:-/data/adb/custom_font_lib}"
MF_METRICS_DIR="$MF_LIB/.metrics"
MF_TARGETS="$MF_METRICS_DIR/targets"
MF_FSROOT="${FSROOT:-}"

_mf_enabled() {
  if command -v cfg_get >/dev/null 2>&1; then
    [ "$(cfg_get metrics_align 1 2>/dev/null)" != "0" ] || return 1
  fi
  return 0
}

_mf_u16be() {
  local f="$1" off="$2" b1 b2
  set -- $(od -An -tu1 -j "$off" -N 2 "$f" 2>/dev/null)
  [ $# -ge 2 ] || return 1
  b1=$1; b2=$2
  echo $(( b1 * 256 + b2 ))
}

_mf_u32be() {
  local f="$1" off="$2"
  set -- $(od -An -tu1 -j "$off" -N 4 "$f" 2>/dev/null)
  [ $# -ge 4 ] || return 1
  echo $(( $1 * 16777216 + $2 * 65536 + $3 * 256 + $4 ))
}

_mf_s16() {
  local v="$1"
  case "$v" in ''|*[!0-9]*) return 1 ;; esac
  if [ "$v" -ge 32768 ]; then
    echo $(( v - 65536 ))
  else
    echo "$v"
  fi
}

_mf_table_off() {
  local f="$1" want="$2" n i off tag
  n=$(_mf_u16be "$f" 4) || return 1
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  [ "$n" -ge 1 ] 2>/dev/null && [ "$n" -le 512 ] || return 1
  i=0
  while [ "$i" -lt "$n" ]; do
    off=$(( 12 + i * 16 ))
    tag=$(dd if="$f" bs=1 skip="$off" count=4 2>/dev/null)
    if [ "$tag" = "$want" ]; then
      _mf_u32be "$f" $(( off + 8 ))
      return $?
    fi
    i=$(( i + 1 ))
  done
  return 1
}

mf_read_metrics() {
  local f="$1" magic head_off hhea_off os2_off upem asc desc gap ta td tg wa wd fs use
  local hmin hmax
  [ -f "$f" ] || return 1
  magic=$(od -An -tx1 -j 0 -N 4 "$f" 2>/dev/null | tr -d ' \n')
  case "$magic" in 74746366) return 1 ;; esac
  head_off=$(_mf_table_off "$f" head) || return 1
  hhea_off=$(_mf_table_off "$f" hhea) || return 1
  os2_off=$(_mf_table_off "$f" "OS/2") || return 1
  upem=$(_mf_u16be "$f" $(( head_off + 18 ))) || return 1
  asc=$(_mf_s16 "$(_mf_u16be "$f" $(( hhea_off + 4 )))") || return 1
  desc=$(_mf_s16 "$(_mf_u16be "$f" $(( hhea_off + 6 )))") || return 1
  gap=$(_mf_u16be "$f" $(( hhea_off + 8 ))) || return 1
  ta=$(_mf_s16 "$(_mf_u16be "$f" $(( os2_off + 68 )))") || return 1
  td=$(_mf_s16 "$(_mf_u16be "$f" $(( os2_off + 70 )))") || return 1
  tg=$(_mf_u16be "$f" $(( os2_off + 72 ))) || return 1
  wa=$(_mf_u16be "$f" $(( os2_off + 74 ))) || return 1
  wd=$(_mf_u16be "$f" $(( os2_off + 76 ))) || return 1
  fs=$(_mf_u16be "$f" $(( os2_off + 62 ))) || return 1
  hmin=$(_mf_s16 "$(_mf_u16be "$f" $(( head_off + 38 )))") || return 1
  hmax=$(_mf_s16 "$(_mf_u16be "$f" $(( head_off + 42 )))") || return 1
  use=$(( (fs >> 7) & 1 ))
  printf '%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s' \
    "$upem" "$asc" "$desc" "$gap" "$ta" "$td" "$tg" "$wa" "$wd" "$use" "$hmin" "$hmax"
}

_mf_xml_files() {
  local x
  for x in \
    "$MF_FSROOT/system/etc/fonts.xml" \
    "$MF_FSROOT/system/etc/font_fallback.xml" \
    "$MF_FSROOT/system/etc/fonts_additional.xml" \
    "$MF_FSROOT/system_ext/etc/fonts.xml" \
    "$MF_FSROOT/product/etc/fonts.xml" \
    "$MF_FSROOT/product/etc/font_fallback.xml" \
    "$MF_FSROOT/vendor/etc/fonts.xml" \
    "$MF_FSROOT/odm/etc/fonts.xml"; do
    [ -f "$x" ] && printf '%s\n' "$x"
  done
}

_mf_default_sans_names() {
  local x
  for x in $(_mf_xml_files); do
    [ -f "$x" ] || continue
    tr '\n\r\t' '   ' 2>/dev/null < "$x" \
      | sed 's/<family/\n<family/g' \
      | awk '
        /<family/ {
          line=$0
          name=""
          if (match(line, /name="[^"]*"/)) name=substr(line,RSTART+6,RLENGTH-7)
          if (name != "sans-serif") next
          rest=line
          while (match(rest, /<font[^>]*>/)) {
            hdr=substr(rest,RSTART,RLENGTH)
            after=substr(rest,RSTART+RLENGTH)
            weight=""
            if (match(hdr, /weight="[0-9]+"/)) weight=substr(hdr,RSTART+8,RLENGTH-9)
            if (weight == "" || weight == "400" || weight == "500") {
              if (match(after, /^[[:space:]]*[^[:space:]<]+/)) {
                fname=substr(after,RSTART,RLENGTH)
                gsub(/^[[:space:]]+/, "", fname)
                if (tolower(fname) ~ /\.(ttf|otf|ttc)$/) print fname
              }
            }
            rest=after
          }
        }'
  done | sort -u
}

# 这些字体不在 fonts.xml 的 sans-serif 家族里，但 HyperOS 状态栏时钟会走
# MitypeVF；数值回退还可能走 MiSansLatinVF。不把它们纳入的话，
# 默认 sans-serif 对齐了，状态栏时钟仍可能因为 MitypeVF 行框不同而上移。
_mf_extra_names() {
  printf '%s\n' MitypeVF.ttf Mitype2019-40.ttf MiSansLatinVF.ttf MiSansVF.ttf
}

_mf_resolve_font() {
  local name="$1" p real d
  case "$name" in
    */*)
      p="$MF_FSROOT$name"
      [ -f "$p" ] || return 1
      real=$(readlink -f "$p" 2>/dev/null)
      [ -n "$real" ] || real="$p"
      printf '%s' "$real"
      return 0
      ;;
  esac
  for d in /system/fonts /system_ext/fonts /product/fonts /vendor/fonts \
           /odm/fonts /my_product/fonts /my_region/fonts /my_company/fonts \
           /my_carrier/fonts /my_stock/fonts; do
    p="$MF_FSROOT${d}/${name}"
    if [ -f "$p" ]; then
      real=$(readlink -f "$p" 2>/dev/null)
      [ -n "$real" ] || real="$p"
      printf '%s' "$real"
      return 0
    fi
  done
  return 1
}

# 当前目标文件是否就是本模块正在挂的“原始导入字体”？
#   manager 挂载模式下，开机 post-fs-data 执行时管理器可能已经把旧字体挂上去了。
#   如果这时去读，会把旧字体的度量误当成原厂值写进 targets，之后越修越偏。
#   只要发现目标还是当前原始字体，就放弃本次采集（已有的 targets 保留）。
_mf_target_is_active_raw() {
  local f="$1" id raw
  [ -n "${MODDIR:-}" ] && [ -f "$MODDIR/active_font" ] || return 1
  id=$(tr -d '[:space:]' 2>/dev/null < "$MODDIR/active_font")
  case "$id" in ""|none) return 1 ;; esac
  raw="$MF_LIB/$id.ttf"
  [ -f "$raw" ] && [ -f "$f" ] || return 1
  [ "$(stat -L -c '%d:%i' "$f" 2>/dev/null)" = "$(stat -L -c '%d:%i' "$raw" 2>/dev/null)" ] && return 0
  # 管理器 overlay 可能改掉 inode；再用大小 + 内容兜底识别“这就是当前原始字体”。
  [ "$(stat -L -c '%s' "$f" 2>/dev/null)" = "$(stat -L -c '%s' "$raw" 2>/dev/null)" ] || return 1
  [ "$(md5sum "$f" 2>/dev/null | awk '{print $1}')" = "$(md5sum "$raw" 2>/dev/null | awk '{print $1}')" ]
}

mf_capture_targets() {
  _mf_enabled || return 0
  local tmp lines name real m bad=0
  mkdir -p "$MF_METRICS_DIR" 2>/dev/null || return 1
  tmp="$MF_TARGETS.tmp.$$"
  lines="$MF_METRICS_DIR/.capture.$$"
  : > "$lines" 2>/dev/null || return 1
  for name in $(_mf_default_sans_names) $(_mf_extra_names); do
    case "$name" in ''|*'*'*) continue ;; esac
    real=$(_mf_resolve_font "$name") || continue
    [ -n "$real" ] || continue
    if _mf_target_is_active_raw "$real"; then
      bad=1
      break
    fi
    m=$(mf_read_metrics "$real") || continue
    printf '%s| %s %s |%s\n' "$real" "$name" "${real##*/}" "$m" >> "$lines"
  done
  if [ "$bad" = 1 ]; then
    rm -f "$lines" 2>/dev/null
    return 1
  fi
  if [ ! -s "$lines" ]; then
    rm -f "$lines" 2>/dev/null
    return 1
  fi
  {
    printf '#boot=%s\n' "$(cat /proc/sys/kernel/random/boot_id 2>/dev/null)"
    printf '#fp=%s\n' "$(getprop ro.build.fingerprint 2>/dev/null | tr -d '\r\n')"
    sort -u "$lines"
  } > "$tmp" 2>/dev/null
  rm -f "$lines" 2>/dev/null
  [ -s "$tmp" ] || { rm -f "$tmp" 2>/dev/null; return 1; }
  mv -f "$tmp" "$MF_TARGETS" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; return 1; }
  chmod 644 "$MF_TARGETS" 2>/dev/null
  return 0
}

mf_ensure_targets() {
  _mf_enabled || return 0
  [ -s "$MF_TARGETS" ] && return 0
  local af=""
  [ -n "${MODDIR:-}" ] && [ -f "$MODDIR/active_font" ] \
    && af=$(tr -d '[:space:]' 2>/dev/null < "$MODDIR/active_font")
  case "$af" in
    ""|none) mf_capture_targets ;;
    *) return 1 ;;
  esac
}

_mf_scale() {
  local v="$1" s="$2" t="$3" neg="" q
  case "$t" in ''|*[!0-9]*|0) return 1 ;; esac
  case "$s" in ''|*[!0-9]*|0) return 1 ;; esac
  case "$v" in
    -*) neg="-"; v=${v#-} ;;
  esac
  q=$(( (v * s + t / 2) / t ))
  printf '%s%s' "$neg" "$q"
}

_mf_w16() {
  local v="$1"
  case "$v" in -*) v=$(( 65536 + v )) ;; esac
  v=$(( v & 65535 ))
  printf "\\$(printf '%03o' $(( (v >> 8) & 255 )))\\$(printf '%03o' $(( v & 255 )))"
}

_mf_patch_metrics() {
  local f="$1" a="$2" d="$3" g="$4" ta="$5" td="$6" tg="$7" wa="$8" wd="$9" use="${10}"
  local hmin="${11}" hmax="${12}"
  local hhea_off os2_off head_off fs
  hhea_off=$(_mf_table_off "$f" hhea) || return 1
  os2_off=$(_mf_table_off "$f" "OS/2") || return 1
  head_off=$(_mf_table_off "$f" head) || return 1
  { _mf_w16 "$a"; _mf_w16 "$d"; _mf_w16 "$g"; } \
    | dd of="$f" bs=1 seek=$(( hhea_off + 4 )) conv=notrunc 2>/dev/null || return 1
  fs=$(_mf_u16be "$f" $(( os2_off + 62 ))) || return 1
  if [ "$use" = 1 ]; then
    fs=$(( fs | 0x80 ))
  else
    fs=$(( fs & 65279 ))
  fi
  { _mf_w16 "$fs"; } \
    | dd of="$f" bs=1 seek=$(( os2_off + 62 )) conv=notrunc 2>/dev/null || return 1
  { _mf_w16 "$ta"; _mf_w16 "$td"; _mf_w16 "$tg"; _mf_w16 "$wa"; _mf_w16 "$wd"; } \
    | dd of="$f" bs=1 seek=$(( os2_off + 68 )) conv=notrunc 2>/dev/null || return 1
  { _mf_w16 "$hmin"; } \
    | dd of="$f" bs=1 seek=$(( head_off + 38 )) conv=notrunc 2>/dev/null || return 1
  { _mf_w16 "$hmax"; } \
    | dd of="$f" bs=1 seek=$(( head_off + 42 )) conv=notrunc 2>/dev/null || return 1
  return 0
}

_mf_variant_for_target() {
  local sel="$1" tu="$2" ta="$3" td="$4" tg="$5" tta="$6" ttd="$7" ttg="$8" twa="$9" twd="${10}" tuse="${11}"
  local thmin="${12}" thmax="${13}"
  local src="$MF_LIB/$sel.ttf" sm su sa sd sg sta std stg swa swd suse shmin shmax
  local na nd ng nta ntd ntg nwa nwd nhmin nhmax sig var tmp size free need check
  [ -f "$src" ] || return 1
  case "$tuse" in 0|1) ;; *) return 1 ;; esac
  sm=$(mf_read_metrics "$src") || return 1
  IFS='|' read -r su sa sd sg sta std stg swa swd suse shmin shmax <<EOF
$sm
EOF
  # 旧版 targets 没有 head 字段时，保持旧行为（不覆盖 head），避免升级途中
  # 在首次重启前误生成缺字段变体。
  [ -n "$thmin" ] || thmin="$shmin"
  [ -n "$thmax" ] || thmax="$shmax"
  na=$(_mf_scale "$ta" "$su" "$tu") || return 1
  nd=$(_mf_scale "$td" "$su" "$tu") || return 1
  ng=$(_mf_scale "$tg" "$su" "$tu") || return 1
  nta=$(_mf_scale "$tta" "$su" "$tu") || return 1
  ntd=$(_mf_scale "$ttd" "$su" "$tu") || return 1
  ntg=$(_mf_scale "$ttg" "$su" "$tu") || return 1
  nwa=$(_mf_scale "$twa" "$su" "$tu") || return 1
  nwd=$(_mf_scale "$twd" "$su" "$tu") || return 1
  nhmin=$(_mf_scale "$thmin" "$su" "$tu") || return 1
  nhmax=$(_mf_scale "$thmax" "$su" "$tu") || return 1
  if [ "$sa" = "$na" ] && [ "$sd" = "$nd" ] && [ "$sg" = "$ng" ] \
     && [ "$sta" = "$nta" ] && [ "$std" = "$ntd" ] && [ "$stg" = "$ntg" ] \
     && [ "$swa" = "$nwa" ] && [ "$swd" = "$nwd" ] && [ "$suse" = "$tuse" ] \
     && [ "$shmin" = "$nhmin" ] && [ "$shmax" = "$nhmax" ]; then
    return 2
  fi
  sig=$(printf 'v2|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s' \
        "$su" "$na" "$nd" "$ng" "$nta" "$ntd" "$ntg" "$nwa" "$nwd" "$tuse" "$nhmin" "$nhmax" \
        | md5sum 2>/dev/null | awk '{ printf "%s", substr($1, 1, 12) }')
  [ -n "$sig" ] || return 1
  var="$MF_METRICS_DIR/$sel.$sig.ttf"
  if [ -s "$var" ]; then
    printf '%s' "$var"
    return 0
  fi
  mkdir -p "$MF_METRICS_DIR" 2>/dev/null || return 1
  size=$(stat -c '%s' "$src" 2>/dev/null | tr -dc '0-9')
  free=$(df -k "$MF_METRICS_DIR" 2>/dev/null | tail -n 1 | tr -s ' ' | cut -d ' ' -f4 | tr -dc '0-9')
  case "$size" in ''|*[!0-9]*) size=0 ;; esac
  need=$(( size / 1024 + 4096 ))
  if [ -n "$free" ] && [ "$free" -lt "$need" ] 2>/dev/null; then
    return 1
  fi
  tmp="$var.tmp.$$"
  cp -f "$src" "$tmp" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; return 1; }
  if ! _mf_patch_metrics "$tmp" "$na" "$nd" "$ng" "$nta" "$ntd" "$ntg" "$nwa" "$nwd" "$tuse" "$nhmin" "$nhmax"; then
    rm -f "$tmp" 2>/dev/null
    return 1
  fi
  check=$(mf_read_metrics "$tmp") || { rm -f "$tmp" 2>/dev/null; return 1; }
  if [ "$check" != "$su|$na|$nd|$ng|$nta|$ntd|$ntg|$nwa|$nwd|$tuse|$nhmin|$nhmax" ]; then
    rm -f "$tmp" 2>/dev/null
    return 1
  fi
  chmod 644 "$tmp" 2>/dev/null
  if command -v chcon >/dev/null 2>&1; then
    chcon u:object_r:system_file:s0 "$tmp" 2>/dev/null
  fi
  mv -f "$tmp" "$var" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; return 1; }
  printf '%s' "$var"
  return 0
}

mf_rewrite_plan() {
  local sel="$1" plan="$2" tmp line role rel src base newline real var rc fid slot_link
  local treal tnames t_upem t_a t_d t_g t_ta t_td t_tg t_wa t_wd t_use t_hmin t_hmax
  [ "${MF_SKIP_VARIANTS:-0}" = 1 ] && return 0
  _mf_enabled || return 0
  [ -s "$plan" ] || return 0
  [ -s "$MF_TARGETS" ] || mf_ensure_targets || return 0
  tmp="$plan.ma.$$"
  : > "$tmp" 2>/dev/null || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    role=""; rel=""; src=""
    set -- $line
    role=${1:-}; rel=${2:-}; src=${3:-}
    if [ -z "$rel" ]; then
      printf '%s\n' "$line" >> "$tmp"
      continue
    fi
    newline="$line"
    if [ -z "$src" ]; then
      base=${rel##*/}
      # 组合字体（idA+idB）里每个槽位实际用的字体按角色不同：
      # 例如 main/cjk 用中文字体，latin 用英文字体。要用真实 id 取源字体。
      fid="$sel"
      case "$sel" in
        *+*) command -v font_for_role >/dev/null 2>&1 && fid=$(font_for_role "$sel" "$role") ;;
      esac
      [ -n "$fid" ] || fid="$sel"
      slot_link=0
      [ -L "${MF_FSROOT}/$rel" ] && slot_link=1
      real=""
      while IFS='|' read -r treal tnames t_upem t_a t_d t_g t_ta t_td t_tg t_wa t_wd t_use t_hmin t_hmax; do
        case "$treal" in \#*|"") continue ;; esac
        case "$tnames" in
          *" $base "*) ;;
          *) [ "$slot_link" = 1 ] || continue ;;
        esac
        [ -n "$real" ] || real=$(readlink -f "${MF_FSROOT}/$rel" 2>/dev/null)
        [ -n "$real" ] || continue
        [ "$real" = "$treal" ] || continue
        var=$(_mf_variant_for_target "$fid" "$t_upem" "$t_a" "$t_d" "$t_g" \
              "$t_ta" "$t_td" "$t_tg" "$t_wa" "$t_wd" "$t_use" "$t_hmin" "$t_hmax")
        rc=$?
        if [ "$rc" = 0 ] && [ -n "$var" ]; then
          newline="$role $rel $var"
        fi
        break
      done < "$MF_TARGETS"
    fi
    printf '%s\n' "$newline" >> "$tmp"
  done < "$plan"
  mv -f "$tmp" "$plan" 2>/dev/null || { rm -f "$tmp" 2>/dev/null; return 1; }
  return 0
}

mf_plan_cache_key() {
  local v="ma1" ts
  if [ -f "${MODDIR:-}/metricsfix.sh" ]; then
    ts=$(stat -c '%s' "$MODDIR/metricsfix.sh" 2>/dev/null)
    v="$v:$ts"
  fi
  if command -v cfg_get >/dev/null 2>&1; then
    v="$v:$(cfg_get metrics_align 1 2>/dev/null)"
  fi
  if [ -s "$MF_TARGETS" ]; then
    # 不要把 #boot= 之类的头部算进 key：它每次开机都变，否则计划缓存永远失效。
    ts=$(grep -v '^#' "$MF_TARGETS" 2>/dev/null | md5sum 2>/dev/null | awk '{ printf "%s", $1 }')
    case "$ts" in ''|*[!0-9a-fA-F]*) ;; *) v="$v:$ts" ;; esac
  fi
  printf '%s' "$v" | md5sum 2>/dev/null | awk '{ printf "%s", substr($1, 1, 8) }'
}

mf_prune_variants() {
  local moddir="${1:-${MODDIR:-}}" used f
  [ -d "$MF_METRICS_DIR" ] || return 0
  [ -s "$moddir/slots.map" ] || return 0
  used=" $(awk 'NF >= 3 { print $NF }' "$moddir/slots.map" "$moddir/slots.boot.map" 2>/dev/null | tr '\n' ' ') "
  for f in "$MF_METRICS_DIR"/*.ttf; do
    [ -f "$f" ] || continue
    case "$used" in
      *" $f "*) ;;
      *) rm -f "$f" 2>/dev/null ;;
    esac
  done
  return 0
}
