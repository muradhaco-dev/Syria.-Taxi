import 'package:flutter_test/flutter_test.dart';
import 'package:syria_taxi/models/driver_profile.dart';
import 'package:syria_taxi/models/ride_request.dart';
import 'package:syria_taxi/services/drivers_service.dart';
import 'package:syria_taxi/services/rides_service.dart';

RideRequest _ride(String id, {String driverId = 'driver-x'}) {
  return RideRequest(
    id: id,
    passengerId: 'passenger-1',
    passengerName: 'راكب تجريبي',
    driverId: driverId,
    pickupLat: 33.5138,
    pickupLng: 36.2765,
    destLat: 33.5115,
    destLng: 36.3150,
    status: RideStatus.pending,
    suggestedPriceSyp: 14000,
    createdAt: 1000,
  );
}

Future<RideRequest> _current(RidesService service, String id) async {
  final ride = await service.watchRide(id).first;
  expect(ride, isNotNull);
  return ride!;
}

void main() {
  final rides = RidesService(firebaseReady: false);
  final drivers = DriversService(firebaseReady: false);

  group('ride lifecycle transitions (demo mode)', () {
    test('pending → accepted → inProgress → completed', () async {
      await rides.createRide(_ride('life-1'));
      expect((await _current(rides, 'life-1')).status, RideStatus.pending);

      await rides.acceptRide('life-1');
      expect((await _current(rides, 'life-1')).status, RideStatus.accepted);

      await rides.startRide('life-1');
      expect((await _current(rides, 'life-1')).status, RideStatus.inProgress);

      await rides.completeRide('life-1');
      expect((await _current(rides, 'life-1')).status, RideStatus.completed);
    });

    test('invalid transitions are rejected', () async {
      await rides.createRide(_ride('life-2'));
      // لا يمكن بدء رحلة لم تُقبل بعد.
      expect(() => rides.startRide('life-2'), throwsStateError);
      // ولا إكمالها.
      expect(() => rides.completeRide('life-2'), throwsStateError);
      expect((await _current(rides, 'life-2')).status, RideStatus.pending);
    });

    test('completed rides are terminal', () async {
      await rides.createRide(_ride('life-3'));
      await rides.acceptRide('life-3');
      await rides.startRide('life-3');
      await rides.completeRide('life-3');
      expect(() => rides.acceptRide('life-3'), throwsStateError);
      expect(() => rides.cancelRide('life-3'), throwsStateError);
    });

    test(
      'cancel is allowed from pending and accepted, not inProgress',
      () async {
        await rides.createRide(_ride('life-4'));
        await rides.cancelRide('life-4');
        expect((await _current(rides, 'life-4')).status, RideStatus.cancelled);

        await rides.createRide(_ride('life-5'));
        await rides.acceptRide('life-5');
        await rides.cancelRide('life-5');
        expect((await _current(rides, 'life-5')).status, RideStatus.cancelled);

        await rides.createRide(_ride('life-6'));
        await rides.acceptRide('life-6');
        await rides.startRide('life-6');
        expect(() => rides.cancelRide('life-6'), throwsStateError);
      },
    );

    test('driver reject from pending cancels the ride', () async {
      await rides.createRide(_ride('life-7'));
      await rides.rejectRide('life-7');
      expect((await _current(rides, 'life-7')).status, RideStatus.cancelled);
    });

    test(
      'pendingRidesForDriver only lists pending rides for that driver',
      () async {
        await rides.createRide(_ride('life-8', driverId: 'driver-y'));
        await rides.createRide(_ride('life-9', driverId: 'driver-y'));
        await rides.acceptRide('life-9');

        final pending = await rides.pendingRidesForDriver('driver-y').first;
        expect(pending.map((r) => r.id), contains('life-8'));
        expect(pending.map((r) => r.id), isNot(contains('life-9')));
      },
    );
  });

  group('rating (demo mode)', () {
    test('rating requires a completed ride and is stored on it', () async {
      await rides.createRide(_ride('rate-1'));
      expect(() => rides.rateRide('rate-1', 5), throwsStateError);

      await rides.acceptRide('rate-1');
      await rides.startRide('rate-1');
      await rides.completeRide('rate-1');

      await rides.rateRide('rate-1', 4);
      expect((await _current(rides, 'rate-1')).passengerRating, 4);

      // لا تقييم مرتين لنفس الرحلة.
      expect(() => rides.rateRide('rate-1', 5), throwsStateError);
      // ولا تقييم خارج ١–٥.
      expect(() => rides.rateRide('rate-1', 6), throwsArgumentError);
    });

    test('rating updates the driver average via rating count', () async {
      const driverId = 'driver-rate-test';
      await drivers.upsertDriver(
        const DriverProfile(
          id: driverId,
          name: 'سائق التقييم',
          phone: '0933999999',
          carType: 'سياحة',
          carModel: 'كيا ريو',
          plateNumber: 'دمشق ٩٩٩٩٩٩',
          workingHours: 'دائماً',
          isAvailable: true,
          approvalStatus: ApprovalStatus.approved,
          lat: 33.5138,
          lng: 36.2765,
          rating: 0,
          ratingCount: 0,
          updatedAt: 0,
        ),
      );

      Future<void> completeAndRate(String id, int stars) async {
        await rides.createRide(_ride(id, driverId: driverId));
        await rides.acceptRide(id);
        await rides.startRide(id);
        await rides.completeRide(id);
        await rides.rateRide(id, stars);
      }

      DriverProfile driver() =>
          DriversService.demoDrivers.firstWhere((d) => d.id == driverId);

      await completeAndRate('rate-2', 5);
      expect(driver().rating, 5.0);
      expect(driver().ratingCount, 1);

      await completeAndRate('rate-3', 3);
      // (5 + 3) / 2 = 4.0
      expect(driver().rating, 4.0);
      expect(driver().ratingCount, 2);

      await completeAndRate('rate-4', 4);
      // (5 + 3 + 4) / 3 = 4.0
      expect(driver().rating, 4.0);
      expect(driver().ratingCount, 3);
    });

    test('nextAverageRating math', () {
      expect(nextAverageRating(0, 0, 5), 5.0);
      expect(nextAverageRating(4.8, 25, 5), closeTo(4.807, 0.001));
      expect(nextAverageRating(5.0, 1, 3), 4.0);
    });
  });
}
