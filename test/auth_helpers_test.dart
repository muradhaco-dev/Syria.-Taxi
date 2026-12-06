// اختبارات الأدوات الخالصة في خدمة المصادقة: التحقق من البريد/الهاتف/
// كلمة المرور، تطبيع أرقام الهاتف السورية، وقرار التوجيه بعد الدخول.
import 'package:flutter_test/flutter_test.dart';

import 'package:syria_taxi/services/auth_service.dart';

void main() {
  group('isValidEmail', () {
    test('accepts normal emails', () {
      expect(isValidEmail('murad@example.com'), isTrue);
      expect(isValidEmail('a.b+tag@mail.co.uk'), isTrue);
    });

    test('rejects malformed emails', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('no-at-sign'), isFalse);
      expect(isValidEmail('a@b'), isFalse);
      expect(isValidEmail('a b@c.com'), isFalse);
      expect(isValidEmail('@c.com'), isFalse);
    });
  });

  group('isValidPassword', () {
    test('requires at least 6 characters', () {
      expect(isValidPassword('12345'), isFalse);
      expect(isValidPassword('123456'), isTrue);
      expect(isValidPassword('long-password'), isTrue);
    });
  });

  group('normalizePhone (Syrian numbers)', () {
    test('converts 09xxxxxxxx to +9639xxxxxxxx', () {
      expect(normalizePhone('0933123456'), '+963933123456');
    });

    test('converts 9xxxxxxxx to +9639xxxxxxxx', () {
      expect(normalizePhone('933123456'), '+963933123456');
    });

    test('converts 9639xxxxxxxx to +9639xxxxxxxx', () {
      expect(normalizePhone('963933123456'), '+963933123456');
    });

    test('keeps an already international number', () {
      expect(normalizePhone('+963933123456'), '+963933123456');
      expect(normalizePhone('+905301234567'), '+905301234567');
    });

    test('strips spaces and dashes', () {
      expect(normalizePhone('0933 123-456'), '+963933123456');
    });
  });

  group('isValidPhone', () {
    test('accepts Syrian formats', () {
      expect(isValidPhone('0933123456'), isTrue);
      expect(isValidPhone('+963933123456'), isTrue);
    });

    test('rejects too-short or junk input', () {
      expect(isValidPhone('123'), isFalse);
      expect(isValidPhone(''), isFalse);
      expect(isValidPhone('0933'), isFalse);
    });
  });

  group('UserRole firestore round-trip', () {
    test('maps values both ways', () {
      expect(UserRole.passenger.firestoreValue, 'passenger');
      expect(UserRole.driver.firestoreValue, 'driver');
      expect(UserRole.fromFirestore('passenger'), UserRole.passenger);
      expect(UserRole.fromFirestore('driver'), UserRole.driver);
      expect(UserRole.fromFirestore('admin'), isNull);
      expect(UserRole.fromFirestore(null), isNull);
    });
  });

  group('decideRoute', () {
    test('no real user -> welcome (anonymous session does not count)', () {
      expect(
        decideRoute(hasRealUser: false, savedRole: null, isAdmin: false),
        AuthRoute.welcome,
      );
      expect(
        decideRoute(
          hasRealUser: false,
          savedRole: UserRole.driver,
          isAdmin: true,
        ),
        AuthRoute.welcome,
      );
    });

    test('admin wins over a saved role', () {
      expect(
        decideRoute(
          hasRealUser: true,
          savedRole: UserRole.passenger,
          isAdmin: true,
        ),
        AuthRoute.adminHome,
      );
    });

    test('real user without a saved role -> chooseRole', () {
      expect(
        decideRoute(hasRealUser: true, savedRole: null, isAdmin: false),
        AuthRoute.chooseRole,
      );
    });

    test('saved roles route to their homes', () {
      expect(
        decideRoute(
          hasRealUser: true,
          savedRole: UserRole.passenger,
          isAdmin: false,
        ),
        AuthRoute.passengerHome,
      );
      expect(
        decideRoute(
          hasRealUser: true,
          savedRole: UserRole.driver,
          isAdmin: false,
        ),
        AuthRoute.driverHome,
      );
    });
  });
}
