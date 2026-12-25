# DEUS EX CODE

> The Code Decides... and You Choose.
> استراتيجية إيزومترية في الزمن الحقيقي + RPG خيال علمي — Godot 4.8 / GDScript.

---

## التشغيل السريع

```powershell
# 1) افتح المحرر على المشروع
E:\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe --path "e:\Godot_Projects\art\deus-ex-code" --editor

# 2) أو شغّل المشهد الرئيسي مباشرة
E:\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe --path "e:\Godot_Projects\art\deus-ex-code"
```

المشهد الرئيسي: `res://scenes/main_menu/deus_main_menu.tscn` (القائمة الرئيسية ← المقدمة السينمائية ← خريطة القطاعات `res://scenes/campaign/sector_map_screen.tscn` والمهام 1–7)

### التحقق بدون واجهة (CI / فحص سريع)

```powershell
# تشغيل المشهد الرئيسي 200 إطار والبحث عن أخطاء
E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --quit-after 200

# تشغيل اختبار منفرد
E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --script "res://tests/audio_system_test.gd"
```

---

## بنية المشروع

| المسار | المحتوى |
|---|---|
| `scenes/battlefield/` | مشاهد المراحل (Mission 01–05، GAIA، Hub، Conflict Scenarios) |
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
.\tools\run_all_tests.ps1
```

### التقاط إطار حقيقي للنافذة (فحص بصري)

```powershell
& E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 `
  --script res://tools/capture_frame.gd `
  -- --scene=res://scenes/intro/deus_intro_screen.tscn --after=5 --out=intro.png
# الصورة تُكتب إلى user:// ثم: %APPDATA%\Godot\app_userdata\Deus Ex Code\intro.png
```

---

## التصدير

إعداد التصدير [export_presets.cfg](export_presets.cfg) جاهز لنسخة **Windows Desktop (`x86_64`)** مع أيقونة `assets/icons/deus_app.ico` واستبعاد أصول التطوير (`assets/originals/*`, `tests/*`, `tools/*`, `docs/*`, `addons/*`). قبل أول تصدير:

1. تأكد من تنزيل قوالب التصدير الفعلية لنسخة `4.8.stable` عبر: `Editor → Manage Export Templates → Download and Install` (يجب أن يحتوي `%APPDATA%\Godot\export_templates\4.8.stable` على ملفات القوالب وليس مجلدًا فارغًا).
2. شغّل أتمتة التصدير:
   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1
   ```
   أو للتجربة والنشر عبر GitHub CLI (`gh`):
   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\publish_release_gh.ps1 -DryRun
   ```

---

## أدوات المطور المدمجة (`tools/`)

| الأداة | الدور | مثال تشغيل |
|---|---|---|
| `tools/optimize_audio_ffmpeg.py` | فحص الصوتيات عبر `ffprobe` وتحويل المسارات الطويلة إلى `.ogg` وإنتاج فيديو/GIF بالـ `ffmpeg` | `python tools/optimize_audio_ffmpeg.py audit` |
| `tools/build_icons_and_audit_assets.py` | توليد `assets/icons/deus_app.ico` بـ ImageMagick وفحص أبعاد الصور (>1024px) والشفافية | `python tools/build_icons_and_audit_assets.py audit` |
| `tools/publish_release_gh.ps1` | تشغيل الاختبارات، بناء نسخة Windows، ضغطها ورفعها إلى GitHub Releases عبر `gh` | `powershell -ExecutionPolicy Bypass -File tools\publish_release_gh.ps1 -DryRun` |
| `tools/android_helper.ps1` | فحص Android SDK/NDK و`adb` و`keytool` وإنشاء `keystore` ومتابعة `logcat` | `powershell -ExecutionPolicy Bypass -File tools\android_helper.ps1 -Action check` |
| `tools/ollama_offline_helper.py` | مساعد محلي غير متصل (`qwen2.5-coder:3b`) لمراجعة JSON وصياغة Flashpoints (لا يُشغَّل مع Godot/Blender) | `python tools/ollama_offline_helper.py check` |
| `tools/blender_bridge.py` | جسر Blender 5.3 لتصدير السبراتات الإيزومترية وخرائط Normal/Emissive | `python tools/blender_bridge.py check` |

---

## وثائق أخرى

- `docs/GDD_v1.0.md` — وثيقة تصميم اللعبة
- `docs/CONTROLS.md` — التحكم الكامل
- `CHANGELOG.md` — سجل التغييرات
- `AGENTS.md` — قواعد الكود الإلزامية
- `FIREBASE_SETUP_AR.md` — إعداد المزامنة السحابية (اختياري)
