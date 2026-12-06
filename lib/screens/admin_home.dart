import 'package:flutter/material.dart';

import '../models/driver_profile.dart';
import '../services/auth_service.dart';
import '../services/drivers_service.dart';
import '../services/rides_service.dart';
import 'auth_gate.dart';

// ملاحظة: مع ربط Firebase، بوابة الدخول (AuthGate) لا توجّه إلى هنا
// إلا إذا وُجدت وثيقة admins/{uid} للمستخدم المسجّل. أما في الوضع
// التجريبي فالشاشة مفتوحة من شاشة اختيار الدور لأغراض التطوير.
// NOTE: When Firebase is linked, AuthGate routes here only if an
// admins/{uid} doc exists for the signed-in user; in demo mode the
// screen stays open from role selection for development.

/// شاشة المشرف: الموافقة على تسجيلات السائقين + أعداد عامة.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.driversService,
    required this.ridesService,
    this.authService,
  });

  final DriversService driversService;
  final RidesService ridesService;
  final AuthService? authService;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  int? _driversCount;
  int? _ridesCount;
  int _refreshTick = 0;

  @override
  void initState() {
    super.initState();
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    final drivers = await widget.driversService.totalDriversCount();
    final rides = await widget.ridesService.totalRidesCount();
    if (!mounted) return;
    setState(() {
      _driversCount = drivers;
      _ridesCount = rides;
    });
  }

  Future<void> _setApproval(DriverProfile driver, ApprovalStatus status) async {
    await widget.driversService.setApproval(driver.id, status);
    if (!mounted) return;
    setState(() => _refreshTick++);
    await _loadCounts();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          status == ApprovalStatus.approved
              ? 'تمت الموافقة على ${driver.name}'
              : 'تم رفض ${driver.name}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة المشرف'),
        actions: [
          if (widget.authService != null)
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'تسجيل الخروج',
              onPressed: () async {
                await widget.authService!.signOut();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => AuthGate(
                      firebaseReady: true,
                      driversService: widget.driversService,
                      ridesService: widget.ridesService,
                      authService: widget.authService!,
                    ),
                  ),
                  (_) => false,
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _CountCard(
                  icon: Icons.local_taxi,
                  label: 'عدد السائقين',
                  value: _driversCount,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _CountCard(
                  icon: Icons.receipt_long,
                  label: 'عدد طلبات الرحلات',
                  value: _ridesCount,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'سائقون بانتظار الموافقة',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          StreamBuilder<List<DriverProfile>>(
            key: ValueKey(_refreshTick),
            stream: widget.driversService.pendingDrivers(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Text('خطأ: ${snapshot.error}');
              }
              final pending = snapshot.data ?? [];
              if (pending.isEmpty) {
                return const Card(
                  child: ListTile(
                    leading: Icon(Icons.check_circle_outline),
                    title: Text('لا توجد طلبات تسجيل بانتظار الموافقة'),
                  ),
                );
              }
              return Column(
                children: pending.map((d) {
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.person_add),
                            title: Text('${d.name} — ${d.carType}'),
                            subtitle: Text(
                              '${d.carModel} — ${d.plateNumber}\n'
                              'الهاتف: ${d.phone}\n'
                              'ساعات العمل: ${d.workingHours}',
                            ),
                            isThreeLine: true,
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                label: const Text('رفض'),
                                onPressed: () =>
                                    _setApproval(d, ApprovalStatus.rejected),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.icon(
                                icon: const Icon(Icons.check),
                                label: const Text('موافقة'),
                                onPressed: () =>
                                    _setApproval(d, ApprovalStatus.approved),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CountCard extends StatelessWidget {
  const _CountCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, size: 32),
            const SizedBox(height: 8),
            Text(
              value?.toString() ?? '...',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text(label),
          ],
        ),
      ),
    );
  }
}
