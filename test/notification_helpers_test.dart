// اختبارات منطق الإشعارات النقي: كشف الطلبات الجديدة للسائق،
// وقرار تنبيه الراكب عند تغيّر حالة رحلته، ونصوص التنبيه.
import 'package:flutter_test/flutter_test.dart';

import 'package:syria_taxi/models/ride_request.dart';
import 'package:syria_taxi/services/notification_service.dart';

void main() {
  group('newPendingRideIds', () {
    test('returns only ids not seen before', () {
      final fresh = newPendingRideIds({'a', 'b'}, ['a', 'b', 'c', 'd']);
      expect(fresh, {'c', 'd'});
    });

    test('empty when nothing new arrived', () {
      expect(newPendingRideIds({'a', 'b'}, ['a', 'b']), isEmpty);
      expect(newPendingRideIds({'a', 'b'}, ['a']), isEmpty);
    });

    test('everything is new when previous set is empty', () {
      expect(newPendingRideIds({}, ['x', 'y']), {'x', 'y'});
    });

    test('duplicates in current list collapse to one id', () {
      expect(newPendingRideIds({'a'}, ['a', 'b', 'b']), {'b'});
    });
  });

  group('isNotifiableRideStatus', () {
    test('accepted, inProgress and completed notify', () {
      expect(isNotifiableRideStatus(RideStatus.accepted), isTrue);
      expect(isNotifiableRideStatus(RideStatus.inProgress), isTrue);
      expect(isNotifiableRideStatus(RideStatus.completed), isTrue);
    });

    test('other statuses do not notify', () {
      expect(isNotifiableRideStatus(RideStatus.pending), isFalse);
      expect(isNotifiableRideStatus(RideStatus.driverArriving), isFalse);
      expect(isNotifiableRideStatus(RideStatus.arrived), isFalse);
      expect(isNotifiableRideStatus(RideStatus.cancelled), isFalse);
    });
  });

  group('shouldNotifyRideStatusChange', () {
    test('first reading never notifies (previous is null)', () {
      expect(shouldNotifyRideStatusChange(null, RideStatus.accepted), isFalse);
    });

    test('same status does not notify', () {
      expect(
        shouldNotifyRideStatusChange(RideStatus.accepted, RideStatus.accepted),
        isFalse,
      );
    });

    test('pending -> accepted notifies', () {
      expect(
        shouldNotifyRideStatusChange(RideStatus.pending, RideStatus.accepted),
        isTrue,
      );
    });

    test('accepted -> inProgress -> completed notify', () {
      expect(
        shouldNotifyRideStatusChange(
          RideStatus.accepted,
          RideStatus.inProgress,
        ),
        isTrue,
      );
      expect(
        shouldNotifyRideStatusChange(
          RideStatus.inProgress,
          RideStatus.completed,
        ),
        isTrue,
      );
    });

    test('change to a non-notifiable status does not notify', () {
      expect(
        shouldNotifyRideStatusChange(RideStatus.pending, RideStatus.cancelled),
        isFalse,
      );
    });
  });

  group('rideStatusNotificationText', () {
    test('notifiable statuses have non-empty Arabic text', () {
      for (final status in [
        RideStatus.accepted,
        RideStatus.inProgress,
        RideStatus.completed,
      ]) {
        expect(rideStatusNotificationText(status), isNotEmpty);
      }
      expect(rideStatusNotificationText(RideStatus.accepted), contains('قُبل'));
      expect(
        rideStatusNotificationText(RideStatus.completed),
        contains('اكتملت'),
      );
    });
  });
}
