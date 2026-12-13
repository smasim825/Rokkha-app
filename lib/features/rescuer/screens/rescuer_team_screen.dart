import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/rokkha_theme.dart';
import '../models/rescue_team.dart';
import '../services/rescuer_demo_controller.dart';

class RescuerTeamScreen extends StatelessWidget {
  const RescuerTeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final demo = context.watch<RescuerDemoController>();
    final team = demo.team;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 108),
      children: [
        // A. Team Overview Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF263B32),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      team.teamName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDEBE2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      team.teamId,
                      style: const TextStyle(
                        color: Color(0xFF263B32),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Leader: ${team.leaderName} • ${team.availableRescuers}/${team.totalRescuers} available',
                style: const TextStyle(
                  color: Color(0xFFD9E3DD),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Active Mission: ${demo.activeMission?.missionId ?? "None"} • Status: ${team.status.label}',
                style: const TextStyle(
                  color: Color(0xFFC69A50),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // B. Team Operational Status
        const Text(
          'Operational Status',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: TeamOperationalStatus.values.map((st) {
            final selected = team.status == st;
            return ChoiceChip(
              label: Text(st.label),
              selected: selected,
              selectedColor: const Color(0xFF263B32),
              labelStyle: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: selected ? Colors.white : const Color(0xFF263B32),
              ),
              onSelected: (_) {
                final err = demo.setTeamStatus(st);
                if (err != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(err),
                      backgroundColor: RokkhaColors.dangerAccent,
                    ),
                  );
                }
              },
            );
          }).toList(),
        ),

        const SizedBox(height: 18),

        // C. Capabilities
        const Text(
          'Team Capabilities',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFAFAF7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDEBE2)),
          ),
          child: Column(
            children: [
              for (final entry in team.capabilities.entries)
                SwitchListTile(
                  dense: true,
                  title: Text(
                    entry.key,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF263B32),
                    ),
                  ),
                  value: entry.value,
                  activeThumbColor: const Color(0xFF263B32),
                  onChanged: (_) => demo.toggleCapability(entry.key),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // D. Equipment Readiness
        const Text(
          'Equipment Readiness',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFAFAF7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDEBE2)),
          ),
          child: Column(
            children: [
              for (final eq in team.equipment)
                CheckboxListTile(
                  dense: true,
                  activeColor: const Color(0xFF263B32),
                  title: Text(
                    '${eq.name} (×${eq.quantity})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF263B32),
                    ),
                  ),
                  subtitle: Text(
                    eq.available ? 'Ready' : 'Unavailable',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: eq.available
                          ? const Color(0xFF27966B)
                          : RokkhaColors.dangerAccent,
                    ),
                  ),
                  value: eq.available,
                  onChanged: (_) => demo.toggleEquipment(eq.id),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // E. Rescuer Availability
        Text(
          'Team Members (${team.availableRescuers}/${team.totalRescuers} available)',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFAFAF7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDEBE2)),
          ),
          child: Column(
            children: [
              for (final m in team.members)
                SwitchListTile(
                  dense: true,
                  title: Text(
                    '${m.name} • ${m.role}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF263B32),
                    ),
                  ),
                  subtitle: Text(
                    m.capability,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF78958A),
                    ),
                  ),
                  value: m.available,
                  activeThumbColor: const Color(0xFF263B32),
                  onChanged: (_) => demo.toggleMemberAvailability(m.id),
                ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // F. Location Information
        const Text(
          'Location & GPS Sharing',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFF263B32),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFAFAF7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFEDEBE2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Registered Base: ${team.registeredBase}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF263B32),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Simulated GPS: ${demo.teamLat.toStringAsFixed(5)}, ${demo.teamLng.toStringAsFixed(5)} '
                '(Updated ${DateFormat('HH:mm:ss').format(demo.lastGpsUpdate)})',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF78958A),
                ),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Share Team GPS with Dispatch',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                value: team.gpsSharingEnabled,
                activeThumbColor: const Color(0xFF263B32),
                onChanged: (_) => demo.toggleGpsSharing(),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Simulate Live GPS Movement',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                ),
                value: demo.gpsSimulationEnabled,
                activeThumbColor: const Color(0xFF263B32),
                onChanged: (_) => demo.toggleGpsSimulation(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
