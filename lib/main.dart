import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'firebase_options.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/drivers_service.dart';
import 'services/rides_service.dart';

/// معالج رسائل FCM في الخلفية — يجب أن يكون دالة علوية (top-level)
/// لأنها تعمل في Isolate منفصل عندما يكون التطبيق مغلقاً/بالخلفية.
///
/// ملاحظة: الإشعارات الحقيقية أثناء إغلاق التطبيق (push while closed)
/// تتطلب Cloud Function على خطة Blaze ترسل الرسائل أصلاً — خطوة لاحقة.
/// هذا المعالج يجهّز الاستقبال فقط ولا يعرض شيئاً بنفسه (إشعارات
/// FCM من نوع notification تُعرض تلقائياً من النظام).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // نربط Firebase بإعدادات المشروع (firebase_options.dart).
  // إذا فشل الربط لأي سبب، يعمل التطبيق في الوضع التجريبي ببيانات محلية.
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
    // تسجيل معالج رسائل الخلفية لـ FCM (انظر الدالة العلوية أعلاه).
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    // جلسة مجهولة كحالة ما قبل الدخول فقط: بوابة الدخول تعاملها كأنها
    // «غير مسجّل» وتعرض شاشة الترحيب، لكنها تبقي اتصال Firestore ممكناً
    // (قواعد الأمان تطلب مستخدماً) إلى أن يدخل المستخدم بحساب حقيقي.
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signInAnonymously();
    }
  } catch (_) {
    firebaseReady = false;
  }

  runApp(SyriaTaxiApp(firebaseReady: firebaseReady));
}

class SyriaTaxiApp extends StatelessWidget {
  const SyriaTaxiApp({super.key, required this.firebaseReady});

  /// هل Firebase مربوط؟
  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    final driversService = DriversService(firebaseReady: firebaseReady);
    final ridesService = RidesService(firebaseReady: firebaseReady);
    final authService = AuthService(firebaseReady: firebaseReady);

    return MaterialApp(
      title: 'Syria Taxi',
      debugShowCheckedModeBanner: false,
      // العربية أولاً، والاتجاه من اليمين لليسار.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.amber),
        useMaterial3: true,
      ),
      home: AuthGate(
        firebaseReady: firebaseReady,
        driversService: driversService,
        ridesService: ridesService,
        authService: authService,
      ),
    );
  }
}
