import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/ride_request.dart';
import 'drivers_service.dart';

/// خدمة طلبات الرحلات — Firestore-backed, with an in-memory demo fallback.
///
/// دورة حياة الرحلة: pending → accepted → inProgress → completed،
/// والإلغاء مسموح من pending أو accepted (انظر kAllowedRideTransitions).
class RidesService {
  RidesService({required this.firebaseReady});

  final bool firebaseReady;

  static const String collectionName = 'ride_requests';

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _rides =>
      _db.collection(collectionName);

  // ---------------------------------------------------------------------------
  // Demo fallback (في الذاكرة) — مع بثّ مباشر للتغييرات حتى ترى الشاشات
  // تحديثات الحالة فوراً كما يحدث مع Firestore snapshots.
  // ---------------------------------------------------------------------------
  static final List<RideRequest> _demoRides = [];

  static final StreamController<void> _demoChanges =
      StreamController<void>.broadcast();

  static List<RideRequest> get demoRides => List.unmodifiable(_demoRides);

  static void _notifyDemo() => _demoChanges.add(null);

  /// بثّ تجريبي: يعطي القائمة الحالية فوراً ثم يعيد الإصدار عند كل تغيير.
  Stream<List<RideRequest>> _demoStream(
    List<RideRequest> Function() current,
  ) async* {
    yield current();
    await for (final _ in _demoChanges.stream) {
      yield current();
    }
  }

  RideRequest _demoRideById(String rideId) {
    return _demoRides.firstWhere(
      (r) => r.id == rideId,
      orElse: () => throw StateError('الطلب غير موجود'),
    );
  }

  void _replaceDemoRide(RideRequest updated) {
    final i = _demoRides.indexWhere((r) => r.id == updated.id);
    if (i >= 0) _demoRides[i] = updated;
    _notifyDemo();
  }

  // ---------------------------------------------------------------------------
  // إنشاء طلب
  // ---------------------------------------------------------------------------

  /// إنشاء طلب رحلة جديد. يرجع رقم الطلب.
  Future<String> createRide(RideRequest ride) async {
    if (!firebaseReady) {
      _demoRides.add(ride);
      _notifyDemo();
      return ride.id;
    }
    final ref = await _rides.add(ride.toMap());
    return ref.id;
  }

  // ---------------------------------------------------------------------------
  // متابعة الطلبات (Streams)
  // ---------------------------------------------------------------------------

  /// طلبات بانتظار ردّ سائق معيّن — تظهر في شاشة السائق كطلبات واردة.
  /// في الوضع التجريبي فقط: معرّف فارغ يعني كل الطلبات المعلّقة
  /// (حتى يجرب السائق القبول/الرفض قبل حفظ ملفه).
  Stream<List<RideRequest>> pendingRidesForDriver(String driverId) {
    if (!firebaseReady) {
      return _demoStream(() {
        final list = _demoRides
            .where(
              (r) =>
                  r.status == RideStatus.pending &&
                  (driverId.isEmpty || r.driverId == driverId),
            )
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
    }
    if (driverId.isEmpty) return Stream.value(const []);
    return _rides
        .where('driverId', isEqualTo: driverId)
        .where('status', isEqualTo: RideStatus.pending.name)
        .snapshots()
        .map((snap) => _sortedFromSnap(snap));
  }

  /// كل رحلات سائق (لأي حالة) — تُستخدم لعرض رحلاته الحالية والسابقة.
  /// في الوضع التجريبي فقط: معرّف فارغ يعني كل الرحلات.
  Stream<List<RideRequest>> ridesForDriver(String driverId) {
    if (!firebaseReady) {
      return _demoStream(() {
        final list = _demoRides
            .where((r) => driverId.isEmpty || r.driverId == driverId)
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
    }
    if (driverId.isEmpty) return Stream.value(const []);
    return _rides
        .where('driverId', isEqualTo: driverId)
        .snapshots()
        .map((snap) => _sortedFromSnap(snap));
  }

  /// كل رحلات راكب معيّن، الأحدث أولاً.
  Stream<List<RideRequest>> ridesForPassenger(String passengerId) {
    if (!firebaseReady) {
      return _demoStream(() {
        final list = _demoRides
            .where((r) => r.passengerId == passengerId)
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });
    }
    return _rides
        .where('passengerId', isEqualTo: passengerId)
        .snapshots()
        .map((snap) => _sortedFromSnap(snap));
  }

  /// متابعة طلب واحد مباشرة — شاشة الراكب تراقب حالة طلبها من هنا.
  Stream<RideRequest?> watchRide(String rideId) {
    if (!firebaseReady) {
      return _demoStream(() {
        for (final r in _demoRides) {
          if (r.id == rideId) return [r];
        }
        return <RideRequest>[];
      }).map((list) => list.isEmpty ? null : list.first);
    }
    return _rides.doc(rideId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return RideRequest.fromMap(snap.id, snap.data()!);
    });
  }

  List<RideRequest> _sortedFromSnap(QuerySnapshot<Map<String, dynamic>> snap) {
    final list = snap.docs
        .map((doc) => RideRequest.fromMap(doc.id, doc.data()))
        .toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  // ---------------------------------------------------------------------------
  // انتقالات الحالة
  // ---------------------------------------------------------------------------

  /// تغيير حالة طلب مع التحقق من أن الانتقال مسموح في دورة الحياة.
  Future<void> updateStatus(String rideId, RideStatus next) async {
    if (!firebaseReady) {
      final ride = _demoRideById(rideId);
      _checkTransition(ride, next);
      _replaceDemoRide(ride.copyWith(status: next));
      return;
    }
    final ref = _rides.doc(rideId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('الطلب غير موجود');
    }
    final ride = RideRequest.fromMap(snap.id, snap.data()!);
    _checkTransition(ride, next);
    await ref.update({'status': next.name});
  }

  void _checkTransition(RideRequest ride, RideStatus next) {
    if (!ride.canTransitionTo(next)) {
      throw StateError(
        'لا يمكن الانتقال من حالة ${ride.status.name} إلى ${next.name}',
      );
    }
  }

  /// السائق يقبل الطلب.
  Future<void> acceptRide(String rideId) =>
      updateStatus(rideId, RideStatus.accepted);

  /// السائق يرفض الطلب — يُحسب إلغاءً من جهة السائق.
  Future<void> rejectRide(String rideId) =>
      updateStatus(rideId, RideStatus.cancelled);

  /// إلغاء الطلب (من الراكب أو السائق) قبل بدء الرحلة.
  Future<void> cancelRide(String rideId) =>
      updateStatus(rideId, RideStatus.cancelled);

  /// بدء الرحلة بعد قبولها.
  Future<void> startRide(String rideId) =>
      updateStatus(rideId, RideStatus.inProgress);

  /// إنهاء الرحلة الجارية.
  Future<void> completeRide(String rideId) =>
      updateStatus(rideId, RideStatus.completed);

  // ---------------------------------------------------------------------------
  // التقييم
  // ---------------------------------------------------------------------------

  /// تقييم الراكب للسائق بعد اكتمال الرحلة (١–٥ نجوم).
  /// يُحفظ التقييم على الرحلة نفسها ويُحدَّث متوسط تقييم السائق.
  Future<void> rateRide(String rideId, int stars) async {
    if (stars < 1 || stars > 5) {
      throw ArgumentError('التقييم يجب أن يكون بين ١ و ٥');
    }
    if (!firebaseReady) {
      final ride = _demoRideById(rideId);
      _checkRateable(ride);
      _replaceDemoRide(ride.copyWith(passengerRating: stars));
      DriversService.applyDemoRating(ride.driverId, stars);
      return;
    }
    final ref = _rides.doc(rideId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('الطلب غير موجود');
    }
    final ride = RideRequest.fromMap(snap.id, snap.data()!);
    _checkRateable(ride);
    await ref.update({'passengerRating': stars});
    // تحديث متوسط تقييم السائق في مجموعة drivers.
    final drivers = DriversService(firebaseReady: true);
    await drivers.addRating(ride.driverId, stars);
  }

  void _checkRateable(RideRequest ride) {
    if (ride.status != RideStatus.completed) {
      throw StateError('لا يمكن التقييم إلا بعد اكتمال الرحلة');
    }
    if (ride.passengerRating != null) {
      throw StateError('تم تقييم هذه الرحلة من قبل');
    }
  }

  // ---------------------------------------------------------------------------
  // عدّادات (لوحة المشرف)
  // ---------------------------------------------------------------------------

  /// العدد الكلي لطلبات الرحلات.
  Future<int> totalRidesCount() async {
    if (!firebaseReady) return _demoRides.length;
    final agg = await _rides.count().get();
    return agg.count ?? 0;
  }
}
