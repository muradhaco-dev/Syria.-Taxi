import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/ride_request.dart';

// ===========================================================================
// أدوات خالصة (pure) — قابلة للاختبار بدون Firebase.
// ===========================================================================

/// معرّفات الطلبات المعلّقة الجديدة: الموجودة في [currentIds] وغير الموجودة
/// في [previousIds]. تُستخدم في شاشة السائق لتنبيهه عند وصول طلب جديد
/// بينما الشاشة مفتوحة.
Set<String> newPendingRideIds(
  Set<String> previousIds,
  Iterable<String> currentIds,
) {
  return currentIds.where((id) => !previousIds.contains(id)).toSet();
}

/// هل تستحق حالة الرحلة [status] تنبيهاً داخل التطبيق للراكب؟
/// ننبّه عند القبول وبدء الرحلة واكتمالها فقط.
bool isNotifiableRideStatus(RideStatus status) {
  return status == RideStatus.accepted ||
      status == RideStatus.inProgress ||
      status == RideStatus.completed;
}

/// هل تغيّرت الحالة من [previous] إلى [next] بما يستحق تنبيه الراكب؟
/// (تغيّر فعلي + حالة جديدة قابلة للتنبيه + ليست أول قراءة.)
bool shouldNotifyRideStatusChange(RideStatus? previous, RideStatus next) {
  if (previous == null || previous == next) return false;
  return isNotifiableRideStatus(next);
}

/// نص تنبيه الراكب عند تغيّر حالة رحلته.
String rideStatusNotificationText(RideStatus status) {
  switch (status) {
    case RideStatus.accepted:
      return 'قُبل طلبك — السائق قادم إليك 🚕';
    case RideStatus.inProgress:
      return 'بدأت رحلتك — رحلة سعيدة!';
    case RideStatus.completed:
      return 'اكتملت رحلتك — شكراً لاستخدامك سوريا تاكسي';
    case RideStatus.pending:
      return 'طلبك بانتظار قبول السائق';
    case RideStatus.driverArriving:
      return 'السائق في الطريق إليك';
    case RideStatus.arrived:
      return 'وصل السائق';
    case RideStatus.cancelled:
      return 'أُلغي طلبك';
  }
}

// ===========================================================================
// خدمة الإشعارات — FCM token + إذن الإشعارات.
//
// ملاحظة مهمة: هذه الخدمة تجهّز البنية التحتية (الإذن + حفظ الرمز)،
// والتنبيهات داخل التطبيق أثناء فتحه تتم محلياً من الشاشات.
// أما الإشعارات الحقيقية أثناء إغلاق التطبيق (push while app closed)
// فتتطلب Cloud Function تراقب Firestore وترسل عبر FCM — وهذا يحتاج
// خطة Blaze، وهو خطوة لاحقة متعمّدة (لا نشر هنا).
// ===========================================================================

class NotificationService {
  NotificationService({required this.firebaseReady});

  /// هل Firebase مربوط؟ في الوضع التجريبي كل العمليات no-op نظيفة.
  final bool firebaseReady;

  static const String usersCollection = 'users';
  static const String fcmTokenField = 'fcmToken';

  bool _registered = false;

  /// يطلب إذن الإشعارات (عند أول تسجيل دخول حقيقي)، يجلب رمز FCM،
  /// ويحفظه في وثيقة المستخدم users/{uid} تحت حقل `fcmToken` (merge).
  /// يتابع أيضاً تحديثات الرمز ويحدّث الوثيقة. آمن للاستدعاء المتكرر:
  /// يعمل مرة واحدة فقط في كل تشغيل، ويفشل بصمت عند أي خطأ.
  Future<void> registerTokenForCurrentUser() async {
    if (!firebaseReady || _registered) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) return;
    _registered = true;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      final token = await messaging.getToken();
      if (token != null) {
        await _saveToken(user.uid, token);
      }
      messaging.onTokenRefresh.listen((newToken) {
        _saveToken(user.uid, newToken);
      });
    } catch (_) {
      // الإشعارات تحسين تجميلي — لا نعطّل التطبيق إذا فشلت.
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection(usersCollection).doc(uid).set(
        {fcmTokenField: token},
        SetOptions(merge: true),
      );
    } catch (_) {
      // تجاهل — سيُعاد الحفظ عند تحديث الرمز أو الدخول التالي.
    }
  }
}
