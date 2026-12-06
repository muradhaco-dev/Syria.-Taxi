import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

// ===========================================================================
// أدوات خالصة (pure) — قابلة للاختبار بدون Firebase.
// ===========================================================================

/// دور المستخدم داخل التطبيق.
enum UserRole {
  passenger('passenger'),
  driver('driver');

  const UserRole(this.firestoreValue);

  /// القيمة كما تُحفظ في حقل `role` بوثيقة users/{uid}.
  final String firestoreValue;

  static UserRole? fromFirestore(Object? value) {
    for (final role in UserRole.values) {
      if (role.firestoreValue == value) return role;
    }
    return null;
  }
}

/// أين يجب أن يذهب المستخدم بعد فحص حالة الدخول؟
enum AuthRoute {
  /// لا يوجد مستخدم حقيقي (أو الجلسة مجهولة فقط) — شاشة الترحيب.
  welcome,

  /// مستخدم حقيقي بدون دور محفوظ — اسأله عن دوره مرة واحدة.
  chooseRole,

  passengerHome,
  driverHome,
  adminHome,
}

/// قرار التوجيه بعد الإقلاع / بعد تسجيل الدخول.
///
/// الأولوية: المشرف أولاً، ثم الدور المحفوظ، ثم سؤال الدور.
AuthRoute decideRoute({
  required bool hasRealUser,
  required UserRole? savedRole,
  required bool isAdmin,
}) {
  if (!hasRealUser) return AuthRoute.welcome;
  if (isAdmin) return AuthRoute.adminHome;
  if (savedRole == null) return AuthRoute.chooseRole;
  return savedRole == UserRole.driver
      ? AuthRoute.driverHome
      : AuthRoute.passengerHome;
}

/// هل المستخدم الحالي «حقيقي»؟ الجلسة المجهولة (anonymous) حالة ما قبل
/// الدخول فقط ولا تُعدّ تسجيل دخول.
bool isRealUser(User? user) => user != null && !user.isAnonymous;

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

bool isValidEmail(String email) => _emailPattern.hasMatch(email.trim());

/// كلمة المرور: ٦ أحرف على الأقل (حدّ Firebase الأدنى).
bool isValidPassword(String password) => password.length >= 6;

/// تطبيع رقم الهاتف السوري إلى صيغة دولية (+963...).
///
/// يقبل: 09xxxxxxxx أو 9xxxxxxxx أو 9639xxxxxxxx أو +9639xxxxxxxx.
/// أي صيغة دولية أخرى تبدأ بـ + تبقى كما هي.
String normalizePhone(String raw) {
  var phone = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  if (phone.startsWith('00')) phone = '+${phone.substring(2)}';
  if (phone.startsWith('+')) return phone;
  if (phone.startsWith('963')) return '+$phone';
  if (phone.startsWith('0')) return '+963${phone.substring(1)}';
  if (phone.startsWith('9')) return '+963$phone';
  return phone;
}

/// رقم هاتف صالح بعد التطبيع: + ثم ١٠–١٥ رقماً.
bool isValidPhone(String raw) {
  final phone = normalizePhone(raw);
  return RegExp(r'^\+\d{10,15}$').hasMatch(phone);
}

/// رسالة خطأ عربية مفهومة لأكواد أخطاء Firebase Auth الشائعة.
String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    switch (error.code) {
      case 'invalid-email':
        return 'البريد الإلكتروني غير صحيح.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'بيانات الدخول غير صحيحة. تأكد من البريد وكلمة المرور.';
      case 'email-already-in-use':
        return 'هذا البريد مسجّل من قبل. جرّب تسجيل الدخول بدلاً من إنشاء حساب.';
      case 'weak-password':
        return 'كلمة المرور ضعيفة. اختر ٦ أحرف على الأقل.';
      case 'invalid-phone-number':
        return 'رقم الهاتف غير صحيح. تأكد من الرقم وحاول مجدداً.';
      case 'invalid-verification-code':
        return 'رمز التحقق غير صحيح. أعد إدخال الرمز الذي وصلك.';
      case 'code-expired':
      case 'session-expired':
        return 'انتهت صلاحية رمز التحقق. اطلب رمزاً جديداً.';
      case 'too-many-requests':
        return 'محاولات كثيرة. انتظر قليلاً ثم حاول مجدداً.';
      case 'network-request-failed':
        return 'مشكلة في الاتصال بالإنترنت. تحقق من اتصالك وحاول مجدداً.';
      case 'operation-not-allowed':
        return 'طريقة الدخول هذه غير مفعّلة بعد في المشروع.';
    }
  }
  return 'حدث خطأ غير متوقع. حاول مجدداً.';
}

// ===========================================================================
// خدمة المصادقة — تغلّف FirebaseAuth + وثائق users/admins في Firestore.
// ===========================================================================

class AuthService {
  AuthService({required this.firebaseReady});

  /// هل Firebase مربوط؟ في الوضع التجريبي لا تُلمس أي واجهات Firebase.
  final bool firebaseReady;

  static const String usersCollection = 'users';
  static const String adminsCollection = 'admins';

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _db => FirebaseFirestore.instance;

  User? get currentUser => firebaseReady ? _auth.currentUser : null;

  /// هل يوجد مستخدم حقيقي (غير مجهول) مسجّل حالياً؟
  bool get hasRealUser => isRealUser(currentUser);

  // --- البريد وكلمة المرور -------------------------------------------------

  Future<UserCredential> signUpWithEmail(String email, String password) {
    return _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<UserCredential> signInWithEmail(String email, String password) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // --- الهاتف (SMS) --------------------------------------------------------

  /// يطلب إرسال رمز SMS. النتائج تصل عبر المردودات (callbacks) لأن
  /// Firebase قد يتحقق تلقائياً على بعض أجهزة Android.
  Future<void> verifyPhone({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
    required void Function(UserCredential credential) onAutoVerified,
    required void Function(FirebaseAuthException error) onFailed,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: normalizePhone(phoneNumber),
      verificationCompleted: (credential) async {
        try {
          onAutoVerified(await _auth.signInWithCredential(credential));
        } on FirebaseAuthException catch (e) {
          onFailed(e);
        }
      },
      verificationFailed: onFailed,
      codeSent: (verificationId, _) => onCodeSent(verificationId),
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  Future<UserCredential> confirmPhoneCode(
    String verificationId,
    String smsCode,
  ) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
    return _auth.signInWithCredential(credential);
  }

  // --- Google ---------------------------------------------------------------

  /// الدخول بحساب Google عبر حزمة google_sign_in ثم بيانات اعتماد Firebase.
  ///
  /// ملاحظة: يكتمل تفعيل هذه الطريقة داخل التطبيق بعد إضافة بصمة SHA-1
  /// الخاصة بالتطبيق في Firebase Console (Project Settings > Your apps)؛
  /// الكود هنا جاهز بالكامل وينقصه ذلك الإعداد فقط.
  /// يعيد null إذا ألغى المستخدم اختيار الحساب.
  Future<UserCredential?> signInWithGoogle() async {
    final googleSignIn = GoogleSignIn.instance;
    await googleSignIn.initialize();
    final account = await googleSignIn.authenticate();
    final idToken = account.authentication.idToken;
    String? accessToken;
    try {
      final authorization = await account.authorizationClient.authorizeScopes([
        'email',
        'profile',
      ]);
      accessToken = authorization.accessToken;
    } catch (_) {
      // رمز الوصول اختياري عند توفر idToken.
    }
    final credential = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: accessToken,
    );
    return _auth.signInWithCredential(credential);
  }

  // --- وثيقة المستخدم والدور ------------------------------------------------

  /// يحفظ دور المستخدم في users/{uid} مع بيانات الاتصال المتوفرة.
  /// [isNewAccount] يضبط `createdAt` عند إنشاء الحساب فقط.
  Future<void> saveUserProfile(
    User user, {
    required UserRole role,
    required bool isNewAccount,
  }) async {
    final data = <String, Object?>{
      'role': role.firestoreValue,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (isNewAccount) {
      data['createdAt'] = FieldValue.serverTimestamp();
    }
    if (user.email != null) data['email'] = user.email;
    if (user.phoneNumber != null) data['phone'] = user.phoneNumber;
    await _db
        .collection(usersCollection)
        .doc(user.uid)
        .set(data, SetOptions(merge: true));
  }

  /// الدور المحفوظ للمستخدم، أو null إذا لا توجد وثيقة/دور بعد.
  Future<UserRole?> fetchUserRole(String uid) async {
    final doc = await _db.collection(usersCollection).doc(uid).get();
    if (!doc.exists) return null;
    return UserRole.fromFirestore(doc.data()?['role']);
  }

  /// هل المستخدم مشرف؟ (وثيقة admins/{uid}) — يفشل بصمت ويعيد false.
  Future<bool> isAdmin(String uid) async {
    try {
      final doc = await _db.collection(adminsCollection).doc(uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOut() async {
    if (!firebaseReady) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // ليست هناك جلسة Google دائماً — تجاهل.
    }
    await _auth.signOut();
  }
}
