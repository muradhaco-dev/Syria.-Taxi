// اختبارات منطق الخريطة النقي: بناء العلامات + فلترة المدينة/التوفر.
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:syria_taxi/models/driver_profile.dart';
import 'package:syria_taxi/services/map_helpers.dart';

DriverProfile _driver({
  required String id,
  bool isAvailable = true,
  ApprovalStatus approvalStatus = ApprovalStatus.approved,
  String city = 'دمشق',
  double lat = 33.5138,
  double lng = 36.2765,
}) {
  return DriverProfile(
    id: id,
    name: 'سائق $id',
    phone: '0933000000',
    carType: 'سياحة',
    carModel: 'كيا ريو ٢٠١٨',
    plateNumber: 'دمشق ١٢٣٤٥٦',
    workingHours: 'من ٨ صباحاً حتى ٨ مساءً',
    city: city,
    isAvailable: isAvailable,
    approvalStatus: approvalStatus,
    lat: lat,
    lng: lng,
    rating: 4.5,
    ratingCount: 10,
    updatedAt: 0,
  );
}

void main() {
  group('buildDriverMarkers', () {
    test('only available + approved drivers get markers', () {
      final drivers = [
        _driver(id: 'ok'),
        _driver(id: 'busy', isAvailable: false),
        _driver(id: 'pending', approvalStatus: ApprovalStatus.pending),
        _driver(id: 'rejected', approvalStatus: ApprovalStatus.rejected),
        _driver(id: 'suspended', approvalStatus: ApprovalStatus.suspended),
      ];

      final markers = buildDriverMarkers(drivers, onTap: (_) {});

      expect(markers.length, 1);
      expect(markers.single.markerId, const MarkerId('driver-ok'));
    });

    test('marker carries driver position, name and car in info window', () {
      final markers = buildDriverMarkers([
        _driver(id: 'a', lat: 36.2, lng: 37.13),
      ], onTap: (_) {});

      final marker = markers.single;
      expect(marker.position, const LatLng(36.2, 37.13));
      expect(marker.infoWindow.title, 'سائق a');
      expect(marker.infoWindow.snippet, contains('سياحة'));
      expect(marker.infoWindow.snippet, contains('دمشق'));
    });

    test('tapping a marker reports its driver', () {
      DriverProfile? tapped;
      final markers = buildDriverMarkers([
        _driver(id: 'x'),
        _driver(id: 'y'),
      ], onTap: (d) => tapped = d);

      markers
          .firstWhere((m) => m.markerId == const MarkerId('driver-y'))
          .onTap!();

      expect(tapped?.id, 'y');
    });

    test('empty input gives no markers', () {
      expect(buildDriverMarkers(const [], onTap: (_) {}), isEmpty);
    });
  });

  group('isDriverShownOnMap', () {
    test('available + approved shows; anything else hides', () {
      expect(isDriverShownOnMap(_driver(id: 'a')), isTrue);
      expect(isDriverShownOnMap(_driver(id: 'b', isAvailable: false)), isFalse);
      expect(
        isDriverShownOnMap(
          _driver(id: 'c', approvalStatus: ApprovalStatus.pending),
        ),
        isFalse,
      );
    });
  });

  group('filterDriversByCity', () {
    final drivers = [
      _driver(id: 'd1', city: 'دمشق'),
      _driver(id: 'd2', city: 'حلب'),
      _driver(id: 'd3', city: 'دمشق'),
      _driver(id: 'd4', city: ''),
    ];

    test('empty city returns everyone', () {
      expect(filterDriversByCity(drivers, '').length, 4);
      expect(filterDriversByCity(drivers, '   ').length, 4);
    });

    test('matches the city exactly after normalization', () {
      final result = filterDriversByCity(drivers, '  دمشق  ');
      expect(result.map((d) => d.id), ['d1', 'd3']);
    });

    test('a city with no drivers returns empty', () {
      expect(filterDriversByCity(drivers, 'حمص'), isEmpty);
    });
  });

  group('normalizeCityName', () {
    test('trims and collapses inner whitespace', () {
      expect(normalizeCityName('  ريف   دمشق '), 'ريف دمشق');
      expect(normalizeCityName('حلب'), 'حلب');
      expect(normalizeCityName(''), '');
    });
  });

  group('DriverProfile city field', () {
    test('round-trips through toMap/fromMap and copyWith', () {
      final driver = _driver(id: 'c1', city: 'حلب');
      final restored = DriverProfile.fromMap(driver.id, driver.toMap());
      expect(restored.city, 'حلب');
      expect(driver.copyWith(city: 'حمص').city, 'حمص');
      expect(driver.copyWith(lat: 36.2, lng: 37.13).lat, 36.2);
    });

    test('old maps without city default to empty', () {
      final map = _driver(id: 'c2').toMap()..remove('city');
      expect(DriverProfile.fromMap('c2', map).city, '');
    });
  });
}
