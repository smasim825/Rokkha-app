import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config/api_config.dart';
import '../core/i18n/app_strings.dart';
import '../core/utils/formatters.dart';
import '../data/models/alert.dart';
import '../data/models/auth.dart';
import '../data/models/emergency_request.dart';
import '../data/models/family_chat.dart';
import '../data/models/prediction.dart';
import '../data/models/rescue_assignment.dart';
import '../data/services/api_client.dart';
import '../data/services/auth_service.dart';
import '../data/services/chat_notification_service.dart';
import '../data/services/emergency_request_service.dart';
import '../data/services/family_chat_service.dart';
import '../data/services/geo_data_service.dart';
import '../data/services/location_service.dart';
import '../data/services/rescuer_service.dart';
import '../data/services/rokkha_api_service.dart';
import '../data/services/sos_platform_bridge.dart';
import '../data/services/stream_chat_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    RokkhaApiService? api,
    AuthService? auth,
    GeoDataService? geo,
    LocationService? location,
    FamilyChatService? familyChat,
    StreamChatService? streamChat,
    ChatNotificationService? chatNotifications,
    RescuerService? rescuer,
    EmergencyRequestService? emergencyRequests,
  })  : api = api ?? RokkhaApiService(),
        auth = auth ?? AuthService(),
        geo = geo ?? GeoDataService(),
        location = location ?? LocationService(),
        familyChat = familyChat ?? FamilyChatService(),
        streamChat = streamChat ?? StreamChatService(),
        chatNotifications = chatNotifications ?? ChatNotificationService(),
        emergencyRequests = emergencyRequests ?? EmergencyRequestService() {
    this.rescuer = rescuer ?? RescuerService(auth: this.auth);
    _targetDate = Formatters.dhakaToday();
    this.streamChat.onNotificationEvent = _handleIncomingChatEvent;
  }

  final RokkhaApiService api;
  final AuthService auth;
  final GeoDataService geo;
  final LocationService location;
  final FamilyChatService familyChat;
  final StreamChatService streamChat;
  final ChatNotificationService chatNotifications;
  final EmergencyRequestService emergencyRequests;
  late final RescuerService rescuer;
  final SosPlatformBridge sosBridge = SosPlatformBridge();

  static const _lastEmergencyReqIdKey = 'rokkha_last_emergency_request_id';
  EmergencyRequestModel? _myEmergencyRequest;
  EmergencyRequestModel? get myEmergencyRequest => _myEmergencyRequest;
  String? _myEmergencyRequestId;
  String? get myEmergencyRequestId => _myEmergencyRequestId;
  bool _isEmergencyReqLoading = false;
  bool get isEmergencyReqLoading => _isEmergencyReqLoading;
  String? _emergencyReqError;
  String? get emergencyReqError => _emergencyReqError;

  List<EmergencyRequestModel> _teamEmergencyRequests = const [];
  List<EmergencyRequestModel> get teamEmergencyRequests =>
      _teamEmergencyRequests;
  bool _isTeamRequestsLoading = false;
  bool get isTeamRequestsLoading => _isTeamRequestsLoading;
  String? _teamRequestsError;
  String? get teamRequestsError => _teamRequestsError;
  String _activeTeamId = 'team_alpha';
  String get activeTeamId => _activeTeamId;

  List<RescueAssignment> _rescueAssignments = const [];
  List<RescueAssignment> get rescueAssignments => _rescueAssignments;
  List<RescueNotification> _rescueNotifications = const [];
  List<RescueNotification> get rescueNotifications => _rescueNotifications;
  bool _isRescuerLoading = false;
  bool get isRescuerLoading => _isRescuerLoading;
  bool _isRescuerBusy = false;
  bool get isRescuerBusy => _isRescuerBusy;
  String? _rescuerError;
  String? get rescuerError => _rescuerError;
  final Set<String> _seenRescueNotifIds = {};
  Timer? _rescuerPollTimer;

  String? _activeChatChannelId;
  void setActiveChatChannel(String? channelId) {
    _activeChatChannelId = channelId;
  }

  static const _langPrefKey = 'rokkha_lang_bn';
  static const _shakePrefKey = 'rokkha_shake_sos_enabled';
  static const _bgShakePrefKey = 'rokkha_android_bg_shake_enabled';
  static const _pendingSosKey = 'rokkha_pending_sos_v1';
  static const _shakeSensKey = 'rokkha_shake_sensitivity';
  static const _countdownKey = 'rokkha_sos_countdown_sec';
  static const _locSharingKey = 'rokkha_location_sharing_enabled';
  static const _notifFloodKey = 'rokkha_notif_flood';
  static const _notifSosKey = 'rokkha_notif_sos';
  static const _notifRescueKey = 'rokkha_notif_rescue';
  static const _notifCommunityKey = 'rokkha_notif_community';

  bool _isBn = false;
  bool get isBn => _isBn;
  AppStrings get s => AppStrings(_isBn);

  bool _isShakeEnabled = true;
  bool get isShakeEnabled => _isShakeEnabled;

  bool _isBgShakeEnabled = false;
  bool get isBgShakeEnabled => _isBgShakeEnabled;

  bool _hasPendingOfflineSos = false;
  bool get hasPendingOfflineSos => _hasPendingOfflineSos;

  String _shakeSensitivity = 'medium'; // 'low' | 'medium' | 'high'
  String get shakeSensitivity => _shakeSensitivity;
  double get shakeThreshold => switch (_shakeSensitivity) {
        'low' => 22.0,
        'high' => 10.0,
        _ => 15.0,
      };

  int _sosCountdownSeconds = 5;
  int get sosCountdownSeconds => _sosCountdownSeconds;

  bool _locationSharingEnabled = true;
  bool get locationSharingEnabled => _locationSharingEnabled;

  bool _notifFloodWarnings = true;
  bool get notifFloodWarnings => _notifFloodWarnings;

  bool _notifFamilySos = true;
  bool get notifFamilySos => _notifFamilySos;

  bool _notifRescueUpdates = true;
  bool get notifRescueUpdates => _notifRescueUpdates;

  bool _notifCommunitySafety = true;
  bool get notifCommunitySafety => _notifCommunitySafety;

  late String _targetDate;
  String get targetDate => _targetDate;

  int _navIndex = 0;
  int get navIndex => _navIndex;

  bool _isBackendHealthy = false;
  bool get isBackendHealthy => _isBackendHealthy;

  bool _isLoadingForecast = true;
  bool get isLoadingForecast => _isLoadingForecast;

  String? _forecastError;
  String? get forecastError => _forecastError;

  List<DistrictPrediction> _predictions = const [];
  List<DistrictPrediction> get predictions => _predictions;

  Map<String, DistrictPrediction> get predictionByPcode => {
        for (final p in _predictions) p.pcode: p,
      };

  List<AlertItem> _alerts = const [];
  List<AlertItem> get alerts => _alerts;

  List<Announcement> _announcements = const [];
  List<Announcement> get announcements => _announcements;

  List<DistrictGeo> _districts = const [];
  List<DistrictGeo> get districts => _districts;

  AccountUser? _currentUser;
  AccountUser? get currentUser => _currentUser;

  LocationReport? _locationReport;
  LocationReport? get locationReport => _locationReport;

  String? _pendingMapDistrictPcode;
  String? get pendingMapDistrictPcode => _pendingMapDistrictPcode;

  List<FamilyGroup> _familyGroups = const [];
  List<FamilyGroup> get familyGroups => _familyGroups;

  List<FamilyInvitation> _invitations = const [];
  List<FamilyInvitation> get invitations => _invitations;

  List<ActiveSosRecord> _activeSosList = const [];
  List<ActiveSosRecord> get activeSosList => _activeSosList;

  Map<String, ChannelPreviewInfo> _channelPreviews = const {};
  Map<String, ChannelPreviewInfo> get channelPreviews => _channelPreviews;

  bool _isFamilyLoading = false;
  bool get isFamilyLoading => _isFamilyLoading;

  String? _familyError;
  String? get familyError => _familyError;

  bool _isSosBusy = false;
  bool get isSosBusy => _isSosBusy;

  ActiveSosRecord? get myActiveSos {
    for (final s in _activeSosList) {
      if (s.isMine) return s;
    }
    return null;
  }

  List<ActiveSosRecord> activeSosForMembers(Iterable<String> memberIds) {
    final ids = memberIds.toSet();
    final matches = _activeSosList.where((s) => ids.contains(s.userId)).toList();
    final me = _currentUser;
    final req = _myEmergencyRequest;
    if (me != null &&
        req != null &&
        req.status != 'completed' &&
        ids.contains(me.id) &&
        !matches.any((s) => s.userId == me.id)) {
      matches.add(
        ActiveSosRecord(
          id: req.id,
          userId: me.id,
          userName: me.name,
          isMine: true,
          sosState: 'active',
          locationLabel: req.location.address,
          lat: req.location.latitude,
          lng: req.location.longitude,
          receivedAt: req.createdAt,
        ),
      );
    }
    return matches;
  }

  int get alertCount =>
      _alerts.where((a) => a.level == 'alert' || a.level == 'watch').length;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _isBn = prefs.getBool(_langPrefKey) ?? false;
    _isShakeEnabled = prefs.getBool(_shakePrefKey) ?? true;
    _isBgShakeEnabled = prefs.getBool(_bgShakePrefKey) ?? false;
    _hasPendingOfflineSos = prefs.getString(_pendingSosKey) != null;
    _shakeSensitivity = prefs.getString(_shakeSensKey) ?? 'medium';
    _sosCountdownSeconds = prefs.getInt(_countdownKey) ?? 5;
    _locationSharingEnabled = prefs.getBool(_locSharingKey) ?? true;
    _notifFloodWarnings = prefs.getBool(_notifFloodKey) ?? true;
    _notifFamilySos = prefs.getBool(_notifSosKey) ?? true;
    _notifRescueUpdates = prefs.getBool(_notifRescueKey) ?? true;
    _notifCommunitySafety = prefs.getBool(_notifCommunityKey) ?? true;
    notifyListeners();

    await Future.wait([
      chatNotifications.ensureInitialized(),
      _loadGeo(),
      _restoreSession(),
      refreshDailyData(),
      _loadAnnouncements(),
    ]);
  }

  Future<void> _loadGeo() async {
    try {
      _districts = await geo.loadDistricts();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _myEmergencyRequestId = prefs.getString(_lastEmergencyReqIdKey);
    } catch (_) {}
    _currentUser = await auth.getCurrentUser();
    if (_currentUser?.teamId != null &&
        kPredefinedRescueTeams.any((t) => t.id == _currentUser!.teamId)) {
      _activeTeamId = _currentUser!.teamId!;
    }
    if (_myEmergencyRequestId != null) {
      unawaited(refreshMyEmergencyRequest());
    }
    if (_currentUser?.lat != null && _currentUser?.lng != null) {
      await refreshLocationReport();
    }
    if (_currentUser != null) {
      await syncPlatformAuth();
      if (_currentUser!.isRescuer) {
        stopRescuerPolling();
      } else {
        await refreshFamilyAndChat();
        await retryPendingOfflineSos();
      }
    }
    notifyListeners();
  }

  Future<void> syncPlatformAuth() async {
    final token = await auth.getToken();
    await sosBridge.syncAuthContext(authToken: token);
    if (_isBgShakeEnabled) {
      await sosBridge.updateAndroidConfig(
        threshold: shakeThreshold,
        countdownSeconds: _sosCountdownSeconds,
        apiBaseUrl: ApiConfig.baseUrl,
        authToken: token,
      );
    }
  }

  Future<void> setAndroidBgShakeEnabled(bool enabled) async {
    _isBgShakeEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bgShakePrefKey, enabled);
    if (enabled) {
      final token = await auth.getToken();
      await sosBridge.startAndroidBackgroundService(
        threshold: shakeThreshold,
        countdownSeconds: _sosCountdownSeconds,
        apiBaseUrl: ApiConfig.baseUrl,
        authToken: token,
      );
    } else {
      await sosBridge.stopAndroidBackgroundService();
    }
  }

  Future<void> _loadAnnouncements() async {
    _announcements = await api.getAnnouncements();
    notifyListeners();
  }

  Future<void> toggleLanguage() async {
    _isBn = !_isBn;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_langPrefKey, _isBn);
  }

  Future<void> updateShakeSetting(bool enabled) async {
    if (_isShakeEnabled == enabled) return;
    _isShakeEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_shakePrefKey, enabled);
  }

  Future<void> updateShakeSensitivity(String sensitivity) async {
    if (_shakeSensitivity == sensitivity) return;
    _shakeSensitivity = sensitivity;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shakeSensKey, sensitivity);
  }

  Future<void> updateSosCountdownSeconds(int seconds) async {
    if (_sosCountdownSeconds == seconds) return;
    _sosCountdownSeconds = seconds;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_countdownKey, seconds);
  }

  Future<void> updateLocationSharingEnabled(bool enabled) async {
    if (_locationSharingEnabled == enabled) return;
    _locationSharingEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_locSharingKey, enabled);
  }

  Future<void> updateNotificationPref(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    switch (key) {
      case 'flood':
        _notifFloodWarnings = value;
        await prefs.setBool(_notifFloodKey, value);
      case 'sos':
        _notifFamilySos = value;
        await prefs.setBool(_notifSosKey, value);
      case 'rescue':
        _notifRescueUpdates = value;
        await prefs.setBool(_notifRescueKey, value);
      case 'community':
        _notifCommunitySafety = value;
        await prefs.setBool(_notifCommunityKey, value);
    }
    notifyListeners();
  }

  Future<void> updateProfile({
    String? name,
    String? email,
    String? avatarUrl,
    List<EmergencyContact>? emergencyContacts,
    MedicalProfile? medicalProfile,
  }) async {
    _currentUser = await auth.updateProfile(
      name: name,
      email: email,
      avatarUrl: avatarUrl,
      emergencyContacts: emergencyContacts,
      medicalProfile: medicalProfile,
    );
    notifyListeners();
  }

  Future<PhoneOtpPayload> requestPhoneOtp(String phone) {
    return auth.requestPhoneOtp(phone);
  }

  Future<void> verifyPhoneOtp(String phone, String code) async {
    _currentUser = await auth.verifyPhoneOtp(phone, code);
    notifyListeners();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return auth.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<List<UserSessionItem>> listSessions() => auth.listSessions();

  Future<int> revokeOtherSessions() => auth.revokeOtherSessions();

  Future<void> deleteAccount() async {
    await streamChat.disconnect();
    await auth.deleteAccount();
    _currentUser = null;
    _locationReport = null;
    _familyGroups = const [];
    _invitations = const [];
    _activeSosList = const [];
    _channelPreviews = const {};
    _familyError = null;
    notifyListeners();
  }

  void setNavIndex(int index) {
    if (_navIndex == index) return;
    _navIndex = index;
    notifyListeners();
  }

  void openDistrictOnMap(String pcode) {
    _pendingMapDistrictPcode = pcode;
    _navIndex = 1;
    notifyListeners();
  }

  void clearPendingMapDistrict() {
    _pendingMapDistrictPcode = null;
  }

  double? _focusedMapLat;
  double? _focusedMapLng;
  String? _focusedMapLabel;
  int _mapFocusSeq = 0;

  double? get focusedMapLat => _focusedMapLat;
  double? get focusedMapLng => _focusedMapLng;
  String? get focusedMapLabel => _focusedMapLabel;
  int get mapFocusSeq => _mapFocusSeq;

  void openMapAtLocation({
    required double lat,
    required double lng,
    String? label,
  }) {
    _focusedMapLat = lat;
    _focusedMapLng = lng;
    _focusedMapLabel = label;
    _mapFocusSeq++;
    _navIndex = 1;
    notifyListeners();
  }

  Future<void> setTargetDate(String isoDate) async {
    if (_targetDate == isoDate) return;
    _targetDate = isoDate;
    notifyListeners();
    await refreshDailyData();
    if (_currentUser?.lat != null) {
      await refreshLocationReport();
    }
  }

  Future<void> refreshDailyData() async {
    _isLoadingForecast = true;
    _forecastError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        api.checkHealth(),
        api.getPredictions(_targetDate),
        api.getAlerts(_targetDate, minLevel: 'watch'),
      ]);
      _isBackendHealthy = results[0] as bool;
      _predictions = results[1] as List<DistrictPrediction>;
      _alerts = results[2] as List<AlertItem>;
    } catch (e) {
      _isBackendHealthy = false;
      _forecastError = e.toString();
    } finally {
      _isLoadingForecast = false;
      notifyListeners();
    }
  }

  Future<void> login(String identifier, String password) async {
    _currentUser = await auth.login(identifier, password);
    notifyListeners();
    if (_currentUser?.lat != null) {
      await refreshLocationReport();
    }
    if (_currentUser?.isRescuer == true) {
      stopRescuerPolling();
    } else {
      await refreshFamilyAndChat();
    }
  }

  Future<void> loginDemoRescuer() async {
    _currentUser = await auth.loginDemoRescuer();
    _activeTeamId = 'team_alpha';
    _navIndex = 0;
    stopRescuerPolling();
    notifyListeners();
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    String role = 'user',
  }) async {
    _currentUser = await auth.register(
      name: name,
      email: email,
      phone: phone,
      password: password,
      role: role,
    );
    notifyListeners();
    if (_currentUser?.isRescuer == true) {
      await refreshRescuerData(notifyNew: false);
      startRescuerPolling();
    } else {
      await refreshFamilyAndChat();
    }
  }

  void startRescuerPolling() {
    _rescuerPollTimer?.cancel();
    if (_currentUser?.isActiveRescuer != true) return;
    _rescuerPollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => refreshRescuerData(notifyNew: true),
    );
  }

  void stopRescuerPolling() {
    _rescuerPollTimer?.cancel();
    _rescuerPollTimer = null;
  }

  Future<void> refreshRescuerData({bool notifyNew = true}) async {
    if (_currentUser?.isActiveRescuer != true) return;
    if (_rescueAssignments.isEmpty) {
      _isRescuerLoading = true;
      notifyListeners();
    }
    try {
      final results = await Future.wait([
        rescuer.getMyAssignments(),
        rescuer.getNotifications(unread: false),
      ]);
      _rescueAssignments = results[0] as List<RescueAssignment>;
      _rescueNotifications = results[1] as List<RescueNotification>;
      _rescuerError = null;

      for (final n in _rescueNotifications) {
        if (!n.read && !_seenRescueNotifIds.contains(n.id)) {
          _seenRescueNotifIds.add(n.id);
          if (notifyNew && _notifRescueUpdates) {
            await chatNotifications.showDirectNotification(
              title: n.title,
              body: n.body,
              isSos: n.event == 'assigned',
            );
          }
        } else {
          _seenRescueNotifIds.add(n.id);
        }
      }
    } catch (e) {
      _rescuerError = e.toString();
    } finally {
      _isRescuerLoading = false;
      notifyListeners();
    }
  }

  Future<void> acceptRescueAssignment(String assignmentId) async {
    if (_isRescuerBusy) return;
    _isRescuerBusy = true;
    notifyListeners();
    try {
      await rescuer.acceptAssignment(assignmentId);
      await refreshRescuerData(notifyNew: false);
    } finally {
      _isRescuerBusy = false;
      notifyListeners();
    }
  }

  Future<void> rejectRescueAssignment(
    String assignmentId, {
    required String reason,
    String? note,
  }) async {
    if (_isRescuerBusy) return;
    _isRescuerBusy = true;
    notifyListeners();
    try {
      await rescuer.rejectAssignment(assignmentId, reason: reason, note: note);
      await refreshRescuerData(notifyNew: false);
    } finally {
      _isRescuerBusy = false;
      notifyListeners();
    }
  }

  Future<void> completeRescueAssignment(
    String assignmentId, {
    required int peopleHelped,
    String? note,
  }) async {
    if (_isRescuerBusy) return;
    _isRescuerBusy = true;
    notifyListeners();
    try {
      await rescuer.completeAssignment(
        assignmentId,
        peopleHelped: peopleHelped,
        note: note,
      );
      await refreshRescuerData(notifyNew: false);
    } finally {
      _isRescuerBusy = false;
      notifyListeners();
    }
  }

  Future<void> markRescueNotificationRead(String notificationId) async {
    try {
      await rescuer.markNotificationRead(notificationId);
      await refreshRescuerData(notifyNew: false);
    } catch (_) {}
  }

  @override
  void dispose() {
    stopRescuerPolling();
    super.dispose();
  }

  Future<void> savePhone(String phone) async {
    _currentUser = await auth.savePhone(phone);
    notifyListeners();
  }

  Future<void> logout() async {
    stopRescuerPolling();
    await streamChat.disconnect();
    await auth.logout();
    _currentUser = null;
    _locationReport = null;
    _familyGroups = const [];
    _invitations = const [];
    _activeSosList = const [];
    _rescueAssignments = const [];
    _rescueNotifications = const [];
    _seenRescueNotifIds.clear();
    _rescuerError = null;
    _channelPreviews = const {};
    _familyError = null;
    _navIndex = 0;
    notifyListeners();
  }

  Future<void> saveHomeLocation({
    required double lng,
    required double lat,
    String? label,
  }) async {
    _currentUser = await auth.saveMyLocation(
      lng: lng,
      lat: lat,
      label: label,
    );
    await refreshLocationReport();
    notifyListeners();
  }

  Future<void> refreshLocationReport() async {
    if (_currentUser == null) return;
    try {
      _locationReport = await auth.getMyLocationReport(_targetDate);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshFamilyAndChat() async {
    if (_currentUser == null) return;
    _isFamilyLoading = true;
    _familyError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        familyChat.listGroups(),
        familyChat.listInvitations(),
        familyChat.getActiveSos(),
      ]);
      _familyGroups = results[0] as List<FamilyGroup>;
      _invitations = results[1] as List<FamilyInvitation>;
      _activeSosList = results[2] as List<ActiveSosRecord>;

      // Connect Stream Chat using server-issued token when online with a backend JWT.
      final token = await auth.getToken();
      if (!AuthService.isLocalToken(token)) {
        try {
          final chatPayload = await familyChat.getChatToken();
          await streamChat.connectWithPayload(chatPayload);
          _channelPreviews =
              await streamChat.fetchChannelPreviews(_familyGroups);
        } catch (_) {
          // Local fallback chat remains available without Stream Chat.
        }
      }
    } catch (e) {
      _familyError = e.toString();
    } finally {
      _isFamilyLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshChannelPreviews() async {
    if (!streamChat.isConnected || _familyGroups.isEmpty) return;
    _channelPreviews = await streamChat.fetchChannelPreviews(_familyGroups);
    notifyListeners();
  }

  Future<void> refreshActiveSos() async {
    if (_currentUser == null) return;
    try {
      _activeSosList = await familyChat.getActiveSos();
      notifyListeners();
    } catch (_) {}
  }

  Future<Map<String, dynamic>> activateSos({
    String? clientId,
    String triggerSource = 'in_app_button',
    String? note,
    List<String> needs = const ['evacuation'],
    int people = 1,
    bool seriousInjury = false,
    List<String> vulnerable = const [],
    String? districtPcode,
    String? areaNote,
    String? contactName,
    String? contactPhone,
    double? overrideLat,
    double? overrideLng,
    double? overrideAccuracy,
  }) async {
    _isSosBusy = true;
    notifyListeners();
    final resolvedClientId = (clientId != null && clientId.length >= 32)
        ? clientId
        : familyChat.generateSosClientId();
    final savedAt = DateTime.now().toUtc();
    double? lat = overrideLat;
    double? lng = overrideLng;
    double? accuracy = overrideAccuracy;
    String? fallbackPcode = districtPcode;
    String? fallbackArea = areaNote;

    try {
      if ((lat == null || lng == null) && _locationSharingEnabled) {
        try {
          final pos = await location.getCurrentLocation();
          lat = pos.lat;
          lng = pos.lng;
          accuracy = pos.accuracyMeters;
        } catch (_) {
          // Never report saved home coordinates as live GPS; fall back to district/place.
          fallbackPcode ??= _currentUser?.districtPcode;
          fallbackArea ??= _currentUser?.locationLabel;
        }
      }

      // If running on an emulator/simulator outside Bangladesh (e.g. Cupertino),
      // fall back to Dhaka so SOS & emergency_requests always succeed.
      if (lat != null &&
          lng != null &&
          (lat < 20.3 || lat > 26.9 || lng < 87.4 || lng > 93.3)) {
        lat = 23.8103;
        lng = 90.4125;
        fallbackArea ??= 'Dhaka, Bangladesh';
      }

      if (lat != null && lng != null && (fallbackArea == null || fallbackArea.trim().isEmpty)) {
        final district = geo.findByPoint(LatLng(lat, lng));
        if (district != null) {
          fallbackPcode ??= district.pcode;
          fallbackArea = '${district.name}, Bangladesh';
        }
      }

      if ((lat == null || lng == null) &&
          (fallbackPcode == null || fallbackPcode.isEmpty)) {
        fallbackPcode =
            _districts.isNotEmpty ? _districts.first.pcode : 'BD3026';
      }

      final created = await familyChat.activateSos(
        clientId: resolvedClientId,
        triggerSource: triggerSource,
        savedAt: savedAt,
        lat: lat,
        lng: lng,
        accuracyM: accuracy,
        districtPcode: fallbackPcode,
        areaNote: fallbackArea,
        needs: needs,
        people: people,
        seriousInjury: seriousInjury,
        vulnerable: vulnerable,
        contactName: contactName ?? _currentUser?.name,
        contactPhone: contactPhone ?? _currentUser?.phone,
        note: note,
      );
      await _syncToCentralEmergencyApi(
        lat: lat,
        lng: lng,
        address: fallbackArea ?? _currentUser?.locationLabel,
        needs: needs,
        people: people,
        contactPhone: contactPhone ?? _currentUser?.phone,
        note: note,
      );
      await _clearPendingOfflineSos();
      await refreshActiveSos();
      await _notifyFamilySosState(
        isSos: true,
        lat: lat,
        lng: lng,
        areaLabel: fallbackArea,
      );
      return created;
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        await _savePendingOfflineSos({
          'client_id': resolvedClientId,
          'trigger_source': triggerSource,
          'saved_at': savedAt.toIso8601String(),
          'lat': lat,
          'lng': lng,
          'accuracy_m': accuracy,
          'district_pcode': fallbackPcode,
          'area_note': fallbackArea,
          'needs': needs,
          'people': people,
          'serious_injury': seriousInjury,
          'vulnerable': vulnerable,
          'contact_name': contactName ?? _currentUser?.name,
          'contact_phone': contactPhone ?? _currentUser?.phone,
          'note': note,
        });
        throw const ApiException(
          statusCode: 0,
          isNetworkError: true,
          message:
              'No internet connection. SOS saved locally and will retry automatically when online.',
        );
      }
      rethrow;
    } finally {
      _isSosBusy = false;
      notifyListeners();
    }
  }

  Future<void> _syncToCentralEmergencyApi({
    double? lat,
    double? lng,
    String? address,
    List<String> needs = const ['evacuation'],
    int people = 1,
    String? contactPhone,
    String? note,
  }) async {
    try {
      final parts = <String>[
        if (note != null && note.trim().isNotEmpty)
          note.trim()
        else
          'Emergency assistance required (${needs.join(', ')}, $people person/people)',
        if (contactPhone != null && contactPhone.trim().isNotEmpty)
          'Phone: ${contactPhone.trim()}',
      ];
      final created = await emergencyRequests.createRequest(
        description: parts.join(' | '),
        latitude: lat ?? _currentUser?.lat ?? 23.8103,
        longitude: lng ?? _currentUser?.lng ?? 90.4125,
        address: (address != null && address.trim().isNotEmpty)
            ? address.trim()
            : 'Bangladesh',
      );
      _myEmergencyRequest = created;
      _myEmergencyRequestId = created.id;
      _emergencyReqError = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastEmergencyReqIdKey, created.id);
      notifyListeners();
    } catch (_) {
      // Do not fail FastAPI SOS flow if Next.js emergency API is unreachable.
    }
  }

  Future<EmergencyRequestModel> submitCentralEmergencyRequest({
    required String description,
    String? address,
  }) async {
    _isEmergencyReqLoading = true;
    _emergencyReqError = null;
    notifyListeners();
    try {
      double lat = _currentUser?.lat ?? 23.8103;
      double lng = _currentUser?.lng ?? 90.4125;
      try {
        final pos = await location.getCurrentLocation();
        if (pos.lat >= 20.3 &&
            pos.lat <= 26.9 &&
            pos.lng >= 87.4 &&
            pos.lng <= 93.3) {
          lat = pos.lat;
          lng = pos.lng;
        }
      } catch (_) {}
      final district = geo.findByPoint(LatLng(lat, lng));
      final resolvedAddress = (address != null && address.trim().isNotEmpty)
          ? address.trim()
          : (district != null
              ? '${district.name}, Bangladesh'
              : (_currentUser?.locationLabel ?? 'Dhaka, Bangladesh'));
      final phone = _currentUser?.phone;
      final fullDesc = (phone != null && phone.trim().isNotEmpty)
          ? '${description.trim()} | Phone: ${phone.trim()}'
          : description.trim();
      final created = await emergencyRequests.createRequest(
        description: fullDesc,
        latitude: lat,
        longitude: lng,
        address: resolvedAddress,
      );
      _myEmergencyRequest = created;
      _myEmergencyRequestId = created.id;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastEmergencyReqIdKey, created.id);
      return created;
    } catch (e) {
      _emergencyReqError = e.toString();
      rethrow;
    } finally {
      _isEmergencyReqLoading = false;
      notifyListeners();
    }
  }

  Future<void> markMyEmergencySafe() async {
    final id = _myEmergencyRequestId ?? _myEmergencyRequest?.id;
    _isEmergencyReqLoading = true;
    notifyListeners();
    try {
      if (id != null && id.isNotEmpty) {
        try {
          await emergencyRequests.updateStatus(id, 'completed');
        } catch (_) {}
      }
      _myEmergencyRequest = null;
      _myEmergencyRequestId = null;
      _activeSosList = _activeSosList.where((s) => !s.isMine).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastEmergencyReqIdKey);
      await _notifyFamilySosState(isSos: false);
    } finally {
      _isEmergencyReqLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshMyEmergencyRequest() async {
    final id = _myEmergencyRequestId ?? _myEmergencyRequest?.id;
    if (id == null || id.isEmpty) return;
    _isEmergencyReqLoading = true;
    _emergencyReqError = null;
    notifyListeners();
    try {
      final fetched = await emergencyRequests.getRequestById(id);
      if (fetched != null) {
        _myEmergencyRequest = fetched;
      }
    } on ApiException catch (e) {
      _emergencyReqError = e.message;
    } catch (_) {
      _emergencyReqError = 'Unable to reach server right now.';
    } finally {
      _isEmergencyReqLoading = false;
      notifyListeners();
    }
  }

  void setActiveTeamId(String teamId) {
    if (_activeTeamId == teamId) return;
    _activeTeamId = teamId;
    notifyListeners();
    unawaited(fetchTeamEmergencyRequests(teamId: teamId));
  }

  Future<void> fetchTeamEmergencyRequests({String? teamId}) async {
    final targetTeam = teamId ?? _activeTeamId;
    _isTeamRequestsLoading = true;
    _teamRequestsError = null;
    notifyListeners();
    try {
      _teamEmergencyRequests =
          await emergencyRequests.getAssignedRequests(targetTeam);
    } on ApiException catch (e) {
      _teamRequestsError = e.message;
    } catch (_) {
      _teamRequestsError = 'Unable to reach server right now.';
    } finally {
      _isTeamRequestsLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateTeamRequestStatus(String requestId, String status) async {
    _isTeamRequestsLoading = true;
    _teamRequestsError = null;
    notifyListeners();
    try {
      final updated = await emergencyRequests.updateStatus(requestId, status);
      _teamEmergencyRequests = _teamEmergencyRequests
          .map((r) => r.id == requestId ? updated : r)
          .toList();
    } catch (e) {
      _teamRequestsError = e.toString();
      rethrow;
    } finally {
      _isTeamRequestsLoading = false;
      notifyListeners();
    }
  }

  Future<void> releaseTeamRequest(String requestId) async {
    _isTeamRequestsLoading = true;
    _teamRequestsError = null;
    notifyListeners();
    try {
      await emergencyRequests.releaseAssignment(requestId);
      _teamEmergencyRequests =
          _teamEmergencyRequests.where((r) => r.id != requestId).toList();
    } catch (e) {
      _teamRequestsError = e.toString();
      rethrow;
    } finally {
      _isTeamRequestsLoading = false;
      notifyListeners();
    }
  }

  Future<void> _savePendingOfflineSos(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingSosKey, jsonEncode(payload));
    _hasPendingOfflineSos = true;
    notifyListeners();
  }

  Future<void> _clearPendingOfflineSos() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingSosKey);
    _hasPendingOfflineSos = false;
  }

  Future<void> retryPendingOfflineSos() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingSosKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      await familyChat.activateSos(
        clientId: map['client_id'] as String?,
        triggerSource: map['trigger_source'] as String?,
        savedAt: map['saved_at'] != null
            ? DateTime.tryParse(map['saved_at'] as String)
            : null,
        lat: (map['lat'] as num?)?.toDouble(),
        lng: (map['lng'] as num?)?.toDouble(),
        accuracyM: (map['accuracy_m'] as num?)?.toDouble(),
        districtPcode: map['district_pcode'] as String?,
        areaNote: map['area_note'] as String?,
        needs: (map['needs'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const ['evacuation'],
        people: (map['people'] as num?)?.toInt() ?? 1,
        seriousInjury: map['serious_injury'] as bool? ?? false,
        vulnerable: (map['vulnerable'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        contactName: map['contact_name'] as String?,
        contactPhone: map['contact_phone'] as String?,
        note: map['note'] as String?,
      );
      await _clearPendingOfflineSos();
      await refreshActiveSos();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> resolveMySos(String requestId) async {
    if (_isSosBusy) return;
    _isSosBusy = true;
    notifyListeners();
    try {
      await familyChat.resolveSosAsSafe(requestId);
      await refreshActiveSos();
      await _notifyFamilySosState(isSos: false);
    } finally {
      _isSosBusy = false;
      notifyListeners();
    }
  }

  Future<void> _notifyFamilySosState({
    required bool isSos,
    double? lat,
    double? lng,
    String? areaLabel,
  }) async {
    final senderName = _currentUser?.name ?? 'Family Member';
    final senderId = _currentUser?.id ?? 'system';
    final title = isSos ? '🚨 SOS Emergency Alert' : '✅ Marked as Safe';
    final body = isSos
        ? '$senderName activated Emergency SOS! Check location immediately.'
        : '$senderName is now safe. Emergency resolved.';

    if (isSos) {
      await chatNotifications.showDirectNotification(
        title: title,
        body: body,
        isSos: true,
        channelId: _familyGroups.isNotEmpty
            ? _familyGroups.first.streamChannelId
            : null,
      );
    }

    if (_familyGroups.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!isSos) {
        for (final g in _familyGroups) {
          final key = 'rokkha_local_chat_msgs_${g.streamChannelId}';
          final raw = prefs.getString(key);
          if (raw == null || raw.isEmpty) continue;
          final list = (jsonDecode(raw) as List<dynamic>)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .where((m) {
            final ev = m['event'] as String?;
            return ev != 'sos_activated' && ev != 'sos_resolved';
          }).toList();
          await prefs.setString(key, jsonEncode(list));
        }
        return;
      }

      final nowUtc = DateTime.now().toUtc();
      final utcStr =
          '${nowUtc.year}-${nowUtc.month.toString().padLeft(2, '0')}-${nowUtc.day.toString().padLeft(2, '0')} '
          '${nowUtc.hour.toString().padLeft(2, '0')}:${nowUtc.minute.toString().padLeft(2, '0')} UTC';
      double? resolvedLat = lat ?? _currentUser?.lat ?? _myEmergencyRequest?.location.latitude;
      double? resolvedLng = lng ?? _currentUser?.lng ?? _myEmergencyRequest?.location.longitude;
      String? resolvedArea = areaLabel ?? _currentUser?.locationLabel ?? _myEmergencyRequest?.location.address;
      for (final sos in _activeSosList) {
        if (sos.userId == senderId) {
          resolvedLat = sos.lat ?? resolvedLat;
          resolvedLng = sos.lng ?? resolvedLng;
          resolvedArea = sos.locationLabel.isNotEmpty ? sos.locationLabel : resolvedArea;
          break;
        }
      }
      final locLine = (resolvedLat != null && resolvedLng != null)
          ? '${(resolvedArea != null && resolvedArea.trim().isNotEmpty) ? resolvedArea : 'Bangladesh'}\n(${resolvedLat.toStringAsFixed(5)}, ${resolvedLng.toStringAsFixed(5)})'
          : (resolvedArea ?? 'Unknown location');
      final msgText = '🚨 EMERGENCY ALERT\n\n'
          '$senderName has activated SOS and may need immediate help.\n\n'
          'Last known location: $locLine\n\n'
          'Time: $utcStr\n\n'
          'Please contact them and provide assistance.';

      for (final g in _familyGroups) {
        final key = 'rokkha_local_chat_msgs_${g.streamChannelId}';
        final raw = prefs.getString(key);
        final list = (raw != null && raw.isNotEmpty)
            ? (jsonDecode(raw) as List<dynamic>)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : <Map<String, dynamic>>[];
        list.add({
          'id': 'sos_${DateTime.now().millisecondsSinceEpoch}',
          'user_id': senderId,
          'user_name': senderName,
          'event': 'sos_activated',
          'lat': ?resolvedLat,
          'lng': ?resolvedLng,
          'text': msgText,
          'created_at': DateTime.now().toIso8601String(),
        });
        await prefs.setString(key, jsonEncode(list));
      }
    } catch (_) {}
  }

  void _handleIncomingChatEvent(dynamic event) {
    // Stream Chat `Event` from StreamChatService.onNotificationEvent
    final channelId = event.channelId as String?;
    String? groupName;
    if (channelId != null) {
      for (final g in _familyGroups) {
        if (g.streamChannelId == channelId) {
          groupName = g.name;
          break;
        }
      }
    }
    chatNotifications.showChatMessageNotification(
      event: event,
      currentUserId: _currentUser?.id,
      groupName: groupName,
      activeChannelId: _activeChatChannelId,
    );
  }
}
