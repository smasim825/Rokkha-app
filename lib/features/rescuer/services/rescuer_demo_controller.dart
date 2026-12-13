import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/demo_rescuer_repository.dart';
import '../models/field_report.dart';
import '../models/ops_map_marker.dart';
import '../models/rescue_mission.dart';
import '../models/rescue_team.dart';

class RescuerDemoController extends ChangeNotifier {
  RescuerDemoController() {
    _team = DemoRescuerRepository.initialTeam();
    _activeMission = DemoRescuerRepository.initialActiveMission();
    _incomingMissions = DemoRescuerRepository.initialIncomingMissions();
    _historyMissions = DemoRescuerRepository.initialHistoryMissions();
    _markers = DemoRescuerRepository.initialMapMarkers();
    _reports = DemoRescuerRepository.initialFieldReports();
    _teamLat = _team.baseLat;
    _teamLng = _team.baseLng;
    _lastGpsUpdate = DateTime.now();
  }

  int _tabIndex = 0;
  int get tabIndex => _tabIndex;

  bool _isOffline = false;
  bool get isOffline => _isOffline;

  bool _gpsSimulationEnabled = false;
  bool get gpsSimulationEnabled => _gpsSimulationEnabled;

  bool _useSafestRoute = true;
  bool get useSafestRoute => _useSafestRoute;

  late RescueTeamProfile _team;
  RescueTeamProfile get team => _team;

  DemoMission? _activeMission;
  DemoMission? get activeMission => _activeMission;

  late List<DemoMission> _incomingMissions;
  List<DemoMission> get incomingMissions => List.unmodifiable(_incomingMissions);

  late List<DemoMission> _historyMissions;
  List<DemoMission> get historyMissions => List.unmodifiable(_historyMissions);

  late List<OpsMapMarker> _markers;
  List<OpsMapMarker> get markers => List.unmodifiable(_markers);

  late List<FieldReport> _reports;
  List<FieldReport> get reports => List.unmodifiable(_reports);

  final Set<OpsMarkerKind> _enabledFilters = {
    OpsMarkerKind.sos,
    OpsMarkerKind.victimGroup,
    OpsMarkerKind.floodedRoad,
    OpsMarkerKind.blockedRoad,
    OpsMarkerKind.shelter,
    OpsMarkerKind.otherTeam,
  };
  Set<OpsMarkerKind> get enabledFilters => Set.unmodifiable(_enabledFilters);

  late double _teamLat;
  late double _teamLng;
  double get teamLat => _teamLat;
  double get teamLng => _teamLng;
  double _gpsAccuracyM = 8.5;
  double get gpsAccuracyM => _gpsAccuracyM;
  DateTime _lastGpsUpdate = DateTime.now();
  DateTime get lastGpsUpdate => _lastGpsUpdate;

  Timer? _gpsTimer;
  int _gpsTick = 0;
  int _reportSeq = 1046;
  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  double? _customTargetLat;
  double? _customTargetLng;
  String? _customTargetLabel;

  double? get targetLat => _customTargetLat ?? _activeMission?.lat;
  double? get targetLng => _customTargetLng ?? _activeMission?.lng;
  String? get targetLabel => _customTargetLabel ?? _activeMission?.locationName;

  void openMapForTarget({
    required double lat,
    required double lng,
    required String label,
  }) {
    _customTargetLat = lat;
    _customTargetLng = lng;
    _customTargetLabel = label;
    _tabIndex = 1;
    notifyListeners();
  }

  void clearStatusMessage() {
    _statusMessage = null;
  }

  void setTabIndex(int index) {
    if (_tabIndex == index) return;
    _tabIndex = index.clamp(0, 3);
    notifyListeners();
  }

  void toggleFilter(OpsMarkerKind kind) {
    if (_enabledFilters.contains(kind)) {
      _enabledFilters.remove(kind);
    } else {
      _enabledFilters.add(kind);
    }
    notifyListeners();
  }

  void setRoutePreference({required bool safest}) {
    _useSafestRoute = safest;
    notifyListeners();
  }

  void toggleOfflineMode() {
    _isOffline = !_isOffline;
    if (!_isOffline) {
      final pendingCount =
          _reports.where((r) => r.status == ReportStatus.pendingSync).length;
      if (pendingCount > 0) {
        _reports = _reports
            .map((r) => r.status == ReportStatus.pendingSync
                ? r.copyWith(status: ReportStatus.submitted)
                : r)
            .toList();
        _statusMessage =
            'Back online: synced $pendingCount pending field report(s).';
      } else {
        _statusMessage = 'Back online: demo sync active.';
      }
    } else {
      _statusMessage =
          'Offline mode enabled: new reports will queue as PENDING_SYNC.';
    }
    notifyListeners();
  }

  void syncPendingReports() {
    if (_isOffline) return;
    final pendingCount =
        _reports.where((r) => r.status == ReportStatus.pendingSync).length;
    if (pendingCount == 0) return;
    _reports = _reports
        .map((r) => r.status == ReportStatus.pendingSync
            ? r.copyWith(status: ReportStatus.submitted)
            : r)
        .toList();
    _statusMessage = 'Synced $pendingCount queued report(s).';
    notifyListeners();
  }

  void toggleGpsSimulation() {
    _gpsSimulationEnabled = !_gpsSimulationEnabled;
    _gpsTimer?.cancel();
    if (_gpsSimulationEnabled) {
      _gpsTimer = Timer.periodic(const Duration(seconds: 3), (_) {
        _gpsTick++;
        _teamLat = _team.baseLat + math.sin(_gpsTick * 0.6) * 0.0018;
        _teamLng = _team.baseLng + math.cos(_gpsTick * 0.6) * 0.0022;
        _gpsAccuracyM = 6.0 + (_gpsTick % 5) * 1.2;
        _lastGpsUpdate = DateTime.now();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void toggleGpsSharing() {
    _team = _team.copyWith(gpsSharingEnabled: !_team.gpsSharingEnabled);
    notifyListeners();
  }

  // ==========================================
  // MISSION LIFECYCLE
  // ==========================================

  void acceptMission(String missionId) {
    if (_activeMission != null && _activeMission!.missionId == missionId) {
      _activeMission =
          _activeMission!.copyWith(status: DemoMissionStatus.accepted);
      _team = _team.copyWith(status: TeamOperationalStatus.busy);
      _customTargetLat = _activeMission!.lat;
      _customTargetLng = _activeMission!.lng;
      _customTargetLabel = _activeMission!.locationName;
      _tabIndex = 1; // Open Map with path immediately after accepting
      notifyListeners();
      return;
    }

    final idx = _incomingMissions.indexWhere((m) => m.missionId == missionId);
    if (idx != -1) {
      if (_activeMission != null && _activeMission!.status.isActive) {
        _statusMessage =
            'Complete or release active mission ${_activeMission!.missionId} first.';
        notifyListeners();
        return;
      }
      final picked = _incomingMissions.removeAt(idx);
      _activeMission = picked.copyWith(status: DemoMissionStatus.accepted);
      _team = _team.copyWith(status: TeamOperationalStatus.busy);
      _customTargetLat = _activeMission!.lat;
      _customTargetLng = _activeMission!.lng;
      _customTargetLabel = _activeMission!.locationName;
      _tabIndex = 1; // Open Map with path immediately after accepting
      _statusMessage = 'Accepted mission ${picked.missionId}.';
      notifyListeners();
    }
  }

  void rejectMission(String missionId, {String? reason}) {
    if (_activeMission != null && _activeMission!.missionId == missionId) {
      final rejected = _activeMission!.copyWith(
        status: DemoMissionStatus.rejected,
        notes: reason ?? _activeMission!.notes,
        completedAt: DateTime.now(),
      );
      _historyMissions = [rejected, ..._historyMissions];
      _activeMission = null;
      _team = _team.copyWith(status: TeamOperationalStatus.available);
      _statusMessage = 'Mission $missionId rejected.';
      notifyListeners();
      return;
    }

    final idx = _incomingMissions.indexWhere((m) => m.missionId == missionId);
    if (idx != -1) {
      final rejected = _incomingMissions.removeAt(idx).copyWith(
            status: DemoMissionStatus.rejected,
            notes: reason,
            completedAt: DateTime.now(),
          );
      _historyMissions = [rejected, ..._historyMissions];
      _statusMessage = 'Incoming assignment $missionId rejected.';
      notifyListeners();
    }
  }

  void startNavigation(String missionId) {
    if (_activeMission?.missionId != missionId) return;
    _activeMission =
        _activeMission!.copyWith(status: DemoMissionStatus.enRoute);
    _team = _team.copyWith(status: TeamOperationalStatus.busy);
    _tabIndex = 1; // Switch to Operations Map
    notifyListeners();
  }

  void markArrived(String missionId) {
    if (_activeMission?.missionId != missionId) return;
    _activeMission =
        _activeMission!.copyWith(status: DemoMissionStatus.onSite);
    _team = _team.copyWith(status: TeamOperationalStatus.onSite);
    notifyListeners();
  }

  void completeMission(
    String missionId, {
    required int rescuedCount,
    int stillNeedsHelp = 0,
    String? note,
  }) {
    if (_activeMission?.missionId != missionId) return;
    final done = _activeMission!.copyWith(
      status: DemoMissionStatus.rescued,
      rescuedCount: rescuedCount,
      stillNeedsHelp: stillNeedsHelp,
      notes: note?.trim().isNotEmpty == true ? note!.trim() : _activeMission!.notes,
      completedAt: DateTime.now(),
    );
    _historyMissions = [done, ..._historyMissions];
    _activeMission = null;
    _team = _team.copyWith(status: TeamOperationalStatus.returning);
    _statusMessage =
        'Mission $missionId marked RESCUED ($rescuedCount rescued).';
    notifyListeners();
  }

  // ==========================================
  // TEAM READINESS
  // ==========================================

  String? setTeamStatus(TeamOperationalStatus next) {
    if (next == TeamOperationalStatus.available &&
        _activeMission != null &&
        (_activeMission!.status == DemoMissionStatus.accepted ||
            _activeMission!.status == DemoMissionStatus.enRoute ||
            _activeMission!.status == DemoMissionStatus.onSite)) {
      return 'Cannot set AVAILABLE while mission ${_activeMission!.missionId} is active.';
    }
    _team = _team.copyWith(status: next);
    notifyListeners();
    return null;
  }

  void toggleCapability(String key) {
    final updated = Map<String, bool>.from(_team.capabilities);
    updated[key] = !(updated[key] ?? false);
    _team = _team.copyWith(capabilities: updated);
    notifyListeners();
  }

  void toggleEquipment(String id) {
    final updated = _team.equipment
        .map((e) => e.id == id ? e.copyWith(available: !e.available) : e)
        .toList();
    _team = _team.copyWith(equipment: updated);
    notifyListeners();
  }

  void toggleMemberAvailability(String id) {
    final updated = _team.members
        .map((m) => m.id == id ? m.copyWith(available: !m.available) : m)
        .toList();
    _team = _team.copyWith(members: updated);
    notifyListeners();
  }

  // ==========================================
  // FIELD REPORTS
  // ==========================================

  FieldReport submitReport({
    required ReportCategory category,
    required String location,
    required ReportSeverity severity,
    required String description,
    double? lat,
    double? lng,
    String? simulatedPhotoName,
  }) {
    final id = 'REP-${_reportSeq++}';
    final status =
        _isOffline ? ReportStatus.pendingSync : ReportStatus.submitted;
    final report = FieldReport(
      id: id,
      category: category,
      location: location.trim(),
      severity: severity,
      description: description.trim(),
      status: status,
      createdAt: DateTime.now(),
      lat: lat ?? _teamLat,
      lng: lng ?? _teamLng,
      simulatedPhotoName: simulatedPhotoName,
    );
    _reports = [report, ..._reports];
    _statusMessage = _isOffline
        ? 'Saved $id locally as PENDING_SYNC.'
        : 'Submitted report $id.';
    notifyListeners();
    return report;
  }

  void updateReportStatus(String id, ReportStatus next) {
    _reports = _reports
        .map((r) => r.id == id ? r.copyWith(status: next) : r)
        .toList();
    notifyListeners();
  }

  @override
  void dispose() {
    _gpsTimer?.cancel();
    super.dispose();
  }
}
