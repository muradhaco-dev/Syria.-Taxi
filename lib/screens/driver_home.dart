import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/driver_profile.dart';
import '../models/ride_request.dart';
import '../services/auth_service.dart';
import '../services/drivers_service.dart';
import '../services/notification_service.dart';
import 'auth_gate.dart';
import 'location_picker.dart';
import '../services/fare_estimate.dart';
import '../services/rides_service.dart';

/// شاشة السائق: نموذج الملف الشخصي + زر التوفر + الطلبات الواردة
/// (قبول/رفض) + رحلاته الحالية (بدء/إنهاء).
class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({
    super.key,
    required this.driversService,
    required this.ridesService,
    this.authService,
  });

  final DriversService driversService;
  final RidesService ridesService;

  /// عند توفرها (Firebase مربوط) يظهر زر تسجيل الخروج في الشريط العلوي.
  final AuthService? authService;

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _carTypeController = TextEditingController(text: 'سياحة');
  final _carModelController = TextEditingController();
  final _plateController = TextEditingController();
  final _hoursController = TextEditingController(
    text: 'من ٨ صباحاً حتى ١٠ مساءً',
  );
  final _cityController = TextEditingController();
  bool _isAvailable = false;
  bool _saving = false;

  /// موقع السائق الدقيق — يبدأ من وسط دمشق ويُعدَّل من منتقي الخريطة.
  double _lat = 33.5138;
  double _lng = 36.2765;

  /// معرّف السائق الحالي بعد حفظ ملفه. قبل الحفظ يكون فارغاً —
  /// وفي الوضع التجريبي فقط هذا يعني «كل الطلبات» لتجربة القبول/الرفض.
  String _driverId = '';

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _carTypeController.dispose();
    _carModelController.dispose();
    _plateController.dispose();
    _hoursController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  /// فتح منتقي الموقع على الخريطة وحفظ النقطة المختارة في حالة الشاشة.
  Future<void> _pickLocation() async {
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) =>
            LocationPickerScreen(initialLat: _lat, initialLng: _lng),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _lat = picked.latitude;
      _lng = picked.longitude;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final driver = DriverProfile(
      // مع ربط Firebase: معرّف السائق هو uid الحقيقي (قواعد Firestore بتشترط
      // أن يكون معرّف وثيقة السائق = uid صاحبه). بالوضع التجريبي: من الهاتف.
      id: widget.driversService.firebaseReady
          ? (FirebaseAuth.instance.currentUser?.uid ??
                'driver-${_phoneController.text.trim()}')
          : 'driver-${_phoneController.text.trim()}',
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      carType: _carTypeController.text.trim(),
      carModel: _carModelController.text.trim(),
      plateNumber: _plateController.text.trim(),
      workingHours: _hoursController.text.trim(),
      city: _cityController.text.trim(),
      isAvailable: _isAvailable,
      // السائق الجديد يبقى pending حتى يوافق عليه المشرف.
      approvalStatus: ApprovalStatus.pending,
      lat: _lat,
      lng: _lng,
      rating: 0,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    try {
      await widget.driversService.upsertDriver(driver);
      if (!mounted) return;
      setState(() => _driverId = driver.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم حفظ ملفك. حسابك بانتظار موافقة المشرف.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('صفحة السائق'),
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
          Card(
            child: SwitchListTile(
              title: const Text('حالتي الآن'),
              subtitle: Text(
                _isAvailable ? 'متاح لاستقبال الطلبات' : 'غير متاح',
              ),
              value: _isAvailable,
              onChanged: (v) => setState(() => _isAvailable = v),
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'الاسم الكامل',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل الاسم' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم الهاتف',
                    hintText: '09xxxxxxxx',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? 'أدخل رقم هاتف صحيح'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _carTypeController,
                  decoration: const InputDecoration(
                    labelText: 'نوع السيارة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _carModelController,
                  decoration: const InputDecoration(
                    labelText: 'موديل السيارة',
                    hintText: 'مثال: هيونداي أفانتي ٢٠١٥',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _plateController,
                  decoration: const InputDecoration(
                    labelText: 'رقم اللوحة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _hoursController,
                  decoration: const InputDecoration(
                    labelText: 'ساعات العمل',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cityController,
                  decoration: const InputDecoration(
                    labelText: 'المدينة / المنطقة',
                    hintText: 'مثال: حلب',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'أدخل مدينتك' : null,
                ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.location_on),
                    title: const Text('موقعي على الخريطة'),
                    subtitle: Text(
                      '${_lat.toStringAsFixed(5)}، ${_lng.toStringAsFixed(5)}',
                    ),
                    trailing: const Icon(Icons.edit_location_alt),
                    onTap: _pickLocation,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'جارٍ الحفظ...' : 'حفظ الملف'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'الطلبات الواردة',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _IncomingRequests(
            ridesService: widget.ridesService,
            driverId: _driverId,
            onAction: _runRideAction,
          ),
          const SizedBox(height: 24),
          const Text(
            'رحلاتي الحالية',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _ActiveRides(
            ridesService: widget.ridesService,
            driverId: _driverId,
            onAction: _runRideAction,
          ),
        ],
      ),
    );
  }

  /// تنفيذ إجراء على طلب (قبول/رفض/بدء/إنهاء/إلغاء) مع إظهار النتيجة.
  Future<void> _runRideAction(
    Future<void> Function() action,
    String successMessage,
  ) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(successMessage)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذّر تنفيذ الإجراء: $e')));
    }
  }
}

/// قائمة الطلبات المعلّقة لهذا السائق مع زري قبول / رفض.
///
/// تنبيه داخل التطبيق: بينما الشاشة مفتوحة، عند ظهور طلب معلّق جديد
/// (لم يكن في القائمة) يظهر SnackBar ينبّه السائق فوراً.
/// (الإشعار الحقيقي أثناء إغلاق التطبيق يحتاج Cloud Function — انظر
/// NotificationService و SETUP.md.)
class _IncomingRequests extends StatefulWidget {
  const _IncomingRequests({
    required this.ridesService,
    required this.driverId,
    required this.onAction,
  });

  final RidesService ridesService;
  final String driverId;
  final Future<void> Function(Future<void> Function(), String) onAction;

  @override
  State<_IncomingRequests> createState() => _IncomingRequestsState();
}

class _IncomingRequestsState extends State<_IncomingRequests> {
  /// معرّفات الطلبات المعلّقة المعروفة من آخر لقطة — null قبل أول لقطة
  /// (أول قائمة تُعرض لا تُنبّه، لأنها ليست «جديدة» على السائق).
  Set<String>? _knownPendingIds;

  /// يقارن لقطة الطلبات الجديدة بالمعروفة، وينبّه عند وجود طلب جديد.
  void _checkForNewRides(List<RideRequest> rides) {
    final currentIds = rides.map((r) => r.id).toSet();
    final previous = _knownPendingIds;
    _knownPendingIds = currentIds;
    if (previous == null) return;
    final fresh = newPendingRideIds(previous, currentIds);
    if (fresh.isEmpty || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fresh.length == 1
                ? '🔔 طلب رحلة جديد وصلك الآن!'
                : '🔔 وصلك ${fresh.length} طلبات رحلة جديدة!',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RideRequest>>(
      stream: widget.ridesService.pendingRidesForDriver(widget.driverId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Card(
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text('خطأ في تحميل الطلبات: ${snapshot.error}'),
            ),
          );
        }
        final rides = snapshot.data ?? [];
        _checkForNewRides(rides);
        if (rides.isEmpty) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.inbox),
              title: Text('لا توجد طلبات واردة بعد'),
              subtitle: Text('ستظهر هنا طلبات الركاب القريبين منك فور وصولها.'),
            ),
          );
        }
        return Column(
          children: [
            for (final ride in rides)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person, size: 32),
                        title: Text(
                          ride.passengerName.isNotEmpty
                              ? ride.passengerName
                              : 'راكب (${ride.passengerId})',
                        ),
                        subtitle: Text(
                          [
                            if (ride.passengerPhone.isNotEmpty)
                              'الهاتف: ${ride.passengerPhone}',
                            'مسافة الرحلة: ${_tripKm(ride).toStringAsFixed(1)} كم',
                            'السعر المقترح: ${ride.suggestedPriceSyp} ل.س',
                          ].join('\n'),
                        ),
                        isThreeLine: true,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              icon: const Icon(Icons.check),
                              label: const Text('قبول'),
                              onPressed: () => widget.onAction(
                                () => widget.ridesService.acceptRide(ride.id),
                                'تم قبول الطلب. توجه إلى الراكب.',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.close),
                              label: const Text('رفض'),
                              onPressed: () => widget.onAction(
                                () => widget.ridesService.rejectRide(ride.id),
                                'تم رفض الطلب.',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// رحلات السائق المقبولة والجارية مع أزرار بدء / إنهاء / إلغاء.
class _ActiveRides extends StatelessWidget {
  const _ActiveRides({
    required this.ridesService,
    required this.driverId,
    required this.onAction,
  });

  final RidesService ridesService;
  final String driverId;
  final Future<void> Function(Future<void> Function(), String) onAction;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RideRequest>>(
      stream: ridesService.ridesForDriver(driverId),
      builder: (context, snapshot) {
        final active = (snapshot.data ?? [])
            .where(
              (r) =>
                  r.status == RideStatus.accepted ||
                  r.status == RideStatus.driverArriving ||
                  r.status == RideStatus.arrived ||
                  r.status == RideStatus.inProgress,
            )
            .toList();
        if (active.isEmpty) {
          return const Card(
            child: ListTile(
              leading: Icon(Icons.directions_car),
              title: Text('لا توجد رحلات جارية'),
              subtitle: Text('الرحلات التي تقبلها تظهر هنا لبدئها وإنهائها.'),
            ),
          );
        }
        return Column(
          children: [
            for (final ride in active)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.local_taxi, size: 32),
                        title: Text(
                          ride.passengerName.isNotEmpty
                              ? ride.passengerName
                              : 'راكب (${ride.passengerId})',
                        ),
                        subtitle: Text(
                          'الحالة: ${_statusLabel(ride.status)} — '
                          'السعر: ${ride.suggestedPriceSyp} ل.س',
                        ),
                      ),
                      Row(
                        children: [
                          if (ride.status == RideStatus.accepted ||
                              ride.status == RideStatus.arrived)
                            Expanded(
                              child: FilledButton.icon(
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('بدء الرحلة'),
                                onPressed: () => onAction(
                                  () => ridesService.startRide(ride.id),
                                  'بدأت الرحلة.',
                                ),
                              ),
                            ),
                          if (ride.status == RideStatus.inProgress)
                            Expanded(
                              child: FilledButton.icon(
                                icon: const Icon(Icons.flag),
                                label: const Text('إنهاء الرحلة'),
                                onPressed: () => onAction(
                                  () => ridesService.completeRide(ride.id),
                                  'اكتملت الرحلة. شكراً لك!',
                                ),
                              ),
                            ),
                          if (ride.isCancellable) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.cancel_outlined),
                                label: const Text('إلغاء'),
                                onPressed: () => onAction(
                                  () => ridesService.cancelRide(ride.id),
                                  'تم إلغاء الرحلة.',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

double _tripKm(RideRequest ride) =>
    haversineKm(ride.pickupLat, ride.pickupLng, ride.destLat, ride.destLng);

String _statusLabel(RideStatus status) {
  switch (status) {
    case RideStatus.pending:
      return 'بانتظار القبول';
    case RideStatus.accepted:
      return 'مقبولة';
    case RideStatus.driverArriving:
      return 'في الطريق إلى الراكب';
    case RideStatus.arrived:
      return 'وصل السائق';
    case RideStatus.inProgress:
      return 'جارية';
    case RideStatus.completed:
      return 'مكتملة';
    case RideStatus.cancelled:
      return 'ملغاة';
  }
}
