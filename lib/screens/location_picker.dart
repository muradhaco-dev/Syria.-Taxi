import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

/// شاشة اختيار الموقع على الخريطة: ينقر المستخدم على الخريطة لوضع
/// علامته أو تحريكها، ثم يؤكد — تُرجع الإحداثيات المختارة (أو null عند الإلغاء).
/// تُستخدم من شاشة السائق لتحديد موقعه الدقيق.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    required this.initialLat,
    required this.initialLng,
    this.title = 'حدّد موقعك على الخريطة',
  });

  final double initialLat;
  final double initialLng;
  final String title;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  late LatLng _picked = LatLng(widget.initialLat, widget.initialLng);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: _picked, zoom: 14),
            markers: {
              Marker(
                markerId: const MarkerId('picked-location'),
                position: _picked,
                draggable: true,
                onDragEnd: (pos) => setState(() => _picked = pos),
              ),
            },
            onTap: (pos) => setState(() => _picked = pos),
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'انقر على الخريطة أو اسحب العلامة لتعديل موقعك.\n'
                      'الموقع الحالي: ${_picked.latitude.toStringAsFixed(5)}، '
                      '${_picked.longitude.toStringAsFixed(5)}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      icon: const Icon(Icons.check),
                      label: const Text('تأكيد الموقع'),
                      onPressed: () => Navigator.of(context).pop(_picked),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
