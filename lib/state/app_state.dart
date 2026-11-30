import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/app_strings.dart';
import '../core/utils/formatters.dart';
import '../data/models/alert.dart';
import '../data/models/auth.dart';
import '../data/models/prediction.dart';
import '../data/services/auth_service.dart';
import '../data/services/geo_data_service.dart';
import '../data/services/location_service.dart';
import '../data/services/rokkha_api_service.dart';

class AppState extends ChangeNotifier {
  AppState({
    RokkhaApiService? api,
    AuthService? auth,
    GeoDataService? geo,
    LocationService? location,
  })  : api = api ?? RokkhaApiService(),
        auth = auth ?? AuthService(),
        geo = geo ?? GeoDataService(),
        location = location ?? LocationService() {
    _targetDate = Formatters.dhakaToday();
  }

  final RokkhaApiService api;
  final AuthService auth;
  final GeoDataService geo;
  final LocationService location;

  static const _langPrefKey = 'rokkha_lang_bn';

  bool _isBn = false;
  bool get isBn => _isBn;
  AppStrings get s => AppStrings(_isBn);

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

  int get alertCount =>
      _alerts.where((a) => a.level == 'alert' || a.level == 'watch').length;

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    _isBn = prefs.getBool(_langPrefKey) ?? false;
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

  Future<void> login(String email, String password) async {
    _currentUser = await auth.login(email, password);
    notifyListeners();
    if (_currentUser?.lat != null) {
      await refreshLocationReport();
    }
  }

  Future<void> register(String name, String email, String password) async {
    _currentUser = await auth.register(
      name: name,
      email: email,
      password: password,
    );
    notifyListeners();
  }

  Future<void> logout() async {
    await auth.logout();
    _currentUser = null;
    _locationReport = null;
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
}
