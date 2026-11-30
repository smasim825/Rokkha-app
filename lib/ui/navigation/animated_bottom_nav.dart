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

/// Full-width bottom navigation bar modeled after the bsafe reference layout:
/// 4 labeled tabs (2 left, 2 right) with a large centered circular SOS button
/// and Rokkha brand green (#247A5B) surface.
class RokkhaAnimatedBottomNav extends StatefulWidget {
  const RokkhaAnimatedBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    required this.onSosTap,
    required this.sosLabel,
  });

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
  static const Duration _motionDuration = Duration(milliseconds: 500);
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  int _slotForTabIndex(int tabIndex) {
    return tabIndex < 2 ? tabIndex : tabIndex + 1;
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return SizedBox(
      height: _barHeight + bottomPadding + 20,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Full-width Brand Green Bottom Bar
          Container(
            height: _barHeight + bottomPadding,
            padding: EdgeInsets.only(bottom: bottomPadding),
            decoration: const BoxDecoration(
              color: RokkhaColors.brand,
              boxShadow: [
                BoxShadow(
                  color: Color(0x26173D32),
                  blurRadius: 14,
                  offset: Offset(0, -4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slotWidth = constraints.maxWidth / 5;
                final activeSlot = _slotForTabIndex(widget.selectedIndex);

                return Stack(
                  children: [
                    // Sliding Active Pill Highlight
                    AnimatedPositioned(
                      duration: _motionDuration,
                      curve: _motionCurve,
                      left: activeSlot * slotWidth + 8,
                      top: 6,
                      width: slotWidth - 16,
                      height: _barHeight - 12,
                      child: Container(
                        decoration: BoxDecoration(
                          color: RokkhaColors.forestDeep.withAlpha(110),
                          borderRadius: BorderRadius.circular(14),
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

          // Centered Large Circular SOS Button
          Positioned(
            top: 0,
            child: Tooltip(
              message: widget.sosLabel,
              child: GestureDetector(
                onTap: widget.onSosTap,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: RokkhaColors.dangerAccent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RokkhaColors.surface,
                      width: 3,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x48B3392D),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'SOS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17,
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isActive ? item.activeIcon : item.icon,
                  size: 22,
                  color: isActive ? Colors.white : RokkhaColors.mist,
                ),
                if (item.badgeText != null)
                  Positioned(
                    right: -8,
                    top: -5,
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
                fontSize: 10.5,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                color: isActive ? Colors.white : RokkhaColors.mist,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
