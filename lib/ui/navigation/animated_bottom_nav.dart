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

/// Floating animated sliding-pill bottom navigation bar with 600ms cubic-bezier
/// slide & horizontal drag-to-switch behavior, floating over page content.
class RokkhaAnimatedBottomNav extends StatefulWidget {
  const RokkhaAnimatedBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<RokkhaNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  State<RokkhaAnimatedBottomNav> createState() =>
      _RokkhaAnimatedBottomNavState();
}

class _RokkhaAnimatedBottomNavState extends State<RokkhaAnimatedBottomNav> {
  static const double _barHeight = 64.0;
  static const double _pillSize = 46.0;
  static const Duration _motionDuration = Duration(milliseconds: 600);
  static const Curve _motionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  double? _dragLeft;

  double _pillLeftForIndex(int index, double width) {
    final tabWidth = width / widget.items.length;
    return (index + 0.5) * tabWidth - (_pillSize / 2);
  }

  void _updateDrag(double localX, double width) {
    final tabWidth = width / widget.items.length;
    final center = localX.clamp(tabWidth / 2, width - tabWidth / 2);
    final nextIndex =
        ((center / tabWidth) - 0.5).round().clamp(0, widget.items.length - 1);

    setState(() {
      _dragLeft = center - (_pillSize / 2);
    });
    if (nextIndex != widget.selectedIndex) {
      widget.onSelect(nextIndex);
    }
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
        child: Container(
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
                  _dragLeft ?? _pillLeftForIndex(widget.selectedIndex, width);

              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (d) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  _updateDrag(box.globalToLocal(d.globalPosition).dx, width);
                },
                onHorizontalDragUpdate: (d) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  _updateDrag(box.globalToLocal(d.globalPosition).dx, width);
                },
                onHorizontalDragEnd: (_) => setState(() => _dragLeft = null),
                onHorizontalDragCancel: () => setState(() => _dragLeft = null),
                child: Stack(
                  children: [
                    // Sliding Rounded-Square Active Pill
                    AnimatedPositioned(
                      duration:
                          _dragLeft != null ? Duration.zero : _motionDuration,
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

                    // Tab Icons
                    Positioned.fill(
                      child: Row(
                        children: List.generate(widget.items.length, (i) {
                          final item = widget.items[i];
                          final isActive = i == widget.selectedIndex;
                          return Expanded(
                            child: InkWell(
                              onTap: () => widget.onSelect(i),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              child: Tooltip(
                                message: item.label,
                                child: Center(
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      AnimatedScale(
                                        duration:
                                            const Duration(milliseconds: 200),
                                        scale: isActive ? 1.08 : 1.0,
                                        child: Icon(
                                          isActive
                                              ? item.activeIcon
                                              : item.icon,
                                          size: 24,
                                          color: isActive
                                              ? Colors.white
                                              : RokkhaColors.mist,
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
                                              borderRadius:
                                                  BorderRadius.circular(10),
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
                        }),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
