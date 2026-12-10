# 13 — استعادة الإقلاع المزدوج بعد تحديث HyperOS (OTA)

> حالة حقيقية: بعد التحديث من HyperOS 1.0.1 إلى 1.0.6.0 يقلع الجهاز **أندرويد فقط**
> وتختفي قائمة rEFInd. هذا المستند يشرح السبب والتراجع الآمن.
>
> ✅ **مُتحقَّق منه على جهاز حقيقي (1.0.6.0):** إعادة الـ sideload أعادت rEFInd وأقلعت
> أوبونتو بنجاح. الفتحة النشطة كانت **`a`** — تحقّق دائماً بـ `fastboot getvar current-slot`
> ولا تفترض أنها `b`.

## 1. لماذا يحدث؟

سلسلة الإقلاع في هذا المشروع:

```
بوتلودر مُرقَّع بـ DBPK  →  يقرأ ESP/EFI/BOOT/bootaa64.efi (rEFInd)
                                  ├── EFI/Ubuntu/*.efi        → أوبونتو
                                  └── EFI/android/Reboot2Android.efi → أندرويد
```

تحديث أندرويد (OTA) **يكتب صورة `boot` أصلية فوق الفتحة النشطة** (`boot_a` أو `boot_b`)،
فيُزال ترقيع DBPK. النتيجة: البوتلودر يعود لسلوكه الأصلي ويتجاهل ESP، فيقلع أندرويد مباشرة.

> **قسما `linux` و `esp` عادةً لا يُمسّان.** أوبونتو ما زالت موجودة؛ المشكلة في «البوابة» فقط.
> لا حاجة لإعادة التثبيت ولا لإعادة التقسيم.

## 2. قبل أي شيء — منع الخسارة

```bash
# من Fastboot: اعرف الفتحة النشطة
fastboot getvar current-slot        # a أو b
fastboot getvar unlocked            # يجب أن يكون yes

# من TWRP: خُذ نسخة من صورة الإقلاع الحالية (1.0.6.0)
adb shell dd if=/dev/block/by-name/boot_<slot> of=/sdcard/boot_<slot>.1.0.6.img
adb pull /sdcard/boot_<slot>.1.0.6.img
```

**لا تفلش** `Boot_HyperOS1.0.1_GlobalOriginal_PatchmagiskV27_by-Artoseven.img` على 1.0.6.0 —
تلك الصورة خاصة بـ 1.0.1 وحدها. **لا تُشغّل** `setup_ubuntu.sh` (يُعيد التقسيم).

## 3. استعادة القائمة

1. أدخل Fastboot: إطفاء كامل → ضغط مطوّل **Volume Down** + كابل حتى تظهر `FASTBOOT`.
2. أقلع TWRP **مؤقتاً** (دون تثبيته) — قد تحتاج 2–3 محاولات:
   ```bash
   fastboot boot V4-MODDED-TWRP-LINUX.img
   ```
3. في TWRP: **Advanced → ADB Sideload**، اسحب شريط التأكيد، ثم من الحاسوب:
   ```bash
   adb sideload installer_bootmanager_NOSB.zip
   ```
   انتظر `Total xfer: 1.00x`.
4. أعد التشغيل من TWRP (Reboot → System). يجب أن يظهر **rEFInd** بدل شعار شاومي:
   - اختر `6.14.11` أولاً (الأكثر أماناً على كل الأجهزة).
   - ثم جرّب مدخل **Reboot to Android** للتأكد أن 1.0.6.0 تُقلع через المدخل.
5. احتفظ دائماً بنسخة `boot_<slot>.1.0.6.img` التي أخذتها في الخطوة 2.

## 4. إن لم يظهر rEFInd

لا تُكرّر الـ sideload عشوائياً. أعد الجهاز إلى Fastboot وأعد الصورة الأصلية:

```bash
fastboot flash boot_<slot> boot_<slot>.1.0.6.img
fastboot reboot
```

هذا يُعيد أندرويد 1.0.6.0 كما كان بلا فقدان بيانات. السبب على الأرجح أن حزمة
`installer_bootmanager_NOSB.zip` (2025) لم تُختبر على صورة إقلاع 1.0.6.0؛ المستودع
الأصلي `TheMojoMan/xiaomi-nabu` مؤرشف ولا يوجد إصدار أحدث. في هذه الحالة يلزم
حزمة bootmanager مُحدَّثة أو بناء مُخصَّص — لا حلّ بفلاش عشوائي.

## 5. تحقّق سريع بعد النجاح

```bash
sudo bash scripts/diagnostics/health-check.sh
sudo bash scripts/boot/install-android-entry.sh --check
```

→ العودة إلى [07 — الأعطال الشائعة](07-troubleshooting.md#9-الإقلاع-المزدوج)
