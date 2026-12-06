# ربط المشروع بـ Firebase — Setup

التطبيق يعمل الآن في **الوضع التجريبي** (بيانات محلية) لأن مشروع Firebase
الحقيقي لم يُربط بعد. اتبع الخطوات التالية لربطه.

The app currently runs in **demo mode** (local sample data) because the real
Firebase project is not connected yet. Follow these steps to connect it.

---

## ١) إنشاء مشروع Firebase / Create the Firebase project

1. افتح [Firebase Console](https://console.firebase.google.com) وسجّل الدخول
   بحساب Google الأساسي (muradhaco).
2. أنشئ مشروعاً جديداً باسم مثلاً `syria-taxi`.
3. من إعدادات المشروع فعّل:
   - **Authentication** ← تسجيل الدخول برقم الهاتف (Phone)
   - **Firestore Database** ← إنشاء قاعدة بيانات
   - **Cloud Messaging** للإشعارات (يعمل تلقائياً مع المشروع)

## ٢) ربط المشروع بالتطبيق / Connect the app

من داخل مجلد المشروع:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

اختر المشروع الذي أنشأته و المنصّات Android + iOS.
هذا الأمر يولّد `lib/firebase_options.dart` وملفات الإعداد للنظامين،
وبعدها يعمل التطبيق بالبيانات الحقيقية بدل الوضع التجريبي.
بعد الربط عدّل `lib/main.dart` ليمرّر `DefaultFirebaseOptions.currentPlatform`
إلى `Firebase.initializeApp`.

ثم انشر قواعد الأمان:

```bash
firebase deploy --only firestore:rules
```

## ٣) مفاتيح خرائط Google / Google Maps API keys

1. افتح **Google Cloud Console** على
   [console.cloud.google.com](https://console.cloud.google.com)
   واختر نفس مشروع Firebase (انظر القسم التالي — هو نفس المشروع).
2. من **APIs & Services ← Library** فعّل:
   - **Maps SDK for Android**
   - **Maps SDK for iOS**
3. من **APIs & Services ← Credentials** أنشئ مفتاح API وقيّده بتلك الـ APIs
   وبتطبيق Android (بصمة SHA-1) و iOS (Bundle ID: `com.hacco.syriaTaxi`).
4. ضع المفتاح في:
   - Android: `android/app/src/main/AndroidManifest.xml`
     مكان `MAPS_API_KEY_PLACEHOLDER`
   - iOS: في `ios/Runner/AppDelegate.swift` عبر `GMSServices.provideAPIKey(...)`

---

## لوحات التحكم — ثلاث طبقات / The three control surfaces

### أ) Firebase Console — لوحة تحكم التطبيق
[console.firebase.google.com](https://console.firebase.google.com)
لوحة جاهزة بدون أي كود: إدارة مستخدمي تسجيل الدخول (Auth)، تصفّح وتعديل
بيانات Firestore (السائقون والطلبات)، إرسال إشعارات FCM، وإعدادات التطبيق.
تعمل على نفس المشروع فور ربطه بـ `flutterfire configure`.

### ب) Google Cloud Console — لوحة تحكم المشروع السحابي
[console.cloud.google.com](https://console.cloud.google.com)
**مشروع Firebase هو نفسه مشروع Google Cloud**: عندما تنشئ مشروع Firebase
يظهر تلقائياً في Google Cloud Console بنفس الاسم والمعرّف. من هناك تتحكم بـ:
تفعيل الـ APIs (مثل Maps SDK)، مفاتيح API وقيودها، الفوترة (Billing)،
الحصص والحدود (Quotas)، وأذونات فريق العمل (IAM).

### ج) شاشة المشرف داخل التطبيق — العمل اليومي
من شاشة اختيار الدور اختر **المشرف**: ترى السائقين بانتظار الموافقة
وتوافق عليهم أو ترفضهم بضغطة زر، مع عدّادات السائقين وطلبات الرحلات.
هذه للعمل اليومي، بينما اللوحتان أعلاه للإعدادات والتحكم العميق.
(حماية شاشة المشرف بتسجيل الدخول تأتي مع ربط Firebase Auth وإضافة
معرّف المشرف إلى مجموعة `admins` في Firestore.)

---

## الإشعارات / Notifications (FCM)

ما هو جاهز في الكود الآن:

- عند أول تسجيل دخول حقيقي يُطلب إذن الإشعارات، ويُجلب رمز FCM،
  ويُحفظ في وثيقة المستخدم `users/{uid}` تحت حقل `fcmToken`.
- معالج رسائل الخلفية مسجّل في `main.dart`
  (`firebaseMessagingBackgroundHandler`).
- تنبيهات داخل التطبيق أثناء فتحه: السائق يُنبَّه عند وصول طلب جديد،
  والراكب يُنبَّه عند قبول رحلته / بدئها / اكتمالها (SnackBar).

**ما ليس جاهزاً بعد (خطوة لاحقة متعمّدة):** الإشعارات الحقيقية أثناء
إغلاق التطبيق (push while app closed) تتطلب **Cloud Function** تراقب
إنشاء/تغيّر وثائق `ride_requests` في Firestore وترسل رسائل FCM إلى
رموز المستخدمين — ونشر Cloud Functions يتطلب خطة **Blaze**
(فوترة مفعّلة). لم يُحاول أي نشر هنا.

---

## بناء نسخة APK للتجربة / Build a test APK

```bash
flutter build apk --debug
```

الملف الناتج: `build/app/outputs/flutter-apk/app-debug.apk`
