/// حالة موافقة المشرف على السائق.
/// Driver approval status, controlled from the admin panel.
enum ApprovalStatus { pending, approved, rejected, suspended }

ApprovalStatus approvalStatusFromName(String? name) {
  return ApprovalStatus.values.firstWhere(
    (s) => s.name == name,
    orElse: () => ApprovalStatus.pending,
  );
}

/// ملف السائق — Driver profile, stored in Firestore collection `drivers`.
class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.name,
    required this.phone,
    required this.carType,
    required this.carModel,
    required this.plateNumber,
    required this.workingHours,
    required this.isAvailable,
    required this.lat,
    required this.lng,
    required this.rating,
    required this.updatedAt,
    this.approvalStatus = ApprovalStatus.pending,
    this.ratingCount = 0,
    this.city = '',
  });

  final String id;
  final String name;
  final String phone;

  /// نوع السيارة، مثال: سياحة، بيك أب
  final String carType;
  final String carModel;
  final String plateNumber;

  /// ساعات العمل كنص حر، مثال: "من ٨ صباحاً حتى ١٠ مساءً"
  final String workingHours;

  /// المدينة / المنطقة التي يعمل فيها السائق كنص حر، مثال: "حلب".
  final String city;

  /// هل السائق متاح الآن لاستقبال الطلبات؟
  final bool isAvailable;

  /// حالة الموافقة من المشرف — السائق الجديد يبدأ pending.
  final ApprovalStatus approvalStatus;

  final double lat;
  final double lng;

  /// متوسط التقييم (٠–٥).
  final double rating;

  /// عدد التقييمات التي بُني عليها المتوسط — لازم لحساب متوسط جديد.
  final int ratingCount;

  /// آخر تحديث (milliseconds since epoch).
  final int updatedAt;

  DriverProfile copyWith({
    bool? isAvailable,
    ApprovalStatus? approvalStatus,
    int? updatedAt,
    double? rating,
    int? ratingCount,
    String? city,
    double? lat,
    double? lng,
  }) {
    return DriverProfile(
      id: id,
      name: name,
      phone: phone,
      carType: carType,
      carModel: carModel,
      plateNumber: plateNumber,
      workingHours: workingHours,
      isAvailable: isAvailable ?? this.isAvailable,
      approvalStatus: approvalStatus ?? this.approvalStatus,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      rating: rating ?? this.rating,
      ratingCount: ratingCount ?? this.ratingCount,
      city: city ?? this.city,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'carType': carType,
      'carModel': carModel,
      'plateNumber': plateNumber,
      'workingHours': workingHours,
      'city': city,
      'isAvailable': isAvailable,
      'approvalStatus': approvalStatus.name,
      'lat': lat,
      'lng': lng,
      'rating': rating,
      'ratingCount': ratingCount,
      'updatedAt': updatedAt,
    };
  }

  factory DriverProfile.fromMap(String id, Map<String, dynamic> map) {
    return DriverProfile(
      id: id,
      name: (map['name'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      carType: (map['carType'] ?? '') as String,
      carModel: (map['carModel'] ?? '') as String,
      plateNumber: (map['plateNumber'] ?? '') as String,
      workingHours: (map['workingHours'] ?? '') as String,
      city: (map['city'] ?? '') as String,
      isAvailable: (map['isAvailable'] ?? false) as bool,
      approvalStatus: approvalStatusFromName(map['approvalStatus'] as String?),
      lat: (map['lat'] as num? ?? 0).toDouble(),
      lng: (map['lng'] as num? ?? 0).toDouble(),
      rating: (map['rating'] as num? ?? 0).toDouble(),
      ratingCount: (map['ratingCount'] as num? ?? 0).toInt(),
      updatedAt: (map['updatedAt'] as num? ?? 0).toInt(),
    );
  }
}
