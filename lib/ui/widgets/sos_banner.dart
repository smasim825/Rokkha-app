import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../data/models/family_chat.dart';

/// Shared confirmation dialog for the "I'M SAFE NOW" action.
Future<bool> showConfirmSafeDialog(BuildContext context, {bool isBn = false}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: RokkhaColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        isBn ? 'আপনি কি নিশ্চিত?' : 'Confirm Safe Status',
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          color: RokkhaColors.forestDeep,
        ),
      ),
      content: Text(
        isBn
            ? 'আপনি কি নিশ্চিত যে আপনি এখন নিরাপদ?'
            : 'Are you sure you are safe now?',
        style: const TextStyle(
          fontSize: 15,
          color: RokkhaColors.ink,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(isBn ? 'বাতিল' : 'Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: RokkhaColors.brand,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(isBn ? "হ্যাঁ, আমি নিরাপদ" : "Yes, I'm Safe"),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

class ActiveSosEmergencyBanner extends StatelessWidget {
  const ActiveSosEmergencyBanner({
    super.key,
    required this.sos,
    required this.isBusy,
    required this.onMarkSafe,
    this.isBn = false,
  });

  final ActiveSosRecord sos;
  final bool isBusy;
  final VoidCallback onMarkSafe;
  final bool isBn;

  Future<void> _openMap() async {
    if (!sos.hasCoordinates) return;
    final uri = Uri.parse(
      'https://maps.google.com/?q=${sos.lat},${sos.lng}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RokkhaColors.dangerAccent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isBn
                      ? 'জরুরি এসওএস সক্রিয় • ${sos.userName}'
                      : 'ACTIVE SOS • ${sos.userName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  sos.sosState,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'সর্বশেষ অবস্থান: ${sos.locationLabel}'
                : 'Last known location: ${sos.locationLabel}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (sos.hasCoordinates)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                  ),
                  onPressed: _openMap,
                  icon: const Icon(Icons.map_outlined, size: 16),
                  label: Text(isBn ? 'ম্যাপে দেখুন' : 'Open in Map'),
                ),
              if (sos.isMine)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: RokkhaColors.dangerAccent,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 8),
                  ),
                  onPressed: isBusy ? null : onMarkSafe,
                  icon: isBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_user_outlined, size: 16),
                  label: Text(
                    isBn ? "আমি এখন নিরাপদ" : "I'M SAFE NOW",
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
