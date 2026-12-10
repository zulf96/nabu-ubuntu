# أدوات استعادة الإقلاع بعد OTA

هذه الأدوات تُصلح حالة اختفاء قائمة rEFInd بعد تحديث HyperOS عبر OTA: تحديث أندرويد
يكتب صورة `boot` أصلية فوق الفتحة النشطة ويزيل ترقيع DBPK Bootmanager.
قسما `linux` و `esp` لا يُمسّان، فلا حاجة لإعادة التثبيت.

> ✅ مُختبَرة على جهاز حقيقي: HyperOS 1.0.1 → **1.0.6.0**، الفتحة النشطة كانت **`a`**.
> رEFInd عاد وأوبونتو قلعت بنجاح. راجع [docs/13-ota-recovery.md](../../docs/13-ota-recovery.md).

## الاستخدام (حاسوب أوبونتو)

```bash
bash tools/ota-recovery/recover.sh
```

السكربت ينزّل تلقائياً `adb`/`fastboot` وصورة TWRP المعدّلة وحزمة Bootmanager，
ويتحقق من البصمات، ويقلع TWRP مؤقتاً، ويأخذ نسخة احتياطية من `boot_<slot>`،
ثم يعيد تطبيق الترقيع عبر `adb sideload` ويعيد التشغيل.

**المطلوب منك يدوياً ثلاث مرات فقط:**
1. وضع الجهاز في Fastboot (إطفاء + Volume Down + USB).
2. في TWRP: **Advanced ← ADB Sideload ← اسحب شريط التأكيد**.
3. تأكيد ظهور rEFInd بعد إعادة التشغيل.

## التراجع الآمن

```bash
bash tools/ota-recovery/restore.sh            # أحدث نسخة للفتحة النشطة
bash tools/ota-recovery/restore.sh /path/img  # أو صورة محددة
```

يعيد الصورة الأصلية (مثلاً HyperOS 1.0.6.0) بدون فقدان البيانات.

## البصمات

| الملف | SHA-256 |
|---|---|
| `V4-MODDED-TWRP-LINUX.img` | `21f75370cfe679c77f98f8e46673df69eba8e3cc895d2f0d3bdbf386fdc168ee` |
| `installer_bootmanager_NOSB.zip` | `3aabbf49771784fe3dd0b4fc9502ae20da2da0e2557f429087cee2fb4c607c3c` |

المصدر: [TheMojoMan/xiaomi-nabu](https://github.com/TheMojoMan/xiaomi-nabu/releases/tag/ubuntu-26.04-v1.0.0).

## محظورات

- لا تفلش `Boot_HyperOS1.0.1_Global...img` على 1.0.6.0.
- لا تشغّل `setup_ubuntu.sh` (يُعيد التقسيم).
- لا تحذف `esp` أو `EFI/BOOT`.
