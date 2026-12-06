import 'package:flutter_test/flutter_test.dart';
import 'package:syria_taxi/services/fare_estimate.dart';

void main() {
  group('haversineKm', () {
    test('zero distance for the same point', () {
      expect(haversineKm(33.5138, 36.2765, 33.5138, 36.2765), 0);
    });

    test('Damascus to Homs is roughly 135 km', () {
      final km = haversineKm(33.5138, 36.2765, 34.7324, 36.7135);
      expect(km, inInclusiveRange(125, 150));
    });

    test('distance grows with separation', () {
      final near = haversineKm(33.5138, 36.2765, 33.5200, 36.2900);
      final far = haversineKm(33.5138, 36.2765, 33.6000, 36.4000);
      expect(far, greaterThan(near));
    });
  });

  group('estimateFareSyp', () {
    test('zero distance equals the base fare', () {
      expect(estimateFareSyp(0), kBaseFareSyp);
    });

    test('price increases with distance', () {
      expect(estimateFareSyp(10), greaterThan(estimateFareSyp(5)));
      expect(estimateFareSyp(20), greaterThan(estimateFareSyp(10)));
    });

    test('fare is base + per-km, rounded to nearest 500', () {
      // 10 km -> 5000 + 10 * 3000 = 35000 exactly.
      expect(estimateFareSyp(10), 35000);
    });

    test('estimateFareForTrip with same pickup and destination = base fare',
        () {
      expect(
        estimateFareForTrip(
          pickupLat: 33.5138,
          pickupLng: 36.2765,
          destLat: 33.5138,
          destLng: 36.2765,
        ),
        kBaseFareSyp,
      );
    });
  });
}
