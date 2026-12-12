import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../models/field_report.dart';
import '../services/rescuer_demo_controller.dart';

class CreateFieldReportScreen extends StatefulWidget {
  const CreateFieldReportScreen({
    super.key,
    required this.initialCategory,
  });

  final ReportCategory initialCategory;

  @override
  State<CreateFieldReportScreen> createState() =>
      _CreateFieldReportScreenState();
}

class _CreateFieldReportScreenState extends State<CreateFieldReportScreen> {
  late ReportCategory _category;
  ReportSeverity _severity = ReportSeverity.medium;
  final TextEditingController _locationCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  double? _gpsLat;
  double? _gpsLng;
  String? _simulatedPhoto;

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _fillSimulatedGps(RescuerDemoController demo) {
    setState(() {
      _gpsLat = demo.teamLat;
      _gpsLng = demo.teamLng;
      if (_locationCtrl.text.trim().isEmpty) {
        _locationCtrl.text =
            'Sunamganj Sector (${demo.teamLat.toStringAsFixed(4)}, ${demo.teamLng.toStringAsFixed(4)})';
      }
    });
  }

  void _attachSimulatedPhoto() {
    setState(() {
      _simulatedPhoto =
          'field_photo_${DateTime.now().millisecondsSinceEpoch % 10000}.jpg';
    });
  }

  void _submit(RescuerDemoController demo) {
    if (_locationCtrl.text.trim().isEmpty || _descCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter both location and description.'),
          backgroundColor: RokkhaColors.dangerAccent,
        ),
      );
      return;
    }
    final report = demo.submitReport(
      category: _category,
      location: _locationCtrl.text,
      severity: _severity,
      description: _descCtrl.text,
      lat: _gpsLat,
      lng: _gpsLng,
      simulatedPhotoName: _simulatedPhoto,
    );
    Navigator.pop(context, report);
  }

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF7),
      appBar: AppBar(
        backgroundColor: const Color(0xFF263B32),
        foregroundColor: Colors.white,
        title: const Text('New Field Report'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<ReportCategory>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Report Category'),
            items: ReportCategory.values
                .map((c) => DropdownMenuItem(value: c, child: Text(c.label)))
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _category = v);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _locationCtrl,
            decoration: const InputDecoration(
              labelText: 'Location / Landmark',
              hintText: 'e.g., Mallikpur Link Road, Sunamganj',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _fillSimulatedGps(demo),
                  icon: const Icon(Icons.gps_fixed, size: 17),
                  label: Text(
                    _gpsLat != null
                        ? 'GPS Captured'
                        : 'Capture GPS (Simulated)',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _attachSimulatedPhoto,
                  icon: const Icon(Icons.camera_alt_outlined, size: 17),
                  label: Text(
                    _simulatedPhoto != null ? 'Photo Attached' : 'Attach Photo',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Severity',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF263B32),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: ReportSeverity.values.map((s) {
              final selected = _severity == s;
              return ChoiceChip(
                label: Text(s.label),
                selected: selected,
                selectedColor: const Color(0xFF263B32),
                labelStyle: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF263B32),
                  fontWeight: FontWeight.w700,
                ),
                onSelected: (_) => setState(() => _severity = s),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Situation Description',
              hintText: 'Water depth, road condition, or victim details...',
            ),
          ),
          if (demo.isOffline) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3DC),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Offline mode is active: this report will be queued locally as PENDING_SYNC.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF9A6400),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF263B32),
                foregroundColor: Colors.white,
              ),
              onPressed: () => _submit(demo),
              icon: const Icon(Icons.send_rounded, size: 18),
              label: Text(
                demo.isOffline ? 'Save Report Offline' : 'Submit Report',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
