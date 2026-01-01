import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  Locale _locale = const Locale('en', 'US');

  Locale get locale => _locale;

  LanguageProvider() {
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final languageCode = prefs.getString('language_code') ?? 'en';
      final countryCode = prefs.getString('country_code') ?? 'US';
      _locale = Locale(languageCode, countryCode);
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading language: $e');
    }
  }

  Future<void> setLanguage(String languageCode, String countryCode) async {
    try {
      _locale = Locale(languageCode, countryCode);
      notifyListeners();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('language_code', languageCode);
      await prefs.setString('country_code', countryCode);
    } catch (e) {
      debugPrint('Error saving language: $e');
    }
  }

  // Convenience methods for specific languages
  Future<void> setEnglish() => setLanguage('en', 'US');
  Future<void> setFarsi() => setLanguage('fa', 'IR');

  bool get isEnglish => _locale.languageCode == 'en';
  bool get isFarsi => _locale.languageCode == 'fa';
  bool get isRTL => _locale.languageCode == 'fa';
}
