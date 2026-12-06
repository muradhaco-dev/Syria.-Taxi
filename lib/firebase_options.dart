// إعدادات Firebase لمشروع Syria Taxi (syria-taxi-8b380).
// قيم Android مأخوذة من google-services.json الرسمي للمشروع (2026-12-06).
// تطبيق iOS تسجّل بالمشروع 2026-12-06 (bundle: com.hacco.syriaTaxi،
// appId: 1:413589658342:ios:8ec9973d0ab845156ff927) — لسا ناقص مفتاح API
// تبع iOS من ملف GoogleService-Info.plist لإضافة خيار ios هون.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('الويب غير مُعدّ بعد لهذا المشروع.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'إعدادات iOS لسا ما اكتملت بالكود — ناقص مفتاح API من GoogleService-Info.plist.',
        );
      default:
        throw UnsupportedError('هذه المنصة غير مدعومة.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyD_ly3Dn6iaOHFGctia8Mg_aIFOSGBk6-c',
    appId: '1:413589658342:android:aaa4b42fd9fb6cef6ff927',
    messagingSenderId: '413589658342',
    projectId: 'syria-taxi-8b380',
    authDomain: 'syria-taxi-8b380.firebaseapp.com',
    storageBucket: 'syria-taxi-8b380.firebasestorage.app',
  );
}
