import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/app_strings.dart';
import '../core/utils/formatters.dart';
import '../data/models/alert.dart';
import '../data/models/auth.dart';
import '../data/models/family_chat.dart';
import '../data/models/prediction.dart';
import '../data/services/auth_service.dart';
import '../data/services/family_chat_service.dart';
import '../data/services/geo_data_service.dart';
import '../data/services/location_service.dart';
import '../data/services/rokkha_api_service.dart';
import '../data/services/stream_chat_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    RokkhaApiService? api,
    AuthService? auth,
    GeoDataService? geo,
    LocationService? location,
    FamilyChatService? familyChat,
    StreamChatService? streamChat,
  })  : api = api ?? RokkhaApiService(),
        auth = auth ?? AuthService(),
        geo = geo ?? GeoDataService(),
        location = location ?? LocationService(),
        familyChat = familyChat ?? FamilyChatService(),
        streamChat = streamChat ?? StreamChatService() {
    _targetDate = Formatters.dhakaToday();
  }

  final RokkhaApiService api;
  final AuthService auth;
  final GeoDataService geo;
  final LocationService location;
  final FamilyChatService familyChat;
  final StreamChatService streamChat;

  static const _langPrefKey = 'rokkha_lang_bn';
  static const _shakePrefKey = 'rokkha_shake_sos_enabled';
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
    return _activeSosList.where((s) => ids.contains(s.userId)).toList();
  }

  int get alertCount =>
      _alerts.where((a) => a.level == 'alert' || a.level == 'watch').length;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _isBn = prefs.getBool(_langPrefKey) ?? false;
    _isShakeEnabled = prefs.getBool(_shakePrefKey) ?? true;
    _shakeSensitivity = prefs.getString(_shakeSensKey) ?? 'medium';
    _sosCountdownSeconds = prefs.getInt(_countdownKey) ?? 5;
    _locationSharingEnabled = prefs.getBool(_locSharingKey) ?? true;
    _notifFloodWarnings = prefs.getBool(_notifFloodKey) ?? true;
    _notifFamilySos = prefs.getBool(_notifSosKey) ?? true;
    _notifRescueUpdates = prefs.getBool(_notifRescueKey) ?? true;
    _notifCommunitySafety = prefs.getBool(_notifCommunityKey) ?? true;
    notifyListeners();

    await Future.wait([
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
    _currentUser = await auth.getCurrentUser();
    if (_currentUser?.lat != null && _currentUser?.lng != null) {
      await refreshLocationReport();
    }
    if (_currentUser != null) {
      await refreshFamilyAndChat();
    }
    notifyListeners();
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
    await refreshFamilyAndChat();
  }

  Future<void> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _currentUser = await auth.register(
      name: name,
      email: email,
      phone: phone,
      password: password,
    );
    notifyListeners();
    await refreshFamilyAndChat();
  }

  Future<void> signInWithGoogle() async {
    _currentUser = await auth.signInWithGoogle();
    notifyListeners();
    if (_currentUser?.lat != null) {
      await refreshLocationReport();
    }
    await refreshFamilyAndChat();
  }

  Future<void> savePhone(String phone) async {
    _currentUser = await auth.savePhone(phone);
    notifyListeners();
  }

  Future<void> logout() async {
    await streamChat.disconnect();
    await auth.logout();
    _currentUser = null;
    _locationReport = null;
    _familyGroups = const [];
    _invitations = const [];
    _activeSosList = const [];
    _channelPreviews = const {};
    _familyError = null;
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

      // Connect Stream Chat using server-issued token (never stores secret).
      try {
        final chatPayload = await familyChat.getChatToken();
        await streamChat.connectWithPayload(chatPayload);
        _channelPreviews =
            await streamChat.fetchChannelPreviews(_familyGroups);
      } catch (e) {
        _familyError = e.toString();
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
    try {
      double? lat = overrideLat;
      double? lng = overrideLng;
      double? accuracy = overrideAccuracy;
      if (lat == null || lng == null) {
        try {
          final pos = await location.getCurrentLocation();
          lat = pos.lat;
          lng = pos.lng;
          accuracy = pos.accuracyMeters;
        } catch (_) {
          // Fallback to saved user coordinates if available; never invent coordinates.
          lat = _currentUser?.lat;
          lng = _currentUser?.lng;
        }
      }

      String? fallbackPcode = districtPcode;
      if ((lat == null || lng == null) &&
          (fallbackPcode == null || fallbackPcode.isEmpty)) {
        fallbackPcode = _districts.isNotEmpty ? _districts.first.pcode : 'BD3026';
      }

      final created = await familyChat.activateSos(
        lat: lat,
        lng: lng,
        accuracyM: accuracy,
        districtPcode: fallbackPcode,
        areaNote: areaNote,
        needs: needs,
        people: people,
        seriousInjury: seriousInjury,
        vulnerable: vulnerable,
        contactName: contactName ?? _currentUser?.name,
        contactPhone: contactPhone,
        note: note,
      );
      await refreshActiveSos();
      return created;
    } finally {
      _isSosBusy = false;
      notifyListeners();
    }
  }

  Future<void> resolveMySos(String requestId) async {
    if (_isSosBusy) return;
    _isSosBusy = true;
    notifyListeners();
    try {
      await familyChat.resolveSosAsSafe(requestId);
      await refreshActiveSos();
    } finally {
      _isSosBusy = false;
      notifyListeners();
    }
  }
}
