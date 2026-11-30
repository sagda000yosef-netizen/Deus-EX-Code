# DEUS EX CODE

> The Code Decides... and You Choose.
> استراتيجية إيزومترية في الزمن الحقيقي + RPG خيال علمي — Godot 4.7.2 / GDScript.

---

## التشغيل السريع

```powershell
# 1) افتح المحرر على المشروع
C:\godot\Godot_v4.7.2-stable_win64.exe --path "e:\Godot_Projects\art\deus-ex-code" --editor

# 2) أو شغّل المشهد الرئيسي مباشرة
C:\godot\Godot_v4.7.2-stable_win64.exe --path "e:\Godot_Projects\art\deus-ex-code"
```

المشهد الرئيسي: `res://scenes/campaign/sector_map_screen.tscn` (خريطة القطاعات — بوابة الحملة، وتفتح المقدمة السينمائية ثم المهام)

### التحقق بدون واجهة (CI / فحص سريع)

```powershell
# تشغيل المشهد الرئيسي 200 إطار والبحث عن أخطاء
C:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --fixed-fps 60 --quit-after 200

# تشغيل اختبار منفرد
C:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script "res://tests/audio_system_test.gd"
```

---

## بنية المشروع

| المسار | المحتوى |
|---|---|
| `scenes/battlefield/` | مشاهد المراحل (Mission 01/02، Hub، Arena) |
| `scenes/intro/` | **المقدمة السينمائية** (7 لوحات + تخطي + ختم `intro_seen`) |
| `scripts/quests/` | منطق المهام والحملة |
| `scripts/managers/` | الخريطة، الكاميرا، التحديد، البناء، الضباب، الرادار |
| `scripts/units/` | `RTSKineticUnit` (حركة) و`RTSHeroCommander` (البطل) |
| `scripts/combat/` | `RTSCombatUnit` — وحدة قتالية بـ Sprite2D |
| `scripts/ai/` | `RTSAvatarBrain` و`RTSCombatBrain` — آلات الحالة |
| `scripts/economy/` | الطاقة، المعادن، التعدين، السوق |
| `scripts/core/` | الموارد (`RTSUnitData`)، الشبكة، العمق، شجرة التقدم |
| `data/` | **كل** بيانات اللعبة (`.tres` + `.json`) |
| `assets/` | الصور، الأصوات، الحركات |
| `tests/` | اختبارات `SceneTree` قابلة للتشغيل |
| `core/` | Autoloads (DataLoader، TelemetryBus، PlayerInputHub…) |

---

## المبادئ المعمارية (إلزامية)

1. **فصل الجسد عن العقل** — `CharacterBody2D` للفيزياء فقط، و`Node` للذكاء والقرارات.
2. **لا صحة ولا موت** — `sync_level` من 0 إلى 100. عند 0 يدخل الوحدة `STANDBY` لخمس ثوانٍ.
3. **البيانات خارج الكود** — أي رقم قابل للتوازن يعيش في `data/*.tres` أو `data/*.json`.
4. **المنظور الموحد** — كل كائن متحرك يستخدم `RTSDepthPerspective` مع فرز Y.
5. **مصدر واحد للحقيقة** — لا تكرر نفس البيانات في مسارين.

---

## التحكم

انظر `docs/CONTROLS.md` للقائمة الكاملة (كيبورد / يد تحكم / هاتف).

| اختصار | الوظيفة |
|---|---|
| `WASD` / الأسهم | تحريك الكاميرا (أو الوحدة في التحكم المباشر) |
| عجلة الماوس | تقريب/تبعيد |
| نقر/سحب يسار | تحديد (\+Shift للإضافة) |
| نقر يمين | حركة — أو **هجوم** إذا كان تحت المؤشر عدو |
| `Ctrl+1..5` / `1..5` | حفظ / استدعاء مجموعة وحدات |
| `X` أو `H` | إيقاف الوحدات (Hold) |
| `E` | تفعيل التحكم المباشر بالبطل |
| `1` `2` `3` | تبديل سلاح البطل (عصا / بندقية / ليزر) |
| `Space` / `Shift` / `Ctrl` | قفز / انخفاض / زحف |
| `Tab` | إظهار/إخفاء لوحة الأهداف |
| `F1` | دليل التحكم |
| أي مفتاح / زر (في المقدمة) | تخطي المقدمة |

---

## الاختبارات

```powershell
Get-ChildItem tests -Filter *.gd | ForEach-Object {
  & C:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script ("res://tests/" + $_.Name)
}
```

### التقاط إطار حقيقي للنافذة (فحص بصري)

```powershell
& C:\godot\Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 `
  --script res://tools/capture_frame.gd `
  -- --scene=res://scenes/intro/deus_intro_screen.tscn --after=5 --out=intro.png
# الصورة تُكتب إلى user:// ثم: %APPDATA%\Godot\app_userdata\Deus Ex Code\intro.png
```

---

## التصدير

`export_presets.cfg` غير موجود بعد. قبل أول تصدير:

1. `Editor → Manage Export Templates → Download and Install` (Godot 4.7.2).
2. أضف إعداد Windows Desktop، ثم `Project → Export`.

> ملاحظة: قوالب التصدير تُثبَّت على `%APPDATA%\Godot\export_templates` — تأكد من توفر مساحة كافية على القرص `C:`.

---

## وثائق أخرى

- `docs/GDD_v1.0.md` — وثيقة تصميم اللعبة
- `docs/CONTROLS.md` — التحكم الكامل
- `CHANGELOG.md` — سجل التغييرات
- `AGENTS.md` — قواعد الكود الإلزامية
- `FIREBASE_SETUP_AR.md` — إعداد المزامنة السحابية (اختياري)
