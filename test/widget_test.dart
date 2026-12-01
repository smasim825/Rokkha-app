import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:rokkha_mobile/core/utils/formatters.dart';
import 'package:rokkha_mobile/data/models/alert.dart';
import 'package:rokkha_mobile/data/models/family_chat.dart';
import 'package:rokkha_mobile/data/models/geospatial.dart';
import 'package:rokkha_mobile/data/models/prediction.dart';
import 'package:rokkha_mobile/data/services/geo_data_service.dart';
import 'package:rokkha_mobile/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Formatters', () {
    test('enforces >95% and <1% probability display rules', () {
      expect(Formatters.probability(null, false), 'No data');
      expect(Formatters.probability(0.97, false), 'more than 95%');
      expect(Formatters.probability(0.97, true), '৯৫%-এর বেশি');
      expect(Formatters.probability(0.004, false), '<1%');
      expect(Formatters.probability(0.42, false), '42%');
      expect(Formatters.probability(0.42, true), '৪২%');
    });

    test('converts digits to Bengali', () {
      expect(Formatters.toBnNum('2026-11-30'), '২০২৬-১১-৩০');
    });
  });

  group('Models', () {
    test('parses DistrictPrediction from API JSON', () {
      final pred = DistrictPrediction.fromJson({
        'pcode': 'BD3026',
        'name': 'Dhaka',
        'division': 'Dhaka',
        'target_date': '2024-08-22',
        'status': 'predicted',
        'probability': 0.72,
        'alert_level': 'alert',
        'features': {'rain_1d': 45.2, 'rain_3d': 120.0},
      });
      expect(pred.pcode, 'BD3026');
      expect(pred.alertLevel, 'alert');
      expect(pred.rain3d, 120.0);
    });

    test('parses AlertItem with assets_at_risk', () {
      final alert = AlertItem.fromJson({
        'alert_id': 'a1',
        'level': 'watch',
        'district': {'pcode': 'BD6091', 'name': 'Sylhet', 'division': 'Sylhet'},
        'target_date': '2024-06-19',
        'probability': 0.38,
        'message': 'Watch issued',
        'issued_at': '2024-06-19T00:00:00Z',
        'assets_at_risk': {
          'total': {'assets': 10, 'occupancy': 500, 'replacement_value_bdt': 1000000},
          'with_observed_flooding': {'assets': 2, 'occupancy': 100, 'replacement_value_bdt': 200000},
          'with_modelled_hazard_10yr': {'assets': 4, 'occupancy': 200, 'replacement_value_bdt': 400000},
          'assets': [],
        },
      });
      expect(alert.districtName, 'Sylhet');
      expect(alert.assetsAtRisk?.total.assets, 10);
      expect(alert.assetsAtRisk?.withModelledHazard10yr.assets, 4);
    });

    test('parses PointFloodCheck', () {
      final check = PointFloodCheck.fromJson({
        'district': {'pcode': 'BD3026', 'name': 'Dhaka', 'division': 'Dhaka'},
        'cell': {'times_observed': 12, 'times_flooded': 1, 'permanent_water': false},
      });
      expect(check.district?.name, 'Dhaka');
      expect(check.cell?.timesFlooded, 1);
    });
    test('parses FamilyGroup and ActiveSosRecord', () {
      final group = FamilyGroup.fromJson({
        'id': 'g1',
        'name': 'Rahman Family',
        'created_by': 'u1',
        'invite_code': 'RK-ABC123',
        'stream_channel_type': 'messaging',
        'stream_channel_id': 'family_g1',
        'my_role': 'admin',
        'members': [
          {'user_id': 'u1', 'name': 'Alice', 'role': 'admin'},
        ],
      });
      expect(group.cid, 'messaging:family_g1');
      expect(group.isAdmin, isTrue);
      expect(group.members.length, 1);

      final sos = ActiveSosRecord.fromJson({
        'id': 's1',
        'user_id': 'u1',
        'user_name': 'Alice',
        'is_mine': true,
        'sos_state': 'ACTIVE',
        'location_label': 'Dhaka (23.81030, 90.41250)',
        'location': {
          'type': 'Point',
          'coordinates': [90.4125, 23.8103],
        },
      });
      expect(sos.hasCoordinates, isTrue);
      expect(sos.lat, 23.8103);
      expect(sos.lng, 90.4125);
    });
  });

  group('GeoDataService', () {
    test('loads all 64 districts and locates Dhaka point', () async {
      final geo = GeoDataService();
      final districts = await geo.loadDistricts();
      expect(districts.length, 64);

      final dhaka = geo.findByPoint(const LatLng(23.8103, 90.4125));
      expect(dhaka, isNotNull);
      expect(dhaka!.name, 'Dhaka');
    });
  });

  testWidgets('RokkhaApp renders navigation and EN/BN toggle', (tester) async {
    await tester.pumpWidget(const RokkhaApp());
    await tester.pump();

    expect(find.text('বাং / EN'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('SOS'), findsOneWidget);
    expect(find.text('Family'), findsOneWidget);
    expect(find.text('Shelters'), findsOneWidget);
  });
}
