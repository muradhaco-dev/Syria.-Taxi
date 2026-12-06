import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/driver_profile.dart';
import '../models/ride_request.dart';
import '../services/auth_service.dart';
import '../services/drivers_service.dart';
import 'auth_gate.dart';
import '../services/fare_estimate.dart';
import '../services/map_helpers.dart';
import '../services/notification_service.dart';
import '../services/rides_service.dart';

/// شاشة الراكب: أقرب السائقين المتاحين + زر طلب تاكسي.
/// نقطة الانطلاق الافتراضية: وسط دمشق (تُستبدل بموقع GPS عند توفره).
/// الوجهة التجريبية: باب توما، دمشق.
class PassengerHomeScreen extends StatefulWidget {
  const PassengerHomeScreen({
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
  State<PassengerHomeScreen> createState() => _PassengerHomeScreenState();
}

class _PassengerHomeScreenState extends State<PassengerHomeScreen> {
  double _pickupLat = 33.5138; // ساحة الأمويين، دمشق
  double _pickupLng = 36.2765;
  static const double _destLat = 33.5115; // باب توما، دمشق
  static const double _destLng = 36.3150;

  DriverProfile? _selectedDriver;
  bool _requesting = false;

  /// عرض الخريطة (true) أو القائمة (false) — يبدّل بينهما المستخدم.
  bool _showMap = true;
  GoogleMapController? _mapController;

  /// رقم الطلب الحالي الذي يتابعه الراكب مباشرة (حالته + التقييم).
  String? _activeRideId;
  bool _rating = false;

  @override
  void initState() {
    super.initState();
    _tryLocate();
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _tryLocate() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return; // نبقى على الموقع الافتراضي (دمشق)
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      setState(() {
        _pickupLat = pos.latitude;
        _pickupLng = pos.longitude;
      });
      _mapController?.animateCamera(
        CameraUpdate.newLatLng(LatLng(pos.latitude, pos.longitude)),
      );
    } catch (_) {
      // لا يوجد GPS — نبقى على الموقع الافتراضي.
    }
  }

  int get _fareSyp => estimateFareForTrip(
    pickupLat: _pickupLat,
    pickupLng: _pickupLng,
    destLat: _destLat,
    destLng: _destLng,
  );

  Future<void> _requestTaxi() async {
    final driver = _selectedDriver;
    if (driver == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر سائقاً أولاً من القائمة')),
      );
      return;
    }
    setState(() => _requesting = true);
    final ride = RideRequest(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      // مع ربط Firebase: معرّف الراكب هو uid الحقيقي (قواعد Firestore بتشترطه).
      // بالوضع التجريبي: معرّف ثابت.
      passengerId: widget.ridesService.firebaseReady
          ? (FirebaseAuth.instance.currentUser?.uid ?? 'demo-passenger')
          : 'demo-passenger',
      passengerName: 'راكب تجريبي',
      driverId: driver.id,
      pickupLat: _pickupLat,
      pickupLng: _pickupLng,
      destLat: _destLat,
      destLng: _destLng,
      status: RideStatus.pending,
      suggestedPriceSyp: _fareSyp,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    try {
      final rideId = await widget.ridesService.createRide(ride);
      if (!mounted) return;
      setState(() => _activeRideId = rideId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تم إرسال الطلب إلى ${driver.name}. السعر المقترح: $_fareSyp ل.س',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('حدث خطأ أثناء إرسال الطلب: $e')));
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _cancelActiveRide() async {
    final rideId = _activeRideId;
    if (rideId == null) return;
    try {
      await widget.ridesService.cancelRide(rideId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم إلغاء الطلب.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذّر إلغاء الطلب: $e')));
    }
  }

  Future<void> _rateActiveRide(int stars) async {
    final rideId = _activeRideId;
    if (rideId == null || _rating) return;
    setState(() => _rating = true);
    try {
      await widget.ridesService.rateRide(rideId, stars);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('شكراً! تم حفظ تقييمك.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('تعذّر حفظ التقييم: $e')));
    } finally {
      if (mounted) setState(() => _rating = false);
    }
  }

  /// عرض الخريطة: موقع الراكب + علامات السائقين المتاحين من نفس مصدر
  /// بيانات القائمة (بثّ [DriversService.nearbyAvailableDrivers] —
  /// Firestore الحي عند الربط، والسائقون التجريبيون في الوضع التجريبي).
  /// نقر علامة سائق يعرض بطاقته أسفل الخريطة مع زر «طلب».
  Widget _buildMapView(List<DriverProfile> drivers) {
    final selected = _selectedDriver;
    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: LatLng(_pickupLat, _pickupLng),
            zoom: 13,
          ),
          onMapCreated: (controller) => _mapController = controller,
          markers: {
            Marker(
              markerId: const MarkerId('passenger'),
              position: LatLng(_pickupLat, _pickupLng),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueAzure,
              ),
              infoWindow: const InfoWindow(title: 'موقعك'),
            ),
            ...buildDriverMarkers(
              drivers,
              onTap: (d) => setState(() => _selectedDriver = d),
            ),
          },
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
        ),
        if (selected != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: _DriverMapCard(
              driver: selected,
              distanceKm: DriversService.distanceToKm(
                selected,
                _pickupLat,
                _pickupLng,
              ),
              fareSyp: _fareSyp,
              requesting: _requesting,
              onRequest: _requestTaxi,
              onClose: () => setState(() => _selectedDriver = null),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('أقرب التكاسي إليك'),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.trip_origin),
                title: const Text('من: موقعك الحالي'),
                subtitle: Text(
                  'إلى: باب توما، دمشق — السعر المقترح: $_fareSyp ل.س',
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: true,
                  icon: Icon(Icons.map),
                  label: Text('خريطة'),
                ),
                ButtonSegment(
                  value: false,
                  icon: Icon(Icons.list),
                  label: Text('قائمة'),
                ),
              ],
              selected: {_showMap},
              onSelectionChanged: (s) => setState(() => _showMap = s.first),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<List<DriverProfile>>(
              stream: widget.driversService.nearbyAvailableDrivers(
                lat: _pickupLat,
                lng: _pickupLng,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('خطأ: ${snapshot.error}'));
                }
                final drivers = snapshot.data ?? [];
                if (drivers.isEmpty) {
                  return const Center(
                    child: Text('لا يوجد سائقون متاحون قربك الآن'),
                  );
                }
                if (_showMap) return _buildMapView(drivers);
                return ListView.builder(
                  itemCount: drivers.length,
                  itemBuilder: (context, i) {
                    final d = drivers[i];
                    final km = DriversService.distanceToKm(
                      d,
                      _pickupLat,
                      _pickupLng,
                    );
                    final selected = _selectedDriver?.id == d.id;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      color: selected
                          ? Theme.of(context).colorScheme.primaryContainer
                          : null,
                      child: ListTile(
                        leading: const Icon(Icons.local_taxi, size: 32),
                        title: Text('${d.name} — ${d.carType}'),
                        subtitle: Text(
                          '${d.carModel}\n'
                          'المسافة: ${km.toStringAsFixed(1)} كم — '
                          'التقييم: ${d.rating.toStringAsFixed(1)} ⭐\n'
                          '${d.city.isNotEmpty ? 'المدينة: ${d.city}\n' : ''}'
                          'ساعات العمل: ${d.workingHours}',
                        ),
                        isThreeLine: true,
                        trailing: Chip(
                          label: Text(d.isAvailable ? 'متاح' : 'مشغول'),
                          backgroundColor: d.isAvailable
                              ? Colors.green.shade100
                              : Colors.red.shade100,
                        ),
                        onTap: () => setState(() => _selectedDriver = d),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (_activeRideId != null)
            _ActiveRideCard(
              ridesService: widget.ridesService,
              rideId: _activeRideId!,
              ratingBusy: _rating,
              onCancel: _cancelActiveRide,
              onRate: _rateActiveRide,
              onDismiss: () => setState(() => _activeRideId = null),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.local_taxi),
                  label: Text(
                    _requesting ? 'جارٍ إرسال الطلب...' : 'اطلب تاكسي',
                  ),
                  onPressed: _requesting ? null : _requestTaxi,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة متابعة الطلب الحالي: الحالة مباشرة + إلغاء + تقييم بعد الاكتمال.
///
/// تنبيه داخل التطبيق: عند تغيّر حالة الرحلة إلى مقبولة/جارية/مكتملة
/// يظهر SnackBar ينبّه الراكب فوراً بينما الشاشة مفتوحة.
/// (الإشعار الحقيقي أثناء إغلاق التطبيق يحتاج Cloud Function — انظر
/// NotificationService و SETUP.md.)
class _ActiveRideCard extends StatefulWidget {
  const _ActiveRideCard({
    required this.ridesService,
    required this.rideId,
    required this.ratingBusy,
    required this.onCancel,
    required this.onRate,
    required this.onDismiss,
  });

  final RidesService ridesService;
  final String rideId;
  final bool ratingBusy;
  final VoidCallback onCancel;
  final ValueChanged<int> onRate;
  final VoidCallback onDismiss;

  @override
  State<_ActiveRideCard> createState() => _ActiveRideCardState();
}

class _ActiveRideCardState extends State<_ActiveRideCard> {
  /// آخر حالة معروفة للرحلة — للمقارنة عند وصول لقطة جديدة.
  RideStatus? _lastStatus;

  /// ينبّه الراكب إذا تغيّرت الحالة بما يستحق التنبيه.
  void _checkStatusChange(RideStatus next) {
    final previous = _lastStatus;
    _lastStatus = next;
    if (!shouldNotifyRideStatusChange(previous, next) || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🔔 ${rideStatusNotificationText(next)}'),
          duration: const Duration(seconds: 5),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<RideRequest?>(
      stream: widget.ridesService.watchRide(widget.rideId),
      builder: (context, snapshot) {
        final ride = snapshot.data;
        if (ride == null) return const SizedBox.shrink();
        _checkStatusChange(ride.status);
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          color: Theme.of(context).colorScheme.secondaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.local_taxi, size: 32),
                  title: const Text('طلبك الحالي'),
                  subtitle: Text(
                    '${_passengerStatusLabel(ride.status)}\n'
                    'السعر المقترح: ${ride.suggestedPriceSyp} ل.س',
                  ),
                  isThreeLine: true,
                ),
                if (ride.isCancellable)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('إلغاء الطلب'),
                    onPressed: widget.onCancel,
                  ),
                if (ride.status == RideStatus.completed &&
                    ride.passengerRating == null) ...[
                  const Text(
                    'قيّم السائق:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var stars = 1; stars <= 5; stars++)
                        IconButton(
                          iconSize: 36,
                          icon: const Icon(Icons.star_border),
                          color: Colors.amber.shade800,
                          onPressed: widget.ratingBusy
                              ? null
                              : () => widget.onRate(stars),
                        ),
                    ],
                  ),
                ],
                if (ride.passengerRating != null)
                  Text(
                    'تقييمك للسائق: ${ride.passengerRating} ⭐ — شكراً لك!',
                    textAlign: TextAlign.center,
                  ),
                if (ride.isFinished)
                  TextButton(
                    onPressed: widget.onDismiss,
                    child: const Text('طلب جديد'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// بطاقة السائق المختار من الخريطة: الاسم والسيارة والتقييم والمسافة
/// والسعر المقترح، مع زر «طلب» الذي ينشئ طلب الرحلة عبر خدمة الرحلات.
class _DriverMapCard extends StatelessWidget {
  const _DriverMapCard({
    required this.driver,
    required this.distanceKm,
    required this.fareSyp,
    required this.requesting,
    required this.onRequest,
    required this.onClose,
  });

  final DriverProfile driver;
  final double distanceKm;
  final int fareSyp;
  final bool requesting;
  final VoidCallback onRequest;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final d = driver;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.local_taxi, size: 32),
              title: Text('${d.name} — ${d.carType}'),
              subtitle: Text(
                '${d.carModel}\n'
                'المسافة: ${distanceKm.toStringAsFixed(1)} كم — '
                'التقييم: ${d.rating.toStringAsFixed(1)} ⭐\n'
                '${d.city.isNotEmpty ? 'المدينة: ${d.city}\n' : ''}'
                'السعر المقترح: $fareSyp ل.س',
              ),
              isThreeLine: true,
              trailing: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'إغلاق',
                onPressed: onClose,
              ),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.local_taxi),
              label: Text(requesting ? 'جارٍ إرسال الطلب...' : 'طلب'),
              onPressed: requesting ? null : onRequest,
            ),
          ],
        ),
      ),
    );
  }
}

String _passengerStatusLabel(RideStatus status) {
  switch (status) {
    case RideStatus.pending:
      return 'بانتظار قبول السائق';
    case RideStatus.accepted:
      return 'قُبل طلبك — السائق قادم إليك';
    case RideStatus.driverArriving:
      return 'السائق في الطريق إليك';
    case RideStatus.arrived:
      return 'وصل السائق — تفضل بالركوب';
    case RideStatus.inProgress:
      return 'الرحلة جارية الآن';
    case RideStatus.completed:
      return 'اكتملت الرحلة';
    case RideStatus.cancelled:
      return 'أُلغي الطلب';
  }
}
