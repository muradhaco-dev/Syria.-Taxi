import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/drivers_service.dart';
import '../services/notification_service.dart';
import '../services/rides_service.dart';
import 'admin_home.dart';
import 'auth_flow_screen.dart';
import 'driver_home.dart';
import 'passenger_home.dart';
import 'role_selection.dart';

/// يبني الشاشة الرئيسية المناسبة لمسار توجيه معيّن.
Widget homeForRoute(
  AuthRoute route, {
  required DriversService driversService,
  required RidesService ridesService,
  required AuthService authService,
}) {
  switch (route) {
    case AuthRoute.passengerHome:
      return PassengerHomeScreen(
        driversService: driversService,
        ridesService: ridesService,
        authService: authService,
      );
    case AuthRoute.driverHome:
      return DriverHomeScreen(
        driversService: driversService,
        ridesService: ridesService,
        authService: authService,
      );
    case AuthRoute.adminHome:
      return AdminHomeScreen(
        driversService: driversService,
        ridesService: ridesService,
        authService: authService,
      );
    case AuthRoute.welcome:
    case AuthRoute.chooseRole:
      // تُعالج هاتان الحالتان في بوابة الدخول نفسها، ولا تصلا إلى هنا عادة.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

/// التوجيه الموحّد بعد أي دخول ناجح (أو عند الإقلاع بجلسة قائمة):
/// مشرف؟ → شاشة المشرف. دور محفوظ؟ → شاشته. لا دور؟ → سؤال الدور مرة واحدة.
Future<void> routeAfterAuth(
  BuildContext context, {
  required AuthService authService,
  required DriversService driversService,
  required RidesService ridesService,
  UserRole? knownRole,
}) async {
  final user = authService.currentUser;
  if (!isRealUser(user)) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => WelcomeScreen(
          authService: authService,
          driversService: driversService,
          ridesService: ridesService,
        ),
      ),
      (_) => false,
    );
    return;
  }
  final uid = user!.uid;
  // أول توجيه بعد دخول حقيقي: اطلب إذن الإشعارات واحفظ رمز FCM في
  // users/{uid} (حقل fcmToken). لا ننتظر اكتماله حتى لا يتعطل التوجيه،
  // وفي الوضع التجريبي تكون الخدمة no-op.
  unawaited(
    NotificationService(firebaseReady: authService.firebaseReady)
        .registerTokenForCurrentUser(),
  );
  final isAdmin = await authService.isAdmin(uid);
  final role = knownRole ?? await authService.fetchUserRole(uid);
  if (!context.mounted) return;
  final route = decideRoute(
    hasRealUser: true,
    savedRole: role,
    isAdmin: isAdmin,
  );
  if (route == AuthRoute.chooseRole) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => ChooseRoleScreen(
          authService: authService,
          driversService: driversService,
          ridesService: ridesService,
        ),
      ),
      (_) => false,
    );
    return;
  }
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => homeForRoute(
        route,
        driversService: driversService,
        ridesService: ridesService,
        authService: authService,
      ),
    ),
    (_) => false,
  );
}

/// شاشة سؤال الدور — تظهر مرة واحدة لمستخدم حقيقي لا دور محفوظ له
/// (مثلاً دخل بطريقة جديدة قبل أن يُحفظ دوره).
class ChooseRoleScreen extends StatefulWidget {
  const ChooseRoleScreen({
    super.key,
    required this.authService,
    required this.driversService,
    required this.ridesService,
  });

  final AuthService authService;
  final DriversService driversService;
  final RidesService ridesService;

  @override
  State<ChooseRoleScreen> createState() => _ChooseRoleScreenState();
}

class _ChooseRoleScreenState extends State<ChooseRoleScreen> {
  bool _saving = false;

  Future<void> _choose(UserRole role) async {
    final user = widget.authService.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await widget.authService.saveUserProfile(
        user,
        role: role,
        isNewAccount: false,
      );
      if (!mounted) return;
      await routeAfterAuth(
        context,
        authService: widget.authService,
        driversService: widget.driversService,
        ridesService: widget.ridesService,
        knownRole: role,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(authErrorMessage(e))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('اختر دورك')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'كيف تريد استخدام التطبيق؟',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Card(
              elevation: 2,
              child: ListTile(
                leading: const Icon(Icons.person, size: 36),
                title: const Text('أنا راكب', style: TextStyle(fontSize: 18)),
                subtitle: const Text('أبحث عن أقرب تاكسي متاح'),
                trailing: const Icon(Icons.arrow_back_ios),
                enabled: !_saving,
                onTap: () => _choose(UserRole.passenger),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              elevation: 2,
              child: ListTile(
                leading: const Icon(Icons.local_taxi, size: 36),
                title: const Text(
                  'أنا سائق تاكسي',
                  style: TextStyle(fontSize: 18),
                ),
                subtitle: const Text('أسجل سيارتي وأستقبل الطلبات'),
                trailing: const Icon(Icons.arrow_back_ios),
                enabled: !_saving,
                onTap: () => _choose(UserRole.driver),
              ),
            ),
            if (_saving) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}

/// بوابة الدخول: نقطة انطلاق التطبيق.
///
/// - الوضع التجريبي (Firebase غير مربوط): شاشة اختيار الدور كما هي تماماً.
/// - Firebase مربوط: مستخدم حقيقي بجلسة قائمة → توجيه حسب دوره/إشرافه،
///   وغير ذلك (لا مستخدم، أو جلسة مجهولة فقط) → شاشة الترحيب.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    required this.firebaseReady,
    required this.driversService,
    required this.ridesService,
    required this.authService,
  });

  final bool firebaseReady;
  final DriversService driversService;
  final RidesService ridesService;
  final AuthService authService;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    if (widget.firebaseReady && widget.authService.hasRealUser) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        routeAfterAuth(
          context,
          authService: widget.authService,
          driversService: widget.driversService,
          ridesService: widget.ridesService,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.firebaseReady) {
      return RoleSelectionScreen(
        firebaseReady: false,
        driversService: widget.driversService,
        ridesService: widget.ridesService,
      );
    }
    if (widget.authService.hasRealUser) {
      // جلسة حقيقية قائمة — التوجيه يحدث في أول إطار.
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return WelcomeScreen(
      authService: widget.authService,
      driversService: widget.driversService,
      ridesService: widget.ridesService,
    );
  }
}
