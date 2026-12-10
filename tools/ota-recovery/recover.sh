#!/usr/bin/env bash
# recover.sh — استعادة قائمة rEFInd بعد تحديث HyperOS (OTA)
# مُختبَر على جهاز حقيقي: HyperOS 1.0.1 → 1.0.6.0، الفتحة النشطة `a`.
#
# الاستخدام على حاسوب أوبونتو:
#   bash recover.sh
#
# لا يلمس قسما linux أو esp، ولا يُعيد التقسيم. يرقّع قسم boot الحالي فقط.
# ينزّل أدوات adb/fastboot والملفات المطلوبة تلقائياً، ويتحقق من البصمات،
# ويأخذ نسخة احتياطية من قسم boot قبل أي تعديل.
set -uo pipefail

D="${NABU_RECOVERY_DIR:-$HOME/nabu-recovery}"
mkdir -p "$D/files" "$D/backups"
cd "$D"

log()  { printf '\n==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
die()  { printf '\nخطأ: %s\n' "$*" >&2; exit 1; }

BASE=https://github.com/TheMojoMan/xiaomi-nabu/releases/download/ubuntu-26.04-v1.0.0
PT_URL=https://dl.google.com/android/repository/platform-tools-latest-linux.zip

log "0) تجهيز الأدوات والملفات ($D)"
if [ ! -x "$D/platform-tools/adb" ]; then
  curl -fL --retry 3 -o "$D/pt.zip" "$PT_URL" || die "فشل تنزيل platform-tools"
  unzip -q -o "$D/pt.zip" || die "فشل فك platform-tools"
  rm -f "$D/pt.zip"
fi
A="$D/platform-tools/adb"
F="$D/platform-tools/fastboot"
[ -x "$A" ] && [ -x "$F" ] || die "adb/fastboot غير جاهزين"

cd "$D/files"
[ -f V4-MODDED-TWRP-LINUX.img ] || curl -fL --retry 3 -O "$BASE/V4-MODDED-TWRP-LINUX.img" || die "فشل تنزيل TWRP"
[ -f installer_bootmanager_NOSB.zip ] || curl -fL --retry 3 -O "$BASE/installer_bootmanager_NOSB.zip" || die "فشل تنزيل Bootmanager"
cat > "$D/SHA256SUMS" <<'EOF'
21f75370cfe679c77f98f8e46673df69eba8e3cc895d2f0d3bdbf386fdc168ee  V4-MODDED-TWRP-LINUX.img
3aabbf49771784fe3dd0b4fc9502ae20da2da0e2557f429087cee2fb4c607c3c  installer_bootmanager_NOSB.zip
EOF
sha256sum -c "$D/SHA256SUMS" || die "البصمات غير مطابقة — توقف"
cd "$D"

wait_fastboot() {
  local i
  for i in $(seq 1 120); do
    "$F" devices 2>/dev/null | grep -qw fastboot && return 0
    sleep 1
  done
  return 1
}
wait_recovery() {
  local i s
  for i in $(seq 1 120); do
    s="$("$A" get-state 2>/dev/null || true)"
    [ "$s" = "recovery" ] && return 0
    [ "$s" = "sideload" ] && return 0
    sleep 1
  done
  return 1
}

log "1) ضع الجهاز في Fastboot"
info "أطفئ الجهاز تماماً، اعقد Volume Down ووصّل USB حتى تظهر شاشة FASTBOOT."
read -r -p "    اضغط Enter عند ظهور شاشة FASTBOOT: " _
wait_fastboot || die "لم أجد جهازاً في Fastboot"

product=$("$F" getvar product 2>&1 | awk '/product:/{print $2; exit}')
[ "$product" = "nabu" ] || die "الجهاز ليس nabu (product=$product)"
unlocked=$("$F" getvar unlocked 2>&1 | awk '/unlocked:/{print $2; exit}')
[ "$unlocked" = "yes" ] || die "البوتلودر مقفل"
slot=$("$F" getvar current-slot 2>&1 | awk '/current-slot:/{print $2; exit}')
[ -n "$slot" ] || die "لم أعرف الفتحة النشطة"
log "nabu | البوتلودر مفتوح | الفتحة النشطة: $slot"

ok=0
for n in 1 2 3; do
  log "2) إقلاع TWRP مؤقتاً ($n/3) — دون تثبيت"
  if "$F" boot "$D/files/V4-MODDED-TWRP-LINUX.img" && wait_recovery; then ok=1; break; fi
  info "إن عاد الجهاز إلى أندرويد، أعده إلى Fastboot (Volume Down + USB)."
  read -r -p "    ثم اضغط Enter: " _
done
[ "$ok" -eq 1 ] || die "TWRP لم يقلع بعد 3 محاولات"

BK="$D/backups/boot_${slot}_$(date +%Y%m%d-%H%M%S).img"
log "3) نسخة احتياطية من boot_$slot قبل التعديل"
"$A" shell "dd if=/dev/block/by-name/boot_${slot} of=/sdcard/nabu_boot_backup.img" >/dev/null 2>&1
"$A" pull /sdcard/nabu_boot_backup.img "$BK" >/dev/null 2>&1 || {
  "$A" shell "dd if=/dev/block/by-name/boot_${slot} of=/tmp/nabu_boot_backup.img" >/dev/null 2>&1
  "$A" pull /tmp/nabu_boot_backup.img "$BK" >/dev/null 2>&1 || die "فشل النسخ الاحتياطي — توقف قبل أي تعديل"
}
"$A" shell "rm -f /sdcard/nabu_boot_backup.img" >/dev/null 2>&1 || true
log "النسخة محفوظة: $BK"

log "4) التحقق من ESP (قراءة فقط)"
"$A" shell "mkdir -p /mnt/esp 2>/dev/null; mount -t vfat /dev/block/by-name/esp /mnt/esp 2>/dev/null; find /mnt/esp/EFI -maxdepth 2 -type f 2>/dev/null | head -20" || true

log "5) تطبيق ترقيع Bootmanager"
info "في TWRP: Advanced ← ADB Sideload ← اسحب شريط التأكيد."
read -r -p "    اضغط Enter بعد بدء شاشة Sideload: " _
"$A" sideload "$D/files/installer_bootmanager_NOSB.zip" || die "فشل sideload — لم يُجرَ أي تعديل"

log "6) إعادة التشغيل"
"$A" reboot
read -r -p "    هل ظهرت قائمة rEFInd؟ (y/N): " ans
case "$ans" in
  y|Y|نعم)
    log "تمت الاستعادة. اختر 6.14.11 أولاً، ثم جرّب «Reboot to Android»."
    info "احتفظ بالنسخة $BK."
    ;;
  *)
    log "لم تظهر القائمة — لا تُعد المحاولات عشوائياً."
    info "أعد الجهاز إلى Fastboot وشغّل: bash restore.sh \"$BK\""
    ;;
esac
