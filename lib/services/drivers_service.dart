import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/driver_profile.dart';
import 'fare_estimate.dart';
import 'map_helpers.dart';

/// متوسط التقييم الجديد بعد إضافة تقييم [stars] (١–٥)
/// إلى متوسط حالي [current] مبني على [count] تقييم.
double nextAverageRating(double current, int count, int stars) {
  if (count <= 0) return stars.toDouble();
  return (current * count + stars) / (count + 1);
}

/// خدمة السائقين — Firestore-backed, with an in-memory demo fallback
/// used until the user's Firebase project is connected.
class DriversService {
  DriversService({required this.firebaseReady});

  /// هل Firebase مربوط وجاهز؟
  final bool firebaseReady;

  static const String collectionName = 'drivers';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  // ---------------------------------------------------------------------------
  // Demo data (حول دمشق) — 3 approved drivers shown to passengers,
  // plus 2 pending drivers so the admin screen has something to review.
  // ---------------------------------------------------------------------------
  static final List<DriverProfile> _demoDrivers = [
    DriverProfile(
      id: 'demo-driver-1',
      name: 'أبو أحمد',
      phone: '0933000001',
      carType: 'سياحة',
      carModel: 'هيونداي أفانتي ٢٠١٥',
      plateNumber: 'دمشق ١٢٣٤٥٦',
      workingHours: 'من ٧ صباحاً حتى ١١ مساءً',
      city: 'دمشق',
      isAvailable: true,
      approvalStatus: ApprovalStatus.approved,
      lat: 33.5145,
      lng: 36.2770,
      rating: 4.8,
      ratingCount: 25,
      updatedAt: 0,
    ),
    DriverProfile(
      id: 'demo-driver-2',
      name: 'محمد الشامي',
      phone: '0933000002',
      carType: 'سياحة',
      carModel: 'كيا ريو ٢٠١٨',
      plateNumber: 'دمشق ٢٣٤٥٦٧',
      workingHours: 'من ٨ صباحاً حتى ٨ مساءً',
      city: 'دمشق',
      isAvailable: true,
      approvalStatus: ApprovalStatus.approved,
      lat: 33.5200,
      lng: 36.2900,
      rating: 4.6,
      ratingCount: 18,
      updatedAt: 0,
    ),
    DriverProfile(
      id: 'demo-driver-3',
      name: 'سامر حداد',
      phone: '0933000003',
      carType: 'سياحة',
      carModel: 'تويوتا كورولا ٢٠١٢',
      plateNumber: 'ريف دمشق ٣٤٥٦٧٨',
      workingHours: 'على مدار الساعة',
      city: 'ريف دمشق',
      isAvailable: true,
      approvalStatus: ApprovalStatus.approved,
      lat: 33.5050,
      lng: 36.2600,
      rating: 4.9,
      ratingCount: 31,
      updatedAt: 0,
    ),
    DriverProfile(
      id: 'demo-driver-4',
      name: 'خالد العلي',
      phone: '0933000004',
      carType: 'سياحة',
      carModel: 'هيونداي سوناتا ٢٠١٠',
      plateNumber: 'دمشق ٤٥٦٧٨٩',
      workingHours: 'من ٦ صباحاً حتى ٦ مساءً',
      city: 'دمشق',
      isAvailable: false,
      approvalStatus: ApprovalStatus.pending,
      lat: 33.5160,
      lng: 36.2830,
      rating: 0,
      updatedAt: 0,
    ),
    DriverProfile(
      id: 'demo-driver-5',
      name: 'عمار يوسف',
      phone: '0933000005',
      carType: 'بيك أب',
      carModel: 'تويوتا هايلكس ٢٠١٦',
      plateNumber: 'حمص ٥٦٧٨٩٠',
      workingHours: 'من ٩ صباحاً حتى ٩ مساءً',
      city: 'حمص',
      isAvailable: false,
      approvalStatus: ApprovalStatus.pending,
      lat: 33.5090,
      lng: 36.2700,
      rating: 0,
      updatedAt: 0,
    ),
  ];

  /// نسخة للقراءة من البيانات التجريبية (تُستخدم أيضاً من خدمة المشرف).
  static List<DriverProfile> get demoDrivers => List.unmodifiable(_demoDrivers);

  /// أقرب السائقين المتاحين والمقبولين من المشرف، مرتّبين من الأقرب.
  /// Passengers only ever see approved + available drivers.
  /// [city] اختيارية: عند تمريرها تُفلتر النتائج على هذه المدينة فقط.
  Stream<List<DriverProfile>> nearbyAvailableDrivers({
    required double lat,
    required double lng,
    double radiusKm = 15,
    String city = '',
  }) {
    if (!firebaseReady) {
      final sorted = _sortByDistance(
        _demoDrivers.where(
          (d) => d.isAvailable && d.approvalStatus == ApprovalStatus.approved,
        ),
        lat,
        lng,
        radiusKm,
      );
      return Stream.value(filterDriversByCity(sorted, city));
    }
    return _db
        .collection(collectionName)
        .where('isAvailable', isEqualTo: true)
        .where('approvalStatus', isEqualTo: ApprovalStatus.approved.name)
        .snapshots()
        .map((snap) {
          final drivers = snap.docs
              .map((doc) => DriverProfile.fromMap(doc.id, doc.data()))
              .toList();
          return filterDriversByCity(
            _sortByDistance(drivers, lat, lng, radiusKm),
            city,
          );
        });
  }

  List<DriverProfile> _sortByDistance(
    Iterable<DriverProfile> drivers,
    double lat,
    double lng,
    double radiusKm,
  ) {
    final list = drivers.where((d) {
      return haversineKm(lat, lng, d.lat, d.lng) <= radiusKm;
    }).toList();
    list.sort((a, b) {
      final da = haversineKm(lat, lng, a.lat, a.lng);
      final db = haversineKm(lat, lng, b.lat, b.lng);
      return da.compareTo(db);
    });
    return list;
  }

  /// مسافة سائق معيّن عن نقطة، بالكيلومتر.
  static double distanceToKm(DriverProfile d, double lat, double lng) {
    return haversineKm(lat, lng, d.lat, d.lng);
  }

  // ---------------------------------------------------------------------------
  // Admin: pending approvals
  // ---------------------------------------------------------------------------

  /// السائقون بانتظار موافقة المشرف.
  Stream<List<DriverProfile>> pendingDrivers() {
    if (!firebaseReady) {
      return Stream.value(
        _demoDrivers
            .where((d) => d.approvalStatus == ApprovalStatus.pending)
            .toList(),
      );
    }
    return _db
        .collection(collectionName)
        .where('approvalStatus', isEqualTo: ApprovalStatus.pending.name)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => DriverProfile.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  /// تغيير حالة موافقة سائق (موافقة / رفض / تعليق).
  Future<void> setApproval(String driverId, ApprovalStatus status) async {
    if (!firebaseReady) {
      final i = _demoDrivers.indexWhere((d) => d.id == driverId);
      if (i >= 0) {
        _demoDrivers[i] = _demoDrivers[i].copyWith(
          approvalStatus: status,
          updatedAt: DateTime.now().millisecondsSinceEpoch,
        );
      }
      return;
    }
    await _db.collection(collectionName).doc(driverId).update({
      'approvalStatus': status.name,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// العدد الكلي للسائقين المسجلين.
  Future<int> totalDriversCount() async {
    if (!firebaseReady) return _demoDrivers.length;
    final agg = await _db.collection(collectionName).count().get();
    return agg.count ?? 0;
  }

  // ---------------------------------------------------------------------------
  // Ratings
  // ---------------------------------------------------------------------------

  /// تطبيق تقييم جديد على سائق في البيانات التجريبية (في الذاكرة).
  /// تُستخدم من خدمة الرحلات في الوضع التجريبي أيضاً.
  static void applyDemoRating(String driverId, int stars) {
    final i = _demoDrivers.indexWhere((d) => d.id == driverId);
    if (i < 0) return;
    final d = _demoDrivers[i];
    _demoDrivers[i] = d.copyWith(
      rating: nextAverageRating(d.rating, d.ratingCount, stars),
      ratingCount: d.ratingCount + 1,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
  }

  /// إضافة تقييم (١–٥ نجوم) إلى متوسط تقييم السائق.
  Future<void> addRating(String driverId, int stars) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError('التقييم يجب أن يكون بين ١ و ٥');
    }
    if (!firebaseReady) {
      applyDemoRating(driverId, stars);
      return;
    }
    final ref = _db.collection(collectionName).doc(driverId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final d = DriverProfile.fromMap(snap.id, snap.data()!);
      tx.update(ref, {
        'rating': nextAverageRating(d.rating, d.ratingCount, stars),
        'ratingCount': d.ratingCount + 1,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  /// حفظ / تحديث ملف سائق (من شاشة السائق).
  Future<void> upsertDriver(DriverProfile driver) async {
    if (!firebaseReady) {
      final i = _demoDrivers.indexWhere((d) => d.id == driver.id);
      if (i >= 0) {
        _demoDrivers[i] = driver;
      } else {
        _demoDrivers.add(driver);
      }
      return;
    }
    await _db
        .collection(collectionName)
        .doc(driver.id)
        .set(driver.toMap(), SetOptions(merge: true));
  }
}
