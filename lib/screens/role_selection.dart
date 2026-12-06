import 'package:flutter/material.dart';

import '../services/drivers_service.dart';
import '../services/rides_service.dart';
import 'admin_home.dart';
import 'driver_home.dart';
import 'passenger_home.dart';

/// شاشة اختيار الدور: راكب / سائق / مشرف.
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({
    super.key,
    required this.firebaseReady,
    required this.driversService,
    required this.ridesService,
  });

  final bool firebaseReady;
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
            if (!firebaseReady)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'وضع تجريبي — Firebase غير مربوط بعد',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            const Text(
              'أهلاً بك. كيف تريد استخدام التطبيق؟',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            _RoleButton(
              icon: Icons.person,
              label: 'أنا راكب',
              subtitle: 'أبحث عن أقرب تاكسي متاح',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PassengerHomeScreen(
                      driversService: driversService,
                      ridesService: ridesService,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            _RoleButton(
              icon: Icons.local_taxi,
              label: 'أنا سائق تاكسي',
              subtitle: 'أسجل سيارتي وأستقبل الطلبات',
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DriverHomeScreen(
                      driversService: driversService,
                      ridesService: ridesService,
                    ),
                  ),
                );
              },
            ),
            const Spacer(),
            TextButton.icon(
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text('المشرف'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AdminHomeScreen(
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

class _RoleButton extends StatelessWidget {
  const _RoleButton({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: ListTile(
        leading: Icon(icon, size: 36),
        title: Text(label, style: const TextStyle(fontSize: 18)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_back_ios),
        onTap: onTap,
      ),
    );
  }
}
