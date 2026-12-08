import 'package:flutter_test/flutter_test.dart';
import 'package:rokkha_mobile/data/models/flood_simulation_scenario.dart';
import 'package:rokkha_mobile/data/services/optimal_route_engine.dart';

void main() {
  group('OptimalRouteEngine', () {
    test('returns 2 to 4 routes and ranks Shortest Distance vs Least Risk', () {
      final graph = OptimalRouteEngine.buildCorridorGraph(
        originLat: 23.8103,
        originLng: 90.4125,
        shelterLat: 23.8243,
        shelterLng: 90.4245,
        shelterName: 'Primary School Shelter',
      );

      final shortest = OptimalRouteEngine.findRoutes(
        nodes: graph.nodes,
        edges: graph.edges,
        originId: 'origin',
        destinationId: 'shelter',
        strategy: RouteStrategy.shortestDistance,
      );
      expect(shortest.length, inInclusiveRange(2, 4));
      for (var i = 1; i < shortest.length; i++) {
        expect(shortest[i].totalKm, greaterThanOrEqualTo(shortest[i - 1].totalKm));
      }

      final safest = OptimalRouteEngine.findRoutes(
        nodes: graph.nodes,
        edges: graph.edges,
        originId: 'origin',
        destinationId: 'shelter',
        strategy: RouteStrategy.leastRisk,
      );
      expect(safest.length, inInclusiveRange(2, 4));
      for (var i = 1; i < safest.length; i++) {
        expect(safest[i].totalRisk, greaterThanOrEqualTo(safest[i - 1].totalRisk));
      }
      expect(safest.first.totalRisk, lessThanOrEqualTo(shortest.first.totalRisk));
    });

    test('returns 0 routes when extreme water/road blocks all corridors', () {
      final graph = OptimalRouteEngine.buildCorridorGraph(
        originLat: 23.8103,
        originLng: 90.4125,
        shelterLat: 23.8243,
        shelterLng: 90.4245,
        shelterName: 'Primary School Shelter',
      );

      final blocked = OptimalRouteEngine.findRoutes(
        nodes: graph.nodes,
        edges: graph.edges,
        originId: 'origin',
        destinationId: 'shelter',
        strategy: RouteStrategy.leastRisk,
        conditions: const RouteConditions(
          extraWaterDepthM: 1.5,
          blockFloodedRoads: true,
          blockHighRiskSegments: true,
          allowBoats: false,
        ),
      );
      expect(blocked, isEmpty);
    });

    test('Sunamganj June 2022 scenario computes distinct Option A and B avoiding blocked roads', () {
      final scenario = HistoricalFloodScenarios.sunamganjJune2022;
      final blockedIds = scenario.hazards
          .where((h) => h.type == HazardRoadType.blocked)
          .map((h) => h.edgeId)
          .toSet();

      for (final shelter in scenario.shelters) {
        final cmp = scenario.computeComparison(shelterId: shelter.id);
        expect(cmp.safest, isNotNull);
        expect(cmp.shortest, isNotNull);

        for (final e in cmp.safest!.option.edges) {
          expect(blockedIds.contains(e.id), isFalse);
        }
        for (final e in cmp.shortest!.option.edges) {
          expect(blockedIds.contains(e.id), isFalse);
        }
        expect(
          cmp.safest!.option.totalRisk,
          lessThanOrEqualTo(cmp.shortest!.option.totalRisk),
        );
      }
    });
  });
}
