/// Bilingual (English / Bengali) UI helper for Rokkha Mobile.
class AppStrings {
  const AppStrings(this.isBn);
  final bool isBn;

  String tr(String en, String bn) => isBn ? bn : en;

  String get appTitle => tr('Rokkha', 'রক্ষা');
  String get appSubtitle => tr('Climate Shield', 'জলবায়ু সুরক্ষা');

  // Bottom Navigation
  String get navHome => tr('Home', 'হোম');
  String get navMap => tr('Map', 'মানচিত্র');
  String get navAlerts => tr('Warnings', 'সতর্কতা');
  String get navAid => tr('Shelters', 'আশ্রয় ও সেবা');
  String get navMore => tr('AI & More', 'এআই ও অন্যান্য');

  // Common
  String get retry => tr('Retry', 'আবার চেষ্টা করুন');
  String get loading => tr('Loading...', 'লোড হচ্ছে...');
  String get noData => tr('No data available', 'কোনো তথ্য পাওয়া যায়নি');
  String get backendOffline => tr(
        'Live server is currently unreachable. Check your internet connection and retry.',
        'লাইভ সার্ভারের সাথে সংযোগ করা যাচ্ছে না। ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।',
      );
  String get pastEvents => tr('Historical Flood Events', 'অতীতের বন্যার ঘটনা');

  // Risk labels
  String get riskAlert => tr('Alert', 'সতর্কবার্তা');
  String get riskWatch => tr('Watch', 'সতর্কাবস্থা');
  String get riskLow => tr('Low chance', 'কম সম্ভাবনা');
  String get riskUnknown => tr('No forecast', 'পূর্বাভাস নেই');
}
