# سجل التغييرات — DEUS EX CODE

## [1.0.0-rc1] — اكتمال المراحل 0 إلى 5 (الجاهزية للإطلاق)

### المضاف والمحدّث
- **المرحلة 5 — الأداء والتصدير والإطلاق**:
  - إعداد [export_presets.cfg](export_presets.cfg) لتصدير نسخة Windows Desktop (`x86_64`) مع استبعاد `assets/originals/` (~111 MB) و`tests/` و`tools/` و`docs/` و`addons/` لتقليص الحزمة النهائية.
  - إضافة [tools/build_release_windows.ps1](tools/build_release_windows.ps1) لأتمتة بناء نسخة الإطلاق.
  - إضافة [tests/phase5_perf_and_e2e_test.gd](tests/phase5_perf_and_e2e_test.gd) لاختبار إجهاد معركة حية من **44 وحدة** (ORACLE ضد PROMETHEUS) ومسار اللاعب الكامل من حفظ نظيف.
- **المرحلة 4 — Commander RPG، الدبلوماسية، النهايات الـ 5، وحملة الـ 14 مرحلة**:
  - نظام تطوير القائد بـ 4 مسارات دائمة ([rts_commander_rpg.gd](scripts/core/rts_commander_rpg.gd) و[rts_commander_rpg_panel.gd](ui/hud/rts_commander_rpg_panel.gd)).
  - القرارات السياسية/الأخلاقية وعلاقات الفصائل والنهايات الخمس ([rts_campaign_decisions.gd](scripts/core/rts_campaign_decisions.gd) و[rts_campaign_decision_dialog.gd](ui/hud/rts_campaign_decision_dialog.gd)).
  - إكمال المهام 8–14 عبر [rts_campaign_mission.gd](scripts/quests/rts_campaign_mission.gd) وتطوير خيارات **Skirmish** في [conflict_scenarios_hub.gd](scripts/quests/conflict_scenarios_hub.gd).
  - التزام الواجهة المفتوحة غير الحاجبة للساحة (`Collapsible HUD & Minimap`) في كل المراحل عبر [AGENTS.md](AGENTS.md).
- **المرحلة 3 — استكمال الفصائل الخمسة والذكاء الاستراتيجي والحرب الإلكترونية**:
  - اكتمال أصول **ORACLE (20/20)** و**PROMETHEUS (20/20)** بما يشمل المباني الـ 16 والوحدات/الدرونات/الإسعاف وصور `_back.png` وربطها بالمقدمة وساحات الصراع.
  - قائد الذكاء الاصطناعي العقائدي [rts_commander_ai.gd](scripts/ai/rts_commander_ai.gd) وقدرات الحرب الإلكترونية [rts_cyber_warfare.gd](scripts/managers/rts_cyber_warfare.gd) (`EMP` / `Deep Scan` / `Neural Override`).

---

## [غير مُصدَر] — المقدمة السينمائية

### أضيف
- **`scenes/intro/deus_intro_screen.gd` + `.tscn` — مقدمة احترافية**: 7 لوحات سردية
  (THE PRIME CODE → THE FALL → THE AWAKENING → CYBER-OLYMPICS → FIVE THRONES ×2 → THE CHOICE)،
  تدرّج سماء + هالة مركزية + Vignette + Scanlines، توهّج نبضي على الخط الفاصل،
  ساعة/حالة اتصال حية، وعدّاد `DECRYPTING PRIME CODE` مع شريط تقدّم.
  تُبنى بالكود بالكامل — لا تحتاج أي أصل خارجي.
- **التخطي الفوري**: أي مفتاح / زر ماوس / لمس / زر يد تحكم بعد `0.8s`.
  `ESC` يُطلق `intro_cancelled` ثم يُنهي المقدمة.
- **`RTSCampaignFlow.begin_campaign()` / `show_intro()` / `was_intro_seen()` / `reset_intro_seen()`**
  — بوابة موحّدة للمقدمة.
- **زر `🎬 المقدمة`** في شريط خريطة القطاعات لإعادة المشاهدة.
- **`tools/capture_frame.gd`** — أداة تطوير تلتقط إطارًا حقيقيًا لأي مشهد إلى `user://`
  (فحص بصري دون الحاجة لمراقبة الشاشة يدويًا).
- **`tests/intro_screen_test.gd`** — يتحقّق من المشهد واللوحات السبع وحفظ/مسح العلامة.

### أُصلح
- **`LocalSaveManager` أصبح مصدر الحقيقة لعلامة المقدمة**: أُضيف `intro_seen` إلى ملف الحفظ
  الموحّد مع `was_intro_seen()` / `mark_intro_seen()` / `reset_intro_seen()`، بدلًا من كتابة
  `ProjectSettings` (كان يخلط بين مصدرين للحقيقة).
- **شريط تقدّم المقدمة** كان يبلغ 100% قبل اللوحة الأخيرة (كان يحسب مدة الثبات فقط)؛
  الآن يحسب `fade_in + hold + fade_out` لكل لوحة.
- **تداخل النص مع شعار اللعبة**: كتلة السرد أصبحت `PRESET_FULL_RECT` بمساحات محجوزة
  للشريط العلوي والسفلي، فتتمركز في منتصف الشاشة الفعلي.
- **طبقة Vignette** كانت `ColorRect` أبيض افتراضيًا يحجب النص؛ صارت `TextureRect`
  بتدرّج دائري شفاف فقط.
- **تلميح التخطي** كان يخلط العربية باللاتينية داخل `Label` باتجاه RTL فيقلب ترتيب الكلمات؛
  أصبح عربيًا خالصًا، ووسم اللوحات (لاتيني) أصبح `LAYOUT_DIRECTION_LTR`.

---

## [غير مُصدَر] — إصلاحات

### أضيف
- `README.md` و`docs/CONTROLS.md` — مرجع التشغيل والتحكم.
- `assets/icons/avatar_{architect,ghost,dynamo,spider,scorpion}.svg` — الأيقونات الخمسة
  المشار إليها في `archetypes.json` والتي كانت مفقودة.
- `ui/tactical_dock/tactical_tuning_dock.tscn` — المشهد المفقود الذي يشير إليه زر
  "Tactical Dock" في `match_summary_popup.gd`.
- `RTSEconomyManager.unregister_building()` وعكس التسجيل تلقائيًا عند إزالة أي منشأة
  عبر `RTSBuildingManager._on_building_removed()`.
- `RTSSelectionManager.issue_attack_order()` و`find_enemy_at()` — أمر هجوم صريح بالنقر اليمين.
- **نظام ملاحة A\* جديد**: `scripts/core/rts_navigation_grid.gd` (AStarGrid2D) + تكامل مع
  `RTSIsoMap` (`repath` / `find_path` / `set_cell_blocked` / `rebake`).
- **الملاحة تشمل المباني**: تُسجَّل خلايا كل منشأة كعائق تلقائيًا عند بنائها
  وتُحرَّر عند إخلائها (`RTSBuildingManager._on_building_removed`).
- **اختبارات ملاحة (2)**:
  - `tests/navigation_test.gd` — شبكة حول جدار، حظر/تحرير خلايا، تبسيط المسار.
  - `tests/navigation_integration_test.gd` — وحدة حقيقية على الخريطة الحقيقية
    تصل فعليًا إلى هدف خلف عمود (146 إطارًا).
- **كشف التعليق (Stuck Detection)**: إن بقيت الوحدة بلا تقدّم لمدة `stuck_timeout`
  تُعاد التخطيط فورًا، وبعد محاولتين تفشل الوحدة بأمان في وضع `IDLE` بدل التعليق الأبدي.

### أُصلح
- **الأرقام الخاطئة في HUD المهمة 1**: كان يظهر `⚡ 0/40` بينما القدرة الفعلية 40 بعد
  وضع مركز القيادة. الثابت الآن موثَّق ومتسق مع `setup_initial(0, 420)`.
- **لا يمكن إصدار أوامر للوحدات المعادية**: `RTSSelectionManager.select_units()` ترفض
  أي وحدة `faction_id != "deus"`، وأصبحت الحركة ممنوعة عليها.
- **الاشتباك التلقائي لم يكن يعمل**: `RTSKineticUnit` لم يكن يملك `faction_id`، فكان
  `RTSCombatBrain._find_nearest_enemy()` يبحث في المجموعة الخطأ. أضيف `faction_id`
  + `is_player_owned()` + إضافة المجموعة `faction_<id>` تلقائيًا.
- **تعارض المفاتيح**: `H` كان يفتح دليل التحكم ويمنع أمر Hold في نفس الوقت.
  الآن `H` = Hold فقط، و`F1` = الدليل.
- **تعارض `1..5`**: كانت تُطلق شرائح سريعة عالميًا وتتداخل مع مجموعات الوحدات.
  نُقلت الشرائح إلى `F2..F7`؛ `1..5` الآن مخصّصة للمجموعات في الساحة.
- **البطل لا يتحرك على الهاتف / يد التحكم**: `RTSHeroCommander` كان يقرأ الكيبورد
  مباشرة. أصبح يستخدم `PlayerInputHub.get_move_vector()` و`get_aim_vector()`
  مع ربط `primary_action_triggered` و`quick_slot_triggered`.
- **زر `[E]` كان يُدرج وسط شريط الموارد** في المهمتين 1 و2، مما يدفع بقية الأزرار.
  أُضيف `RTSHeroStageBridge.build_toggle_button()` لبنائه في نهاية الشريط.
- **`RTSBuildingManager.has_building()`** بقيت بجسم فارغ بعد إعادة الترتيب — أُعيد جسمها.
- **`RTSCombatBrain`**: إسقاط الأعداء المحيّدين نهائيًا (`permanent_neutralize_on_zero`)
  من قائمة الأهداف لتفادي التعليق في حالة `ENGAGING` مع هدف لا يمكن إسقاطه.
- **الوحدات تعلق بالأعمدة والمباني**: الحركة كانت مستقيمة مباشرة نحو الهدف.
  الآن `RTSCombatBrain` يطلب مسارًا (`RTSIsoMap.find_path`) ويتبعه نقطةً نقطة،
  ويعيد التخطيط تلقائيًا كل `repath_interval` ثانية.
- **زر `[E]` كان يدخل التحميل المباشر في وضع البناء** دون إلغاء التخطيط — أُضيف إلغاء
  وضع البناء عند تفعيل التحكم المباشر بالبطل.
- **تسريب موارد الصوت عند الخروج** (`ObjectDB instances leaked` + `resources still in use`):
  `RTSAudioDeck` و`Mission02._voice_player` كانا يتركان `AudioStreamWAV` مرجعًا.
  أُضيف `_exit_tree()` يوقف المشغلات ويُفرّغ الـ streams، مع حماية `_headless`
  (لا تشغيل BGM في اختبارات CI).
