import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/rokkha_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/asset.dart';
import '../../data/models/geospatial.dart';
import '../../state/app_state.dart';
import 'common_widgets.dart';

class PointCheckSheet extends StatefulWidget {
  const PointCheckSheet({
    super.key,
    required this.lng,
    required this.lat,
  });

  final double lng;
  final double lat;

  static Future<void> show(
    BuildContext context, {
    required double lng,
    required double lat,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RokkhaColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (_, _) => PointCheckSheet(lng: lng, lat: lat),
      ),
    );
  }

  @override
  State<PointCheckSheet> createState() => _PointCheckSheetState();
}

class _PointCheckSheetState extends State<PointCheckSheet> {
  bool _loading = true;
  String? _error;
  PointFloodCheck? _check;
  PlaceNameAnswer? _place;
  List<AssetNearResult> _nearAssets = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final api = context.read<AppState>().api;
    try {
      final results = await Future.wait([
        api.checkPointFlood(widget.lng, widget.lat),
        api.getPlaceName(widget.lng, widget.lat),
        api.findNearestAssets(widget.lng, widget.lat, radiusMeters: 15000, limit: 5),
      ]);
      if (mounted) {
        setState(() {
          _check = results[0] as PointFloodCheck;
          _place = results[1] as PlaceNameAnswer?;
          _nearAssets = results[2] as List<AssetNearResult>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isBn = state.isBn;
    final dist = _check?.district;
    final cell = _check?.cell;
    final pred = dist != null ? state.predictionByPcode[dist.pcode] : null;

    final title = _place?.placeName ??
        _place?.upazilaName ??
        (dist != null
            ? state.geo.districtName(dist.pcode, dist.name, isBn)
            : (isBn ? 'নির্বাচিত স্থান' : 'Selected Location'));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: RokkhaColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.location_on, color: RokkhaColors.forest),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    Text(
                      '${widget.lat.toStringAsFixed(4)}, ${widget.lng.toStringAsFixed(4)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: RokkhaColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (pred != null)
                RiskBadge(
                  level: pred.alertLevel,
                  probability: pred.probability,
                  isBn: isBn,
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            ErrorRetryBox(
              message: _error!,
              retryLabel: state.s.retry,
              onRetry: _load,
            )
          else ...[
            if (dist == null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: RokkhaColors.limestone,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isBn
                      ? 'এই স্থানাঙ্ক বাংলাদেশের ৬৪ জেলার সীমানার বাইরে।'
                      : 'This point is outside the 64 districts of Bangladesh.',
                ),
              )
            else ...[
              // 90m Cell Assessment
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: RokkhaColors.warmWhite,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: RokkhaColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn
                          ? '৯০-মিটার গ্রিড সেল বিশ্লেষণ'
                          : '90-Meter Grid Cell Diagnosis',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: RokkhaColors.forest,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (cell == null)
                      Text(
                        isBn
                            ? 'এই গ্রিডের বিস্তারিত তথ্য পাওয়া যায়নি।'
                            : 'Detailed 90m grid history is unavailable for this point.',
                        style: const TextStyle(color: RokkhaColors.muted),
                      )
                    else ...[
                      Text(
                        isBn
                            ? 'পর্যবেক্ষণ: ${Formatters.toBnNum(cell.timesObserved)} বার · প্লাবিত: ${Formatters.toBnNum(cell.timesFlooded)} বার'
                            : 'Observed ${cell.timesObserved} times · Flooded ${cell.timesFlooded} times',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: RokkhaColors.ink,
                        ),
                      ),
                      if (cell.permanentWater) ...[
                        const SizedBox(height: 4),
                        Text(
                          isBn
                              ? 'স্থায়ী জলাশয় / নদীর অংশ'
                              : 'Permanent water body / river channel',
                          style: const TextStyle(
                            color: RokkhaColors.riverText,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      if (cell.hazard.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: cell.hazard.map((h) {
                            return Chip(
                              backgroundColor: RokkhaColors.limestone,
                              side: BorderSide.none,
                              label: Text(
                                '${h.returnPeriodYears}yr: ${h.depthLabel ?? (isBn ? "সীমার বাইরে" : "Outside zone")}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Nearest Shelters
              Text(
                isBn
                    ? 'নিকটস্থ আশ্রয়কেন্দ্র ও স্থাপনা'
                    : 'Nearest Shelters & Facilities',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: RokkhaColors.forest,
                ),
              ),
              const SizedBox(height: 8),
              if (_nearAssets.isEmpty)
                Text(
                  isBn
                      ? '১৫ কিমির মধ্যে কোনো নিবন্ধিত স্থাপনা পাওয়া যায়নি।'
                      : 'No registered facilities within 15 km.',
                  style: const TextStyle(color: RokkhaColors.muted),
                )
              else
                ..._nearAssets.map((r) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: RokkhaColors.brandSoft,
                        child: Icon(Icons.home_work_outlined,
                            color: RokkhaColors.forest, size: 18),
                      ),
                      title: Text(
                        r.asset.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${r.asset.assetType.replaceAll('_', ' ')} · ${Formatters.formatDistanceKm(r.distanceKilometers, isBn)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    )),
            ],
          ],
        ],
      ),
    );
  }
}
