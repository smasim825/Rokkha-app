import '../services/optimal_route_engine.dart';

class SimShelter {
  const SimShelter({
    required this.id,
    required this.code,
    required this.name,
    required this.nameBn,
    required this.lat,
    required this.lng,
    required this.capacity,
    required this.occupied,
    required this.elevationNote,
    required this.isVerifiedHistorical,
  });

  final String id;
  final String code;
  final String name;
  final String nameBn;
  final double lat;
  final double lng;
  final int capacity;
  final int occupied;
  final String elevationNote;
  final bool isVerifiedHistorical;

  int get available => capacity - occupied;
}

enum HazardRoadType { flooded, damaged, blocked }

class SimHazardSegment {
  const SimHazardSegment({
    required this.id,
    required this.edgeId,
    required this.name,
    required this.type,
    required this.points,
    required this.description,
    this.simulatedDepthM,
  });

  final String id;
  final String edgeId;
  final String name;
  final HazardRoadType type;
  final List<({double lat, double lng})> points;
  final String description;
  final double? simulatedDepthM;
}

class SimRiskZone {
  const SimRiskZone({
    required this.id,
    required this.label,
    required this.level, // 'high' | 'moderate' | 'low'
    required this.polygon,
  });

  final String id;
  final String label;
  final String level;
  final List<({double lat, double lng})> polygon;
}

class SimRouteMetrics {
  const SimRouteMetrics({
    required this.option,
    required this.floodedSegments,
    required this.damagedSegments,
    required this.hazardousSegments,
    required this.blockedSegmentsAvoided,
  });

  final RouteOption option;
  final int floodedSegments;
  final int damagedSegments;
  final int hazardousSegments;
  final int blockedSegmentsAvoided;
}

class HistoricalFloodScenario {
  const HistoricalFloodScenario({
    required this.id,
    required this.title,
    required this.dateLabel,
    required this.locationLabel,
    required this.severityLabel,
    required this.summary,
    required this.historicalSources,
    required this.houseLat,
    required this.houseLng,
    required this.houseFloodPolygon,
    required this.shelters,
    required this.hazards,
    required this.riskZones,
    required this.nodes,
    required this.edges,
    required this.dynamicClosureEdgeId,
  });

  final String id;
  final String title;
  final String dateLabel;
  final String locationLabel;
  final String severityLabel;
  final String summary;
  final List<({String org, String title, String url})> historicalSources;
  final double houseLat;
  final double houseLng;
  final List<({double lat, double lng})> houseFloodPolygon;
  final List<SimShelter> shelters;
  final List<SimHazardSegment> hazards;
  final List<SimRiskZone> riskZones;
  final List<RouteNode> nodes;
  final List<RouteEdge> edges;
  final String dynamicClosureEdgeId;

  /// Computes Option A (Safest) and Option B (Shortest) from the same
  /// road network and hazard graph using [OptimalRouteEngine], never
  /// traversing completely blocked (red) edges.
  ({SimRouteMetrics? safest, SimRouteMetrics? shortest}) computeComparison({
    required String shelterId,
    Set<String> extraBlockedEdgeIds = const {},
  }) {
    final blockedIds = <String>{
      for (final h in hazards)
        if (h.type == HazardRoadType.blocked) h.edgeId,
      ...extraBlockedEdgeIds,
    };

    final accessibleEdges =
        edges.where((e) => !blockedIds.contains(e.id)).toList();

    final safestList = OptimalRouteEngine.findRoutes(
      nodes: nodes,
      edges: accessibleEdges,
      originId: 'house',
      destinationId: shelterId,
      strategy: RouteStrategy.leastRisk,
    );

    final shortestList = OptimalRouteEngine.findRoutes(
      nodes: nodes,
      edges: accessibleEdges,
      originId: 'house',
      destinationId: shelterId,
      strategy: RouteStrategy.shortestDistance,
    );

    SimRouteMetrics? summarize(RouteOption? opt) {
      if (opt == null) return null;
      int flooded = 0;
      int damaged = 0;
      for (final e in opt.edges) {
        final matching = hazards.where((h) => h.edgeId == e.id);
        for (final h in matching) {
          if (h.type == HazardRoadType.flooded) flooded++;
          if (h.type == HazardRoadType.damaged) damaged++;
        }
      }
      return SimRouteMetrics(
        option: opt,
        floodedSegments: flooded,
        damagedSegments: damaged,
        hazardousSegments: flooded + damaged,
        blockedSegmentsAvoided: blockedIds.length,
      );
    }

    final safestOpt = safestList.isNotEmpty ? safestList.first : null;
    RouteOption? shortestOpt =
        shortestList.isNotEmpty ? shortestList.first : null;

    // Ensure Option B picks a genuinely distinct shorter/alternative path if
    // available in the graph when Option A & B tie on the exact same path.
    if (safestOpt != null &&
        shortestOpt != null &&
        safestOpt.nodePath.map((n) => n.id).join('->') ==
            shortestOpt.nodePath.map((n) => n.id).join('->') &&
        shortestList.length > 1) {
      shortestOpt = shortestList[1];
    }

    return (
      safest: summarize(safestOpt),
      shortest: summarize(shortestOpt),
    );
  }
}

class HistoricalFloodScenarios {
  HistoricalFloodScenarios._();

  static final List<HistoricalFloodScenario> all = [
    sunamganjJune2022,
    sylhetMay2022,
  ];

  /// June 19, 2022 — Sunamganj Flash Flood Reconstruction.
  /// Grounded in UN Bangladesh SitRep #1 (19 June 2022), BDRCS SitRep #3,
  /// UNOSAT FL20220525BGD, and New Age road damage reporting.
  static final HistoricalFloodScenario sunamganjJune2022 =
      HistoricalFloodScenario(
    id: 'sunamganj_2022',
    title: 'June 2022 Flash Flood',
    dateLabel: 'June 19, 2022',
    locationLabel: 'Sunamganj, Bangladesh',
    severityLabel: 'SEVERE FLASH FLOOD',
    summary:
        'Heavy rainfall and upstream water flow from Meghalaya have inundated residential areas along the Surma River. You are trapped inside your house in Sunamganj Town, surrounded by floodwater. Several roads are submerged, damaged, or completely cut off.',
    historicalSources: const [
      (
        org: 'UN Bangladesh',
        title: 'Severe Flash Floods Situation Update #1 (19 June 2022)',
        url:
            'https://bangladesh.un.org/en/186873-severe-flash-floods-situation-update-1-19-june-2022',
      ),
      (
        org: 'BDRCS',
        title: 'Flash Flood SitRep #3 (18 June 2022)',
        url:
            'https://bdrcs.org/wp-content/uploads/2022/06/20220618Flash-Flood_SitRep-3_BDRCS.pdf',
      ),
      (
        org: 'UNOSAT',
        title: 'Satellite Flood Assessment FL20220525BGD (24 June 2022)',
        url:
            'https://unosat.org/static/unosat_filesystem/3306/UNOSAT_Assessment_Report_FL20220525BGD_Bangladesh_24062022.pdf',
      ),
      (
        org: 'New Age BD',
        title: 'Sunamganj Road Network Damage Reporting',
        url: 'https://www.newagebd.net/article/175055/article/35972',
      ),
    ],
    houseLat: 25.0662,
    houseLng: 91.3982,
    houseFloodPolygon: const [
      (lat: 25.0680, lng: 91.3960),
      (lat: 25.0682, lng: 91.4005),
      (lat: 25.0644, lng: 91.4008),
      (lat: 25.0642, lng: 91.3958),
    ],
    shelters: const [
      SimShelter(
        id: 'shelter_college',
        code: 'S1',
        name: 'Sunamganj Govt. College Shelter (Sim)',
        nameBn: 'সুনামগঞ্জ সরকারি কলেজ আশ্রয়কেন্দ্র',
        lat: 25.0728,
        lng: 91.4112,
        capacity: 450,
        occupied: 310,
        elevationNote: '2nd floor academic block above flood line',
        isVerifiedHistorical: false,
      ),
      SimShelter(
        id: 'shelter_jubilee',
        code: 'S2',
        name: 'Govt. Jubilee High School Shelter (Sim)',
        nameBn: 'সরকারি জুবিলী উচ্চ বিদ্যালয় আশ্রয়কেন্দ্র',
        lat: 25.0715,
        lng: 91.3968,
        capacity: 320,
        occupied: 245,
        elevationNote: 'Elevated concrete campus near Surma bank',
        isVerifiedHistorical: false,
      ),
      SimShelter(
        id: 'shelter_stadium',
        code: 'S3',
        name: 'District Stadium Relief Center (Sim)',
        nameBn: 'জেলা স্টেডিয়াম ত্রাণ কেন্দ্র',
        lat: 25.0604,
        lng: 91.4068,
        capacity: 600,
        occupied: 380,
        elevationNote: 'High-ground pavilion & medical camp',
        isVerifiedHistorical: false,
      ),
    ],
    nodes: const [
      RouteNode(
          id: 'house',
          name: 'Trapped House (Old Hospital Rd)',
          lat: 25.0662,
          lng: 91.3982),
      RouteNode(
          id: 'n_bazar',
          name: 'Alfat Square / Traffic Point',
          lat: 25.0694,
          lng: 91.4018),
      RouteNode(
          id: 'n_kazi',
          name: 'Kazi Point Junction',
          lat: 25.0706,
          lng: 91.4062),
      RouteNode(
          id: 'n_south_emb',
          name: 'Mallikpur High Embankment',
          lat: 25.0618,
          lng: 91.3952),
      RouteNode(
          id: 'n_station',
          name: 'Sunamganj Bus Terminal Rd',
          lat: 25.0612,
          lng: 91.4015),
      RouteNode(
          id: 'n_bypass',
          name: 'Hasannagar Elevated Bypass',
          lat: 25.0648,
          lng: 91.4086),
      RouteNode(
          id: 'n_north_bridge',
          name: 'Surma Embankment North',
          lat: 25.0736,
          lng: 91.4024),
      RouteNode(
          id: 'shelter_college',
          name: 'Sunamganj Govt. College Shelter (Sim)',
          lat: 25.0728,
          lng: 91.4112),
      RouteNode(
          id: 'shelter_jubilee',
          name: 'Govt. Jubilee High School Shelter (Sim)',
          lat: 25.0715,
          lng: 91.3968),
      RouteNode(
          id: 'shelter_stadium',
          name: 'District Stadium Relief Center (Sim)',
          lat: 25.0604,
          lng: 91.4068),
    ],
    edges: const [
      // Direct flooded/damaged corridors from House
      RouteEdge(
          id: 'e_house_bazar',
          from: 'house',
          to: 'n_bazar',
          mode: 'walk',
          km: 0.55,
          minutes: 9,
          floodDepthM: 0.40,
          risk: 4.5),
      RouteEdge(
          id: 'e_house_south',
          from: 'house',
          to: 'n_south_emb',
          mode: 'walk',
          km: 0.62,
          minutes: 8,
          floodDepthM: 0.12,
          risk: 1.2),
      RouteEdge(
          id: 'e_house_jubilee_blocked',
          from: 'house',
          to: 'shelter_jubilee',
          mode: 'walk',
          km: 0.61,
          minutes: 10,
          floodDepthM: 1.35,
          risk: 9.8), // BLOCKED
      RouteEdge(
          id: 'e_bazar_jubilee',
          from: 'n_bazar',
          to: 'shelter_jubilee',
          mode: 'walk',
          km: 0.58,
          minutes: 8,
          floodDepthM: 0.25,
          risk: 2.8),
      RouteEdge(
          id: 'e_bazar_kazi',
          from: 'n_bazar',
          to: 'n_kazi',
          mode: 'walk',
          km: 0.48,
          minutes: 8,
          floodDepthM: 0.42,
          risk: 4.8),
      RouteEdge(
          id: 'e_kazi_college',
          from: 'n_kazi',
          to: 'shelter_college',
          mode: 'walk',
          km: 0.60,
          minutes: 9,
          floodDepthM: 0.30,
          risk: 3.4),
      RouteEdge(
          id: 'e_bazar_north_blocked',
          from: 'n_bazar',
          to: 'n_north_bridge',
          mode: 'walk',
          km: 0.48,
          minutes: 7,
          floodDepthM: 1.40,
          risk: 9.5), // BLOCKED
      RouteEdge(
          id: 'e_north_college',
          from: 'n_north_bridge',
          to: 'shelter_college',
          mode: 'walk',
          km: 0.92,
          minutes: 11,
          floodDepthM: 0.15,
          risk: 1.5),
      RouteEdge(
          id: 'e_jubilee_north',
          from: 'shelter_jubilee',
          to: 'n_north_bridge',
          mode: 'walk',
          km: 0.64,
          minutes: 8,
          floodDepthM: 0.18,
          risk: 1.8),
      // Southern High Embankment & Bypass (longer, much safer)
      RouteEdge(
          id: 'e_south_station',
          from: 'n_south_emb',
          to: 'n_station',
          mode: '4x4',
          km: 0.66,
          minutes: 4,
          floodDepthM: 0.08,
          risk: 0.9),
      RouteEdge(
          id: 'e_station_stadium',
          from: 'n_station',
          to: 'shelter_stadium',
          mode: 'walk',
          km: 0.56,
          minutes: 7,
          floodDepthM: 0.10,
          risk: 1.1),
      RouteEdge(
          id: 'e_station_bypass',
          from: 'n_station',
          to: 'n_bypass',
          mode: '4x4',
          km: 0.84,
          minutes: 5,
          floodDepthM: 0.06,
          risk: 0.8),
      RouteEdge(
          id: 'e_stadium_bypass',
          from: 'shelter_stadium',
          to: 'n_bypass',
          mode: 'walk',
          km: 0.54,
          minutes: 7,
          floodDepthM: 0.12,
          risk: 1.3),
      RouteEdge(
          id: 'e_bypass_college',
          from: 'n_bypass',
          to: 'shelter_college',
          mode: 'walk',
          km: 0.94,
          minutes: 11,
          floodDepthM: 0.08,
          risk: 1.0),
      RouteEdge(
          id: 'e_house_station_flooded',
          from: 'house',
          to: 'n_station',
          mode: 'walk',
          km: 0.68,
          minutes: 11,
          floodDepthM: 0.38,
          risk: 4.1),
      RouteEdge(
          id: 'e_kazi_bypass_damaged',
          from: 'n_kazi',
          to: 'n_bypass',
          mode: 'walk',
          km: 0.72,
          minutes: 11,
          floodDepthM: 0.28,
          risk: 3.6),
    ],
    hazards: const [
      SimHazardSegment(
        id: 'hz_1',
        edgeId: 'e_house_jubilee_blocked',
        name: 'Old Hospital–Jubilee Link (Blocked)',
        type: HazardRoadType.blocked,
        simulatedDepthM: 1.35,
        description:
            'Completely submerged & washed out (>1.3m simulated depth). Impassable.',
        points: [
          (lat: 25.0662, lng: 91.3982),
          (lat: 25.0715, lng: 91.3968),
        ],
      ),
      SimHazardSegment(
        id: 'hz_2',
        edgeId: 'e_bazar_north_blocked',
        name: 'Surma Riverbank Approach (Blocked)',
        type: HazardRoadType.blocked,
        simulatedDepthM: 1.40,
        description: 'Bridge approach submerged by Surma overflow. Closed.',
        points: [
          (lat: 25.0694, lng: 91.4018),
          (lat: 25.0736, lng: 91.4024),
        ],
      ),
      SimHazardSegment(
        id: 'hz_3',
        edgeId: 'e_house_bazar',
        name: 'Alfat Square Main Road (Flooded)',
        type: HazardRoadType.flooded,
        simulatedDepthM: 0.40,
        description:
            'Knee-deep floodwater (~0.40m simulated) slowing foot traffic.',
        points: [
          (lat: 25.0662, lng: 91.3982),
          (lat: 25.0694, lng: 91.4018),
        ],
      ),
      SimHazardSegment(
        id: 'hz_4',
        edgeId: 'e_bazar_kazi',
        name: 'Kazi Point Market Stretch (Flooded)',
        type: HazardRoadType.flooded,
        simulatedDepthM: 0.42,
        description:
            'Fast-flowing stormwater (~0.42m simulated) across intersection.',
        points: [
          (lat: 25.0694, lng: 91.4018),
          (lat: 25.0706, lng: 91.4062),
        ],
      ),
      SimHazardSegment(
        id: 'hz_5',
        edgeId: 'e_house_station_flooded',
        name: 'South Link Road (Flooded)',
        type: HazardRoadType.flooded,
        simulatedDepthM: 0.38,
        description: 'Standing floodwater (~0.38m simulated) over low road.',
        points: [
          (lat: 25.0662, lng: 91.3982),
          (lat: 25.0612, lng: 91.4015),
        ],
      ),
      SimHazardSegment(
        id: 'hz_6',
        edgeId: 'e_kazi_bypass_damaged',
        name: 'East Feeder Culvert (Damaged)',
        type: HazardRoadType.damaged,
        simulatedDepthM: 0.28,
        description:
            'Road shoulder eroded & cracked; difficult to traverse.',
        points: [
          (lat: 25.0706, lng: 91.4062),
          (lat: 25.0648, lng: 91.4086),
        ],
      ),
    ],
    riskZones: const [
      SimRiskZone(
        id: 'rz_high',
        label: 'High Flood Risk (Surma Basin)',
        level: 'high',
        polygon: [
          (lat: 25.0745, lng: 91.3955),
          (lat: 25.0745, lng: 91.4050),
          (lat: 25.0675, lng: 91.4050),
          (lat: 25.0675, lng: 91.3955),
        ],
      ),
      SimRiskZone(
        id: 'rz_mod',
        label: 'Moderate Flood Risk',
        level: 'moderate',
        polygon: [
          (lat: 25.0675, lng: 91.3960),
          (lat: 25.0675, lng: 91.4065),
          (lat: 25.0620, lng: 91.4065),
          (lat: 25.0620, lng: 91.3960),
        ],
      ),
    ],
    dynamicClosureEdgeId: 'e_bazar_kazi',
  );

  /// May 2022 — Sylhet Early Flash Flood Reconstruction (2nd scenario option).
  static final HistoricalFloodScenario sylhetMay2022 = HistoricalFloodScenario(
    id: 'sylhet_2022',
    title: 'May 2022 Sylhet Flash Flood',
    dateLabel: 'May 19, 2022',
    locationLabel: 'Sylhet City, Bangladesh',
    severityLabel: 'FLASH FLOOD ALERT',
    summary:
        'Pre-monsoon Surma river surge flooded low-lying wards of Sylhet. Residents must evacuate to elevated school and college shelters while avoiding submerged riverfront roads.',
    historicalSources: const [
      (
        org: 'UNOSAT',
        title: 'Satellite Flood Assessment FL20220525BGD',
        url:
            'https://unosat.org/static/unosat_filesystem/3306/UNOSAT_Assessment_Report_FL20220525BGD_Bangladesh_24062022.pdf',
      ),
    ],
    houseLat: 24.8949,
    houseLng: 91.8687,
    houseFloodPolygon: const [
      (lat: 24.8965, lng: 91.8668),
      (lat: 24.8965, lng: 91.8706),
      (lat: 24.8933, lng: 91.8706),
      (lat: 24.8933, lng: 91.8668),
    ],
    shelters: const [
      SimShelter(
        id: 'syl_mc',
        code: 'S1',
        name: 'MC College Elevated Shelter (Sim)',
        nameBn: 'এমসি কলেজ উঁচু আশ্রয়কেন্দ্র',
        lat: 24.9012,
        lng: 91.8825,
        capacity: 500,
        occupied: 290,
        elevationNote: 'Hilltop campus above Surma flood level',
        isVerifiedHistorical: false,
      ),
      SimShelter(
        id: 'syl_pilot',
        code: 'S2',
        name: 'Govt. Pilot School Shelter (Sim)',
        nameBn: 'সরকারি পাইলট স্কুল আশ্রয়কেন্দ্র',
        lat: 24.8910,
        lng: 91.8768,
        capacity: 300,
        occupied: 210,
        elevationNote: 'Multi-story school building',
        isVerifiedHistorical: false,
      ),
      SimShelter(
        id: 'syl_osmani',
        code: 'S3',
        name: 'Osmani Medical Relief Point (Sim)',
        nameBn: 'ওসমানী মেডিকেল ত্রাণ কেন্দ্র',
        lat: 24.9015,
        lng: 91.8562,
        capacity: 400,
        occupied: 265,
        elevationNote: 'Elevated hospital compound',
        isVerifiedHistorical: false,
      ),
    ],
    nodes: const [
      RouteNode(
          id: 'house', name: 'Trapped House', lat: 24.8949, lng: 91.8687),
      RouteNode(
          id: 'n_zinda', name: 'Zindabazar Point', lat: 24.8976, lng: 91.8732),
      RouteNode(
          id: 'n_subhani',
          name: 'Subhanighat Rd',
          lat: 24.8932,
          lng: 91.8798),
      RouteNode(
          id: 'n_amber', name: 'Ambarkhana Hill Rd', lat: 24.9035, lng: 91.8695),
      RouteNode(
          id: 'syl_mc',
          name: 'MC College Elevated Shelter (Sim)',
          lat: 24.9012,
          lng: 91.8825),
      RouteNode(
          id: 'syl_pilot',
          name: 'Govt. Pilot School Shelter (Sim)',
          lat: 24.8910,
          lng: 91.8768),
      RouteNode(
          id: 'syl_osmani',
          name: 'Osmani Medical Relief Point (Sim)',
          lat: 24.9015,
          lng: 91.8562),
    ],
    edges: const [
      RouteEdge(
          id: 's_house_zinda',
          from: 'house',
          to: 'n_zinda',
          mode: 'walk',
          km: 0.56,
          minutes: 8,
          floodDepthM: 0.36,
          risk: 4.0),
      RouteEdge(
          id: 's_zinda_mc',
          from: 'n_zinda',
          to: 'syl_mc',
          mode: 'walk',
          km: 1.05,
          minutes: 14,
          floodDepthM: 0.30,
          risk: 3.4),
      RouteEdge(
          id: 's_house_amber',
          from: 'house',
          to: 'n_amber',
          mode: '4x4',
          km: 0.98,
          minutes: 5,
          floodDepthM: 0.08,
          risk: 1.0),
      RouteEdge(
          id: 's_amber_mc',
          from: 'n_amber',
          to: 'syl_mc',
          mode: '4x4',
          km: 1.38,
          minutes: 6,
          floodDepthM: 0.05,
          risk: 0.8),
      RouteEdge(
          id: 's_amber_osmani',
          from: 'n_amber',
          to: 'syl_osmani',
          mode: 'walk',
          km: 1.36,
          minutes: 15,
          floodDepthM: 0.08,
          risk: 1.1),
      RouteEdge(
          id: 's_house_osmani_blocked',
          from: 'house',
          to: 'syl_osmani',
          mode: 'walk',
          km: 1.45,
          minutes: 20,
          floodDepthM: 1.30,
          risk: 9.5), // BLOCKED
      RouteEdge(
          id: 's_house_pilot',
          from: 'house',
          to: 'syl_pilot',
          mode: 'walk',
          km: 0.94,
          minutes: 13,
          floodDepthM: 0.35,
          risk: 3.8),
      RouteEdge(
          id: 's_zinda_subhani',
          from: 'n_zinda',
          to: 'n_subhani',
          mode: 'walk',
          km: 0.82,
          minutes: 10,
          floodDepthM: 0.22,
          risk: 2.2),
      RouteEdge(
          id: 's_subhani_pilot',
          from: 'n_subhani',
          to: 'syl_pilot',
          mode: 'walk',
          km: 0.38,
          minutes: 5,
          floodDepthM: 0.15,
          risk: 1.4),
      RouteEdge(
          id: 's_subhani_mc',
          from: 'n_subhani',
          to: 'syl_mc',
          mode: 'walk',
          km: 0.95,
          minutes: 12,
          floodDepthM: 0.20,
          risk: 2.0),
    ],
    hazards: const [
      SimHazardSegment(
        id: 'shz_1',
        edgeId: 's_house_osmani_blocked',
        name: 'Keane Bridge Approach (Blocked)',
        type: HazardRoadType.blocked,
        simulatedDepthM: 1.30,
        description: 'Surma river overflow; completely impassable.',
        points: [
          (lat: 24.8949, lng: 91.8687),
          (lat: 24.9015, lng: 91.8562),
        ],
      ),
      SimHazardSegment(
        id: 'shz_2',
        edgeId: 's_house_zinda',
        name: 'Zindabazar Main Rd (Flooded)',
        type: HazardRoadType.flooded,
        simulatedDepthM: 0.36,
        description: 'Knee-deep floodwater (~0.36m simulated).',
        points: [
          (lat: 24.8949, lng: 91.8687),
          (lat: 24.8976, lng: 91.8732),
        ],
      ),
      SimHazardSegment(
        id: 'shz_3',
        edgeId: 's_house_pilot',
        name: 'Bandarbazar Stretch (Damaged)',
        type: HazardRoadType.damaged,
        simulatedDepthM: 0.35,
        description: 'Road surface damaged with standing water.',
        points: [
          (lat: 24.8949, lng: 91.8687),
          (lat: 24.8910, lng: 91.8768),
        ],
      ),
    ],
    riskZones: const [
      SimRiskZone(
        id: 'srz_high',
        label: 'High Flood Risk (Surma Bank)',
        level: 'high',
        polygon: [
          (lat: 24.8965, lng: 91.8560),
          (lat: 24.8965, lng: 91.8740),
          (lat: 24.8895, lng: 91.8740),
          (lat: 24.8895, lng: 91.8560),
        ],
      ),
    ],
    dynamicClosureEdgeId: 's_zinda_mc',
  );
}
