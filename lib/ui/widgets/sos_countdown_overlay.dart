import 'package:flutter/material.dart';

import '../../core/theme/rokkha_theme.dart';

class SosCountdownOverlay extends StatelessWidget {
  const SosCountdownOverlay({
    super.key,
    required this.remainingSeconds,
    required this.onCancel,
    this.isBn = false,
  });

  final int remainingSeconds;
  final VoidCallback onCancel;
  final bool isBn;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF017231E),
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 108,
                  height: 108,
                  decoration: BoxDecoration(
                    color: RokkhaColors.dangerAccent.withAlpha(38),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RokkhaColors.dangerAccent,
                      width: 2.5,
                    ),
                  ),
                  child: const Icon(
                    Icons.sos_rounded,
                    color: RokkhaColors.dangerAccent,
                    size: 54,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  isBn
                      ? 'জরুরি SOS চালু হচ্ছে'
                      : 'EMERGENCY SOS ACTIVATING',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isBn
                      ? 'কাউন্টডাউন শেষ হলে পরিবার ও উদ্ধারকারী দলকে আপনার অবস্থানসহ সতর্কতা পাঠানো হবে।'
                      : 'Your family groups and emergency system will be alerted when the countdown reaches zero.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 30),
                Container(
                  width: 136,
                  height: 136,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: RokkhaColors.dangerAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white24, width: 3),
                  ),
                  child: Text(
                    '$remainingSeconds',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: RokkhaColors.forestDeep,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: onCancel,
                    icon: const Icon(Icons.cancel_outlined, size: 24),
                    label: Text(
                      isBn ? 'বাতিল করুন (CANCEL)' : 'CANCEL SOS',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
