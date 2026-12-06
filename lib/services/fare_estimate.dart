import 'dart:math' as math;

/// ثوابت التسعير — عدّلها من هنا فقط.
/// Pricing constants (Syrian Pounds). Change them here only.

/// أجرة فتح العداد / الحد الأدنى.
const int kBaseFareSyp = 5000;

/// السعر لكل كيلومتر.
const int kPerKmRateSyp = 3000;

/// تقريب السعر لأقرب ٥٠٠ ليرة.
const int kFareRoundingSyp = 500;

/// مسافة خط مستقيم بين نقطتين بالكيلومتر (Haversine).
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const earthRadiusKm = 6371.0;
  final dLat = _toRad(lat2 - lat1);
  final dLng = _toRad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_toRad(lat1)) *
          math.cos(_toRad(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusKm * c;
}

double _toRad(double deg) => deg * math.pi / 180.0;

/// السعر المقترح لرحلة مسافتها [distanceKm] كيلومتر.
/// Zero distance returns the base fare; price grows with distance.
int estimateFareSyp(double distanceKm) {
  final raw = kBaseFareSyp + distanceKm * kPerKmRateSyp;
  final rounded = (raw / kFareRoundingSyp).round() * kFareRoundingSyp;
  return rounded < kBaseFareSyp ? kBaseFareSyp : rounded;
}

/// اختصار: احسب المسافة والسعر بين نقطة الانطلاق والوجهة.
int estimateFareForTrip({
  required double pickupLat,
  required double pickupLng,
  required double destLat,
  required double destLng,
}) {
  final km = haversineKm(pickupLat, pickupLng, destLat, destLng);
  return estimateFareSyp(km);
}
