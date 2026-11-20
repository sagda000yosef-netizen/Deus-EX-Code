# دليل ربط لعبة Deus Ex Code بمنصة Firebase

> **حالة المشروع الحالية:** تم إنشاء مشروع Firebase فعلي (`deus-ex-code-cr86`) وتفعيل **Authentication** (`Anonymous` و`Email/Password`) وتفعيل **Cloud Firestore** (`(default)` في `eur3`) ونشر قواعد الأمان (`firestore.rules`) والفهارس (`firestore.indexes.json`) وكتابة مفاتيح الربط في `firebase_config.json`. يمكنك تشغيل اللعبة والاتصال فوراً!
> أما **Realtime Database** فلم يتم تفعيله على السحابة بعد (اختياري — فعّله من Console أو عبر `npx -y firebase-tools@latest init database` إذا احتجت مزامنة RTDB، ثم انشر قواعد `database.rules.json`). (الخطوات أدناه مرجعية).

تم دمج مدير Firebase مدمج بالكامل داخل المشروع عبر نظام **Autoload** باسم `FirebaseManager` (`firebase_manager.gd`) وربطه بمدير اللعبة (`game_manager.gd`) لدعم:
- المصادقة (تسجيل الدخول المجهول Anonymous أو بالبريد الإلكتروني وكلمة المرور).
- حفظ واسترجاع حالة اللاعب والوحدات والموارد في **Cloud Firestore** مع نسخة احتياطية محلية (`user://local_save_backup.json`).
- لوحة المتصدرين (**Leaderboards**) عبر Firestore.
- المزامنة اللحظية (**Realtime Database**) للغرف والمباريات.

---

## 1. إنشاء مشروع Firebase جديد
1. افتح [Firebase Console](https://console.firebase.google.com) وسجّل الدخول بحساب Google.
2. اضغط **Create a project** (أو **Add project**).
3. أدخل اسم المشروع (مثلاً: `deus-ex-code`) وأكمل الخطوات حتى يتم إنشاء المشروع.
4. من الصفحة الرئيسية للمشروع، اضغط على أيقونة **Web** (`</>`) لإضافة تطبيق ويب (نحتاج منها مفاتيح الربط لـ REST API).
5. أدخل اسماً للتطبيق واضغط **Register app**، ثم احتفظ بقيم `apiKey` و `projectId` (و `databaseURL` إذا فعّلت Realtime Database).

---

## 2. تفعيل Authentication (المصادقة)
1. من القائمة الجانبية في Firebase Console، اختر **Build → Authentication**.
2. اضغط **Get started**.
3. من تبويب **Sign-in method** فعّل:
   - **Anonymous** (الدخول المجهول — يبدأ اللاعب فوراً بدون تسجيل يدوي، وهو ما يستخدمه زر `Cloud Login` افتراضياً).
   - **Email/Password** (اختياري — إذا أردت حسابات دائمة للاعبين).

---

## 3. إنشاء Cloud Firestore وتطبيق قواعد الأمان
1. من القائمة الجانبية اختر **Build → Firestore Database**.
2. اضغط **Create database** واختر الموقع الجغرافي الأقرب (Location)، ثم اختر **Start in production mode**.
3. بعد إنشاء القاعدة، افتح تبويب **Rules** والصق محتوى الملف `firestore.rules` الموجود في المشروع:
   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /players/{userId} {
         allow read, write: if request.auth != null && request.auth.uid == userId;
       }
       match /leaderboard/{userId} {
         allow read: if true;
         allow write: if request.auth != null && request.auth.uid == userId;
       }
       match /matches/{matchId} {
         allow read, write: if request.auth != null;
       }
     }
   }
   ```
4. اضغط **Publish**.

---

## 4. (اختياري) إنشاء Realtime Database وتطبيق قواعد الأمان
إذا أردت إضافة لعب جماعي لحظي أو مزامنة حالة الغرف:
1. من القائمة الجانبية اختر **Build → Realtime Database** ثم اضغط **Create Database**.
2. انسخ رابط القاعدة الظاهر في الأعلى (مثل: `https://your-project-id-default-rtdb.firebaseio.com`).
3. افتح تبويب **Rules** والصق محتوى الملف `database.rules.json` الموجود في المشروع ثم اضغط **Publish**.

---

## 5. إعداد مفاتيح الربط داخل مشروع Godot
افتح الملف `firebase_config.json` في مجلد المشروع (مُستبعد من Git عبر `.gitignore`) واستبدل القيم بمفاتيح مشروعك:

```json
{
  "api_key": "YOUR_FIREBASE_WEB_API_KEY",
  "project_id": "YOUR_FIREBASE_PROJECT_ID",
  "database_url": "https://YOUR_FIREBASE_PROJECT_ID-default-rtdb.firebaseio.com"
}
```

> **ملاحظة:** يحتوي المشروع أيضاً على الملف `firebase_config.example.json` كمرجع للبنية المطلوبة. وإذا لم تُدخل المفاتيح بعد، سيعمل الحفظ والتحميل تلقائياً على نسخة احتياطية محلية (`user://local_save_backup.json`) دون أي أخطاء.

---

## 6. أمثلة برمجية لاستخدام `FirebaseManager` من أي سكريبت

### أ) المصادقة (Authentication)
```gdscript
func _ready() -> void:
	FirebaseManager.auth_succeeded.connect(_on_auth_ok)
	FirebaseManager.auth_failed.connect(_on_auth_err)

	# دخول مجهول سريع أو استعادة الجلسة المحفوظة
	FirebaseManager.restore_or_sign_in_anonymously()

	# أو تسجيل دخول بالبريد وكلمة المرور:
	# FirebaseManager.sign_in_email("player@example.com", "strong_password")
	# FirebaseManager.sign_up_email("player@example.com", "strong_password")

func _on_auth_ok(user_data: Dictionary) -> void:
	print("تم الاتصال! UID = ", user_data["user_id"])

func _on_auth_err(error_message: String) -> void:
	push_warning("فشل تسجيل الدخول: " + error_message)
```

### ب) حفظ وقراءة المستندات في Firestore
```gdscript
# حفظ بيانات اللاعب الخاصة
FirebaseManager.save_player_state({
	"resources": 750,
	"level": 3,
})

# تحميل بيانات اللاعب الخاصة
FirebaseManager.player_state_loaded.connect(func(data: Dictionary) -> void:
	print("الموارد المحفوظة: ", data.get("resources", 0))
)
FirebaseManager.load_player_state()

# حفظ أو قراءة أي مستند مخصص في مجموعة
FirebaseManager.save_document("matches", "match_101", {"status": "waiting", "host": FirebaseManager.user_id})
FirebaseManager.load_document("matches", "match_101")
```

### ج) لوحة المتصدرين (Leaderboards)
```gdscript
FirebaseManager.leaderboard_loaded.connect(func(entries: Array) -> void:
	for entry in entries:
		print(entry.get("player_name"), ": ", entry.get("score"))
)

FirebaseManager.submit_score("Commander", 1500, {"wins": 4})
FirebaseManager.fetch_leaderboard(10)
```

### د) وكلاء الحلبة السحابية (`FirebaseBridge` / `cloud_agents`)
```gdscript
FirebaseBridge.agent_uploaded.connect(func(success: bool) -> void:
	print("تم رفع الوكيل الذكي: ", success)
)
FirebaseBridge.opponent_agent_fetched.connect(func(agent_config: Dictionary) -> void:
	print("إعدادات المنافس: ", agent_config)
)

# رفع وكيل اللاعب إلى السحابة
FirebaseBridge.upload_player_agent(FirebaseManager.user_id, {
	"id": "architect",
	"name": "Player Bot",
	"aggression": 0.75,
})

# جلب وكيل منافس من السحابة
FirebaseBridge.fetch_opponent_agent("opponent_player_id")
```

### هـ) Realtime Database (المزامنة اللحظية)
```gdscript
FirebaseManager.rtdb_data_received.connect(func(path: String, data: Variant) -> void:
	print("بيانات من ", path, ": ", data)
)

FirebaseManager.rtdb_write("matches/room_1/host", {"uid": FirebaseManager.user_id, "ready": true})
FirebaseManager.rtdb_update("status/" + FirebaseManager.user_id, {"online": true})
FirebaseManager.rtdb_read("matches/room_1")
```
