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

/// Floating animated sliding-pill bottom navigation bar with a centered SOS
/// action button and 600ms cubic-bezier slide animation for the 4 main tabs.
class RokkhaAnimatedBottomNav extends StatefulWidget {
  const RokkhaAnimatedBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSosTap,
    required this.sosLabel,
  });

  /// Expects 4 items (2 left of SOS, 2 right of SOS).
  final List<RokkhaNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSosTap;
  final String sosLabel;

  @override
  State<RokkhaAnimatedBottomNav> createState() =>
      _RokkhaAnimatedBottomNavState();
}

class _RokkhaAnimatedBottomNavState extends State<RokkhaAnimatedBottomNav> {
  static const double _barHeight = 64.0;
  static const double _pillSize = 46.0;
  static const Duration _motionDuration = Duration(milliseconds: 600);
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  int _slotForTabIndex(int tabIndex) {
    // 5 slots total: [0, 1, SOS(2), 3, 4]
    return tabIndex < 2 ? tabIndex : tabIndex + 1;
  }

  double _pillLeftForTab(int tabIndex, double width) {
    final slot = _slotForTabIndex(tabIndex);
    final slotWidth = width / 5;
    return (slot + 0.5) * slotWidth - (_pillSize / 2);
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final bottomMargin = bottomPadding > 20 ? 12.0 : 10.0;

    return SafeArea(
      top: false,
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(10, 0, 10, bottomMargin),
        child: SizedBox(
          height: _barHeight + 14,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // Floating Brand Green Bar
              Container(
                height: _barHeight,
                decoration: BoxDecoration(
                  color: RokkhaColors.brand,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33173D32),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final targetLeft =
                        _pillLeftForTab(widget.selectedIndex, width);

                    return Stack(
                      children: [
                        // Sliding Rounded-Square Active Pill
                        AnimatedPositioned(
                          duration: _motionDuration,
                          curve: _motionCurve,
                          left: targetLeft,
                          top: (_barHeight - _pillSize) / 2,
                          width: _pillSize,
                          height: _pillSize,
                          child: Container(
                            decoration: BoxDecoration(
                              color: RokkhaColors.forestDeep,
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),

                        // 4 Tab Slots + Empty Center Spacer for SOS
                        Positioned.fill(
                          child: Row(
                            children: [
                              _buildTab(0),
                              _buildTab(1),
                              const Expanded(child: SizedBox()),
                              _buildTab(2),
                              _buildTab(3),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),

              // Centered Elevated SOS Button
              Positioned(
                top: 0,
                child: Tooltip(
                  message: widget.sosLabel,
                  child: GestureDetector(
                    onTap: widget.onSosTap,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: RokkhaColors.dangerAccent,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: RokkhaColors.page,
                          width: 3.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x40B3392D),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.sos_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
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
        child: Tooltip(
          message: item.label,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 200),
                  scale: isActive ? 1.08 : 1.0,
                  child: Icon(
                    isActive ? item.activeIcon : item.icon,
                    size: 24,
                    color: isActive ? Colors.white : RokkhaColors.mist,
                  ),
                ),
                if (item.badgeText != null)
                  Positioned(
                    right: -8,
                    top: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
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
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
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
