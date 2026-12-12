import 'package:flutter/material.dart';

class RescuerBottomNavigation extends StatelessWidget {
  const RescuerBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.isBn,
    this.pendingSyncCount = 0,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final bool isBn;
  final int pendingSyncCount;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        icon: Icons.assignment_outlined,
        activeIcon: Icons.assignment,
        label: isBn ? 'মিশন' : 'Missions',
      ),
      (
        icon: Icons.map_outlined,
        activeIcon: Icons.map,
        label: isBn ? 'মানচিত্র' : 'Map',
      ),
      (
        icon: Icons.cell_tower_outlined,
        activeIcon: Icons.cell_tower,
        label: isBn ? 'রিপোর্ট' : 'Reports',
      ),
      (
        icon: Icons.groups_outlined,
        activeIcon: Icons.groups,
        label: isBn ? 'দল' : 'Team',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFAFAF7),
        border: Border(top: BorderSide(color: Color(0xFFEDEBE2), width: 1.2)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: selectedIndex == i
                                ? const Color(0xFFEDEBE2)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                selectedIndex == i
                                    ? items[i].activeIcon
                                    : items[i].icon,
                                size: 22,
                                color: selectedIndex == i
                                    ? const Color(0xFF263B32)
                                    : const Color(0xFF78958A),
                              ),
                              if (i == 2 && pendingSyncCount > 0)
                                Positioned(
                                  right: -6,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFC69A50),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '$pendingSyncCount',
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
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: selectedIndex == i
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: selectedIndex == i
                                ? const Color(0xFF263B32)
                                : const Color(0xFF78958A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
