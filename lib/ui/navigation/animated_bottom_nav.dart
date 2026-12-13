import 'package:flutter/material.dart';

import '../../core/theme/rokkha_theme.dart';

class RokkhaNavItem {
  const RokkhaNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeText,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String? badgeText;
}

/// Bottom navigation bar with rounded top corners, a smooth central cradle
/// cutout for the floating circular SOS button, and sliding active pill,
/// keeping Rokkha's brand green (#247A5B) palette.
class RokkhaAnimatedBottomNav extends StatefulWidget {
  const RokkhaAnimatedBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSosTap,
    required this.sosLabel,
    this.centerColor = RokkhaColors.dangerAccent,
    this.centerChild,
  });

  final List<RokkhaNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSosTap;
  final String sosLabel;
  final Color centerColor;
  final Widget? centerChild;

  @override
  State<RokkhaAnimatedBottomNav> createState() =>
      _RokkhaAnimatedBottomNavState();
}

class _RokkhaAnimatedBottomNavState extends State<RokkhaAnimatedBottomNav> {
  static const double _barHeight = 68.0;
  static const double _sosSize = 56.0;
  static const Duration _motionDuration = Duration(milliseconds: 500);
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  int _slotForTabIndex(int tabIndex) {
    return tabIndex < 2 ? tabIndex : tabIndex + 1;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final totalBarHeight = _barHeight + bottomPadding;

    return SizedBox(
      height: totalBarHeight + 22,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Curved-Notch Deep Forest Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: totalBarHeight,
            child: CustomPaint(
              painter: const _NotchedBarPainter(
                color: RokkhaColors.forestDeep,
                cornerRadius: 24,
                notchRadius: 36,
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomPadding),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth = constraints.maxWidth / 5;
                    final activeSlot = _slotForTabIndex(widget.selectedIndex);
                    final pillWidth = (slotWidth - 12).clamp(48.0, 66.0);

                    return Stack(
                      children: [
                        // Sliding Pill Highlight behind active icon
                        AnimatedPositioned(
                          duration: _motionDuration,
                          curve: _motionCurve,
                          left: activeSlot * slotWidth +
                              (slotWidth - pillWidth) / 2,
                          top: 7,
                          width: pillWidth,
                          height: 36,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(38),
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                        ),

                        // 4 Labeled Tabs + Center Spacer for SOS
                        Row(
                          children: [
                            _buildTab(0),
                            _buildTab(1),
                            const Expanded(child: SizedBox()),
                            _buildTab(2),
                            _buildTab(3),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          // Centered Floating Circular SOS Button
          Positioned(
            top: 0,
            child: Tooltip(
              message: widget.sosLabel,
              child: GestureDetector(
                onTap: widget.onSosTap,
                child: Container(
                  width: _sosSize,
                  height: _sosSize,
                  decoration: BoxDecoration(
                    color: widget.centerColor,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55FFFFFF),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                      BoxShadow(
                        color: Color(0x4D173D32),
                        blurRadius: 14,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Center(
                    child: widget.centerChild ??
                        const Text(
                          'SOS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(int index) {
    final item = widget.items[index];
    final isActive = index == widget.selectedIndex;
    return Expanded(
      child: InkWell(
        onTap: () => widget.onSelect(index),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.only(top: 11),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    isActive ? item.activeIcon : item.icon,
                    size: 27,
                    color: isActive ? Colors.white : RokkhaColors.mist,
                  ),
                  if (item.badgeText != null)
                    Positioned(
                      right: -8,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: RokkhaColors.riskAlert,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          item.badgeText!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? Colors.white : RokkhaColors.mist,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotchedBarPainter extends CustomPainter {
  const _NotchedBarPainter({
    required this.color,
    required this.cornerRadius,
    required this.notchRadius,
  });

  final Color color;
  final double cornerRadius;
  final double notchRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final r = cornerRadius;
    final nr = notchRadius;

    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(cx - nr - 14, 0)
      ..cubicTo(
        cx - nr,
        0,
        cx - nr + 4,
        42,
        cx,
        42,
      )
      ..cubicTo(
        cx + nr - 4,
        42,
        cx + nr,
        0,
        cx + nr + 14,
        0,
      )
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawShadow(path, const Color(0x33173D32), 10, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _NotchedBarPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.notchRadius != notchRadius;
}
