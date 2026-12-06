import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/drivers_service.dart';
import '../services/rides_service.dart';
import 'auth_gate.dart';

/// شاشة الترحيب: أول ما يراه من لا يملك حساباً/جلسة حقيقية.
/// خياران: «إنشاء حساب» أو «تسجيل دخول».
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.authService,
    required this.driversService,
    required this.ridesService,
  });

  final AuthService authService;
  final DriversService driversService;
  final RidesService ridesService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تكسي سوريا — Syria Taxi')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const Icon(Icons.local_taxi, size: 72, color: Colors.amber),
            const SizedBox(height: 16),
            const Text(
              'أهلاً بك في تكسي سوريا',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'أقرب تاكسي إليك في أي مدينة سورية.\nأنشئ حساباً جديداً أو سجّل دخولك للمتابعة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              icon: const Icon(Icons.person_add),
              label: const Text('إنشاء حساب', style: TextStyle(fontSize: 18)),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AuthFlowScreen(
                      mode: AuthFlowMode.createAccount,
                      authService: authService,
                      driversService: driversService,
                      ridesService: ridesService,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.login),
              label: const Text('تسجيل دخول', style: TextStyle(fontSize: 18)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AuthFlowScreen(
                      mode: AuthFlowMode.signIn,
                      authService: authService,
                      driversService: driversService,
                      ridesService: ridesService,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

enum AuthFlowMode { createAccount, signIn }

/// شاشة طرق الدخول/إنشاء الحساب.
///
/// إنشاء حساب: الخطوة الأولى اختيار الدور (راكب/سائق)، ثم طريقة الدخول.
/// تسجيل دخول: الطرق مباشرة بدون اختيار دور (الدور محفوظ من قبل).
/// الطرق: بريد + كلمة مرور، أو رقم هاتف مع رمز SMS، أو Google.
class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({
    super.key,
    required this.mode,
    required this.authService,
    required this.driversService,
    required this.ridesService,
  });

  final AuthFlowMode mode;
  final AuthService authService;
  final DriversService driversService;
  final RidesService ridesService;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();

  /// الدور المختار (وضع إنشاء الحساب فقط).
  UserRole? _role;

  /// معرّف التحقق بعد إرسال رمز SMS (null = لم يُرسل بعد).
  String? _verificationId;

  bool _busy = false;

  bool get _isCreate => widget.mode == AuthFlowMode.createAccount;

  /// في وضع إنشاء الحساب لا تظهر الطرق قبل اختيار الدور.
  bool get _showMethods => !_isCreate || _role != null;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(authErrorMessage(error))));
  }

  /// بعد نجاح أي طريقة: احفظ الدور عند إنشاء الحساب، ثم وجّه المستخدم.
  Future<void> _onAuthenticated(UserCredential credential) async {
    final user = credential.user;
    if (user == null) return;
    try {
      if (_isCreate && _role != null) {
        await widget.authService.saveUserProfile(
          user,
          role: _role!,
          isNewAccount: true,
        );
      }
      if (!mounted) return;
      await routeAfterAuth(
        context,
        authService: widget.authService,
        driversService: widget.driversService,
        ridesService: widget.ridesService,
        knownRole: _isCreate ? _role : null,
      );
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل بريداً إلكترونياً صحيحاً.')),
      );
      return;
    }
    if (!isValidPassword(password)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('كلمة المرور يجب أن تكون ٦ أحرف على الأقل.'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final credential = _isCreate
          ? await widget.authService.signUpWithEmail(email, password)
          : await widget.authService.signInWithEmail(email, password);
      await _onAuthenticated(credential);
    } catch (e) {
      _showError(e);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendPhoneCode() async {
    final phone = _phoneController.text;
    if (!isValidPhone(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أدخل رقم هاتف صحيحاً (مثال: 09xxxxxxxx).'),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    await widget.authService.verifyPhone(
      phoneNumber: phone,
      onCodeSent: (verificationId) {
        if (!mounted) return;
        setState(() {
          _verificationId = verificationId;
          _busy = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرسال رمز التحقق إلى هاتفك.')),
        );
      },
      onAutoVerified: (credential) => _onAuthenticated(credential),
      onFailed: (error) {
        if (mounted) setState(() => _busy = false);
        _showError(error);
      },
    );
  }

  Future<void> _confirmPhoneCode() async {
    final verificationId = _verificationId;
    if (verificationId == null) return;
    if (_codeController.text.trim().length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل رمز التحقق المكوّن من ٦ أرقام.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final credential = await widget.authService.confirmPhoneCode(
        verificationId,
        _codeController.text,
      );
      await _onAuthenticated(credential);
    } catch (e) {
      _showError(e);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitGoogle() async {
    setState(() => _busy = true);
    try {
      final credential = await widget.authService.signInWithGoogle();
      if (credential == null) {
        // ألغى المستخدم اختيار الحساب.
        if (mounted) setState(() => _busy = false);
        return;
      }
      await _onAuthenticated(credential);
    } catch (e) {
      _showError(e);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isCreate ? 'إنشاء حساب' : 'تسجيل دخول')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_isCreate) ...[
            const Text(
              'أولاً: هل أنت راكب أم سائق؟',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _RoleChoiceCard(
                    icon: Icons.person,
                    label: 'راكب',
                    selected: _role == UserRole.passenger,
                    onTap: () => setState(() => _role = UserRole.passenger),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RoleChoiceCard(
                    icon: Icons.local_taxi,
                    label: 'سائق',
                    selected: _role == UserRole.driver,
                    onTap: () => setState(() => _role = UserRole.driver),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
          if (_showMethods) ...[
            const Text(
              'البريد الإلكتروني',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'البريد الإلكتروني',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'كلمة المرور',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _submitEmail,
              child: Text(_isCreate ? 'إنشاء الحساب بالبريد' : 'دخول بالبريد'),
            ),
            const SizedBox(height: 28),
            const Text(
              'رقم الهاتف',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الهاتف',
                hintText: '09xxxxxxxx',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (_verificationId == null)
              FilledButton(
                onPressed: _busy ? null : _sendPhoneCode,
                child: const Text('إرسال رمز التحقق'),
              )
            else ...[
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'رمز التحقق (٦ أرقام)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _confirmPhoneCode,
                child: const Text('تأكيد الرمز والدخول'),
              ),
              TextButton(
                onPressed: _busy ? null : _sendPhoneCode,
                child: const Text('إعادة إرسال الرمز'),
              ),
            ],
            const SizedBox(height: 28),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('أو'),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: const Text(
                'المتابعة باستخدام Google',
                style: TextStyle(fontSize: 16),
              ),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _busy ? null : _submitGoogle,
            ),
            if (_busy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ] else
            const Text(
              'اختر دورك أولاً، ثم ستظهر طرق إنشاء الحساب.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
        ],
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: selected ? 4 : 1,
      color: selected ? scheme.primaryContainer : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(icon, size: 40),
              const SizedBox(height: 8),
              Text(label, style: const TextStyle(fontSize: 18)),
            ],
          ),
        ),
      ),
    );
  }
}
