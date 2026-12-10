#!/usr/bin/env bash
# restore.sh — التراجع الآمن: إعادة صورة boot الأصلية (مثلاً HyperOS 1.0.6.0)
# يُستخدم فقط إن لم تظهر قائمة rEFInd بعد recover.sh
#
# الاستخدام:
#   bash restore.sh                 # يختار أحدث نسخة للفتحة النشطة تلقائياً
#   bash restore.sh /path/boot_a_1.0.6.img
set -uo pipefail

D="${NABU_RECOVERY_DIR:-$HOME/nabu-recovery}"
mkdir -p "$D/backups"
cd "$D"
log()  { printf '\n==> %s\n' "$*"; }
info() { printf '    %s\n' "$*"; }
die()  { printf '\nخطأ: %s\n' "$*" >&2; exit 1; }

PT_URL=https://dl.google.com/android/repository/platform-tools-latest-linux.zip
if [ ! -x "$D/platform-tools/fastboot" ]; then
  curl -fL --retry 3 -o "$D/pt.zip" "$PT_URL" || die "فشل تنزيل platform-tools"
  unzip -q -o "$D/pt.zip" || die "فشل فك platform-tools"
  rm -f "$D/pt.zip"
fi
F="$D/platform-tools/fastboot"

log "أعد الجهاز إلى Fastboot (Volume Down + USB)"
read -r -p "    اضغط Enter عند ظهور شاشة FASTBOOT: " _
for i in $(seq 1 120); do
  "$F" devices 2>/dev/null | grep -qw fastboot && break
  sleep 1
  [ "$i" -eq 120 ] && die "لم أجد جهازاً في Fastboot"
done

slot=$("$F" getvar current-slot 2>&1 | awk '/current-slot:/{print $2; exit}')
[ -n "$slot" ] || die "لم أعرف الفتحة النشطة"

BK="${1:-$(ls -1t "$D"/backups/boot_${slot}_*.img 2>/dev/null | head -1)}"
[ -n "$BK" ] && [ -f "$BK" ] || die "لا توجد نسخة احتياطية للفتحة $slot في $D/backups"
log "الفتحة: $slot | النسخة: $BK"

"$F" flash "boot_${slot}" "$BK" || die "فشل الكتابة — توقف"
"$F" reboot
log "أُعيدت الصورة الأصلية. الجهاز يقلع أندرويد فقط (بدون rEFInd)."
info "لا تفلش صورة HyperOS 1.0.1 على 1.0.6.0."
