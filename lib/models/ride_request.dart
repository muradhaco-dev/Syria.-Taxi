/// حالة طلب الرحلة — Ride request status.
enum RideStatus {
  pending,
  accepted,
  driverArriving,
  arrived,
  inProgress,
  completed,
  cancelled,
}

/// انتقالات الحالة المسموحة — دورة حياة الرحلة:
/// pending → accepted → inProgress → completed،
/// ويمكن الإلغاء من pending أو accepted فقط.
/// (driverArriving / arrived خطوات اختيارية بين القبول وبدء الرحلة.)
const Map<RideStatus, Set<RideStatus>> kAllowedRideTransitions = {
  RideStatus.pending: {RideStatus.accepted, RideStatus.cancelled},
  RideStatus.accepted: {
    RideStatus.driverArriving,
    RideStatus.inProgress,
    RideStatus.cancelled,
  },
  RideStatus.driverArriving: {
    RideStatus.arrived,
    RideStatus.inProgress,
    RideStatus.cancelled,
  },
  RideStatus.arrived: {RideStatus.inProgress, RideStatus.cancelled},
  RideStatus.inProgress: {RideStatus.completed},
  RideStatus.completed: {},
  RideStatus.cancelled: {},
};

RideStatus rideStatusFromName(String? name) {
  return RideStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => RideStatus.pending,
  );
}

/// طلب رحلة — stored in Firestore collection `ride_requests`.
class RideRequest {
  const RideRequest({
    required this.id,
    required this.passengerId,
    required this.driverId,
    required this.pickupLat,
    required this.pickupLng,
    required this.destLat,
    required this.destLng,
    required this.status,
    required this.suggestedPriceSyp,
    required this.createdAt,
    this.passengerName = '',
    this.passengerPhone = '',
    this.passengerRating,
  });

  final String id;
  final String passengerId;
  final String driverId;

  /// اسم الراكب ورقمه كما يظهران للسائق في الطلبات الواردة (اختياري —
  /// يُملأ فعلياً بعد ربط تسجيل الدخول برقم الهاتف).
  final String passengerName;
  final String passengerPhone;

  final double pickupLat;
  final double pickupLng;
  final double destLat;
  final double destLng;
  final RideStatus status;

  /// السعر المقترح بالليرة السورية، محسوب من المسافة.
  final int suggestedPriceSyp;

  /// وقت إنشاء الطلب (milliseconds since epoch).
  final int createdAt;

  /// تقييم الراكب للسائق بعد اكتمال الرحلة (١–٥)، null قبل التقييم.
  final int? passengerRating;

  /// هل يمكن الانتقال من الحالة الحالية إلى [next]؟
  bool canTransitionTo(RideStatus next) =>
      kAllowedRideTransitions[status]?.contains(next) ?? false;

  /// هل ما زال بالإمكان إلغاء الطلب؟ (قبل بدء الرحلة فعلياً)
  bool get isCancellable =>
      status == RideStatus.pending || status == RideStatus.accepted;

  /// هل انتهت الرحلة (اكتملت أو أُلغيت)؟
  bool get isFinished =>
      status == RideStatus.completed || status == RideStatus.cancelled;

  RideRequest copyWith({RideStatus? status, int? passengerRating}) {
    return RideRequest(
      id: id,
      passengerId: passengerId,
      driverId: driverId,
      passengerName: passengerName,
      passengerPhone: passengerPhone,
      pickupLat: pickupLat,
      pickupLng: pickupLng,
      destLat: destLat,
      destLng: destLng,
      status: status ?? this.status,
      suggestedPriceSyp: suggestedPriceSyp,
      createdAt: createdAt,
      passengerRating: passengerRating ?? this.passengerRating,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'passengerId': passengerId,
      'driverId': driverId,
      'passengerName': passengerName,
      'passengerPhone': passengerPhone,
      'pickupLat': pickupLat,
      'pickupLng': pickupLng,
      'destLat': destLat,
      'destLng': destLng,
      'status': status.name,
      'suggestedPriceSyp': suggestedPriceSyp,
      'createdAt': createdAt,
      'passengerRating': passengerRating,
    };
  }

  factory RideRequest.fromMap(String id, Map<String, dynamic> map) {
    return RideRequest(
      id: id,
      passengerId: (map['passengerId'] ?? '') as String,
      driverId: (map['driverId'] ?? '') as String,
      passengerName: (map['passengerName'] ?? '') as String,
      passengerPhone: (map['passengerPhone'] ?? '') as String,
      pickupLat: (map['pickupLat'] as num? ?? 0).toDouble(),
      pickupLng: (map['pickupLng'] as num? ?? 0).toDouble(),
      destLat: (map['destLat'] as num? ?? 0).toDouble(),
      destLng: (map['destLng'] as num? ?? 0).toDouble(),
      status: rideStatusFromName(map['status'] as String?),
      suggestedPriceSyp: (map['suggestedPriceSyp'] as num? ?? 0).toInt(),
      createdAt: (map['createdAt'] as num? ?? 0).toInt(),
      passengerRating: (map['passengerRating'] as num?)?.toInt(),
    );
  }
}
