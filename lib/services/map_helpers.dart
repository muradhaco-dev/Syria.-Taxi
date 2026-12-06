import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/driver_profile.dart';

/// منطق نقي خاص بالخريطة — بدون واجهات، حتى يمكن اختباره بوحدات مستقلة.
/// (بناء العلامات + فلترة المدينة/التوفر)

/// تطبيع اسم مدينة للمقارنة: إزالة الفراغات الزائدة من الطرفين والوسط.
String normalizeCityName(String city) {
  return city.trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// فلترة السائقين حسب المدينة / المنطقة (مطابقة للنص بعد التطبيع).
/// مدينة فارغة تعني «كل المدن» — تُرجع القائمة كما هي.
List<DriverProfile> filterDriversByCity(
  Iterable<DriverProfile> drivers,
  String city,
) {
  final target = normalizeCityName(city);
  if (target.isEmpty) return drivers.toList();
  return drivers.where((d) => normalizeCityName(d.city) == target).toList();
}

/// هل يظهر السائق على خريطة الراكب؟
/// نفس منطق التوفر المعتمد في [DriversService.nearbyAvailableDrivers]:
/// متاح الآن + مقبول من المشرف. (ساعات العمل نص يعرضه التطبيق للراكب،
/// والتوفر الفعلي يتحكم به السائق بزر «حالتي الآن».)
bool isDriverShownOnMap(DriverProfile driver) {
  return driver.isAvailable && driver.approvalStatus == ApprovalStatus.approved;
}

/// بناء علامات الخريطة من قائمة السائقين.
/// لا تُبنى علامة إلا لسائق متاح ومقبول — حتى لو وصلت القائمة غير مفلترة.
Set<Marker> buildDriverMarkers(
  Iterable<DriverProfile> drivers, {
  required void Function(DriverProfile driver) onTap,
}) {
  return {
    for (final driver in drivers)
      if (isDriverShownOnMap(driver))
        Marker(
          markerId: MarkerId('driver-${driver.id}'),
          position: LatLng(driver.lat, driver.lng),
          infoWindow: InfoWindow(
            title: driver.name,
            snippet: [
              driver.carType,
              driver.carModel,
              if (driver.city.isNotEmpty) driver.city,
            ].where((s) => s.isNotEmpty).join(' — '),
          ),
          onTap: () => onTap(driver),
        ),
  };
}
