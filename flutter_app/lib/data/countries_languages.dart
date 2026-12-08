class CountryOption {
  final String code;
  final String name;
  final String dialCode;
  final String flag;

  const CountryOption({
    required this.code,
    required this.name,
    required this.dialCode,
    required this.flag,
  });
}

class LanguageOption {
  final String code;
  final String name;
  final String nativeName;

  const LanguageOption({
    required this.code,
    required this.name,
    required this.nativeName,
  });
}

const List<CountryOption> kCountriesList = [
  CountryOption(code: 'US', name: 'United States', dialCode: '+1', flag: '🇺🇸'),
  CountryOption(code: 'GB', name: 'United Kingdom', dialCode: '+44', flag: '🇬🇧'),
  CountryOption(code: 'IN', name: 'India', dialCode: '+91', flag: '🇮🇳'),
  CountryOption(code: 'CA', name: 'Canada', dialCode: '+1', flag: '🇨🇦'),
  CountryOption(code: 'AU', name: 'Australia', dialCode: '+61', flag: '🇦🇺'),
  CountryOption(code: 'DE', name: 'Germany', dialCode: '+49', flag: '🇩🇪'),
  CountryOption(code: 'FR', name: 'France', dialCode: '+33', flag: '🇫🇷'),
  CountryOption(code: 'ES', name: 'Spain', dialCode: '+34', flag: '🇪🇸'),
  CountryOption(code: 'IT', name: 'Italy', dialCode: '+39', flag: '🇮🇹'),
  CountryOption(code: 'BR', name: 'Brazil', dialCode: '+55', flag: '🇧🇷'),
  CountryOption(code: 'JP', name: 'Japan', dialCode: '+81', flag: '🇯🇵'),
  CountryOption(code: 'KR', name: 'South Korea', dialCode: '+82', flag: '🇰🇷'),
  CountryOption(code: 'SG', name: 'Singapore', dialCode: '+65', flag: '🇸🇬'),
  CountryOption(code: 'AE', name: 'United Arab Emirates', dialCode: '+971', flag: '🇦🇪'),
  CountryOption(code: 'SA', name: 'Saudi Arabia', dialCode: '+966', flag: '🇸🇦'),
  CountryOption(code: 'NL', name: 'Netherlands', dialCode: '+31', flag: '🇳🇱'),
  CountryOption(code: 'CH', name: 'Switzerland', dialCode: '+41', flag: '🇨🇭'),
  CountryOption(code: 'SE', name: 'Sweden', dialCode: '+46', flag: '🇸🇪'),
  CountryOption(code: 'NZ', name: 'New Zealand', dialCode: '+64', flag: '🇳🇿'),
  CountryOption(code: 'MX', name: 'Mexico', dialCode: '+52', flag: '🇲🇽'),
  CountryOption(code: 'ZA', name: 'South Africa', dialCode: '+27', flag: '🇿🇦'),
  CountryOption(code: 'ID', name: 'Indonesia', dialCode: '+62', flag: '🇮🇩'),
];

const List<LanguageOption> kLanguagesList = [
  LanguageOption(code: 'en', name: 'English', nativeName: 'English (US/UK)'),
  LanguageOption(code: 'es', name: 'Spanish', nativeName: 'Español'),
  LanguageOption(code: 'fr', name: 'French', nativeName: 'Français'),
  LanguageOption(code: 'de', name: 'German', nativeName: 'Deutsch'),
  LanguageOption(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी'),
  LanguageOption(code: 'ja', name: 'Japanese', nativeName: '日本語'),
  LanguageOption(code: 'pt', name: 'Portuguese', nativeName: 'Português'),
  LanguageOption(code: 'zh', name: 'Chinese', nativeName: '中文 (简体)'),
  LanguageOption(code: 'it', name: 'Italian', nativeName: 'Italiano'),
  LanguageOption(code: 'ar', name: 'Arabic', nativeName: 'العربية'),
  LanguageOption(code: 'ko', name: 'Korean', nativeName: '한국어'),
  LanguageOption(code: 'nl', name: 'Dutch', nativeName: 'Nederlands'),
  LanguageOption(code: 'ru', name: 'Russian', nativeName: 'Русский'),
  LanguageOption(code: 'sv', name: 'Swedish', nativeName: 'Svenska'),
];

CountryOption findCountryByCode(String code) {
  for (final c in kCountriesList) {
    if (c.code.toUpperCase() == code.toUpperCase()) return c;
  }
  return kCountriesList.firstWhere(
    (c) => c.code == 'MX',
    orElse: () => kCountriesList.first,
  );
}

LanguageOption findLanguageByCode(String code) {
  for (final l in kLanguagesList) {
    if (l.code.toLowerCase() == code.toLowerCase()) return l;
  }
  return kLanguagesList.firstWhere(
    (l) => l.code == 'es',
    orElse: () => kLanguagesList.first,
  );
}
