/// Backend and geospatial configuration for Rokkha Mobile.
///
/// Uses the existing FastAPI backend without storing any secrets in the app.
class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'ROKKHA_API_URL',
    defaultValue: 'https://rokkha-backend.onrender.com/api/v1',
  );

  /// Centralized Next.js Moderator API base URL (`/api/emergency-requests`).
  static const String emergencyApiBaseUrl = String.fromEnvironment(
    'EMERGENCY_API_URL',
    defaultValue: 'http://localhost:3000',
  );

  static const Duration requestTimeout = Duration(seconds: 25);
  static const Duration coldStartTimeout = Duration(seconds: 45);

  static const List<String> attributions = [
    'Copernicus GFM (Sentinel-1 SAR)',
    'Copernicus GloFAS (River Discharge)',
    'ECMWF ERA5 & NOAA GFS (Rainfall)',
    'UNOSAT Flood Activations',
    'UN OCHA / HDX COD-AB v03',
    'OpenStreetMap Contributors',
  ];
}
