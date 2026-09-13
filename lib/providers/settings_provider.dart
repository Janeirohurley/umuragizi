import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider with ChangeNotifier {
  static const String keyLocale = 'user_locale';
  static const String keyCurrency = 'user_currency';
  static const String keyServerUrl = 'agent_server_url';
  static const String keyDeviceId = 'agent_device_id';
  static const String keyAccessToken = 'agent_access_token';
  static const String keyRefreshToken = 'agent_refresh_token';
  static const String keyPrivateKey = 'agent_private_key';

  Locale _locale = const Locale('fr');
  String _currency = 'BIF';
  String _serverUrl = '';
  String? _deviceId;
  String? _accessToken;
  String? _refreshToken;
  String? _privateKey;

  SettingsProvider() {
    _loadSettings();
  }

  Locale get locale => _locale;
  String get currency => _currency;
  String get serverUrl => _serverUrl;
  String? get deviceId => _deviceId;
  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  String? get privateKey => _privateKey;

  bool get isConfigured =>
      _serverUrl.isNotEmpty &&
      _deviceId != null &&
      _accessToken != null &&
      _privateKey != null;

  String get intlLocale {
    final code = _locale.languageCode;
    if (code == 'rn') return 'fr';
    return code;
  }

  String timeLabel(int h) {
    switch (_locale.languageCode) {
      case 'sw':
        return 'Saa $h';
      case 'rn':
        return 'Isaha $h';
      case 'en':
        return h > 1 ? '$h Hours' : '$h Hour';
      default:
        return h > 1 ? '$h Heures' : '$h Heure';
    }
  }

  List<String> get monthNames {
    switch (_locale.languageCode) {
      case 'en':
        return [
          'January', 'February', 'March', 'April', 'May', 'June',
          'July', 'August', 'September', 'October', 'November', 'December'
        ];
      case 'sw':
        return [
          'Januari', 'Februari', 'Machi', 'Aprili', 'Mei', 'Juni',
          'Julai', 'Agosti', 'Septemba', 'Oktoba', 'Novemba', 'Desemba'
        ];
      case 'rn':
        return [
          'Nzero', 'Ruhuhuma', 'Ntwarante', 'Ndamukiza', 'Rusama', 'Ruheshi',
          'Mukakaro', 'Myandagaro', 'Nyakanga', 'Gitugutu', 'Munyonyo', 'Kigarama'
        ];
      default:
        return [
          'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
          'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
        ];
    }
  }

  String monthName(int month) => monthNames[month - 1];

  List<String> get weekdaysShort {
    switch (_locale.languageCode) {
      case 'en':
        return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      case 'sw':
        return ['Jum', 'Jum', 'Jum', 'Alh', 'Iju', 'Jum', 'Jum'];
      case 'rn':
        return ['Kuwamb', 'Kuwakabiri', 'Kuwagata', 'Kuwaka', 'Kuwagata', 'Kuwagatand', 'Kuwamu'];
      default:
        return ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
    }
  }

  String weekdayShort(int weekday) => weekdaysShort[weekday - 1];

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final localeCode = prefs.getString(keyLocale) ?? 'fr';
    final currencyCode = prefs.getString(keyCurrency) ?? 'BIF';
    _serverUrl = prefs.getString(keyServerUrl) ?? '';
    _deviceId = prefs.getString(keyDeviceId);
    _accessToken = prefs.getString(keyAccessToken);
    _refreshToken = prefs.getString(keyRefreshToken);
    _privateKey = prefs.getString(keyPrivateKey);
    _locale = Locale(localeCode);
    _currency = currencyCode;
    notifyListeners();
  }

  Future<void> setLocale(Locale newLocale) async {
    _locale = newLocale;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyLocale, newLocale.languageCode);
  }

  Future<void> setCurrency(String newCurrency) async {
    _currency = newCurrency;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyCurrency, newCurrency);
  }

  Future<void> setServerConfig({
    required String serverUrl,
    required String deviceId,
    required String accessToken,
    required String refreshToken,
    required String privateKey,
  }) async {
    _serverUrl = serverUrl;
    _deviceId = deviceId;
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    _privateKey = privateKey;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyServerUrl, serverUrl);
    await prefs.setString(keyDeviceId, deviceId);
    await prefs.setString(keyAccessToken, accessToken);
    await prefs.setString(keyRefreshToken, refreshToken);
    await prefs.setString(keyPrivateKey, privateKey);
  }

  Future<void> updateAccessToken(String newToken) async {
    _accessToken = newToken;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(keyAccessToken, newToken);
  }

  Future<void> clearServerConfig() async {
    _serverUrl = '';
    _deviceId = null;
    _accessToken = null;
    _refreshToken = null;
    _privateKey = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(keyServerUrl);
    await prefs.remove(keyDeviceId);
    await prefs.remove(keyAccessToken);
    await prefs.remove(keyRefreshToken);
    await prefs.remove(keyPrivateKey);
  }

  String get currencySymbol {
    switch (_currency) {
      case 'USD':
        return '\$';
      case 'EUR':
        return '€';
      case 'KES':
        return 'KSh';
      case 'BIF':
        return 'FBu';
      default:
        return _currency;
    }
  }
}
