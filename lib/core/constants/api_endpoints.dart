/// API Endpoints for IVPN API
class ApiEndpoints {
  // Base configuration
  static const String baseUrl = 'https://panel.swrshop.xyz/'; // Change to your server URL
  static const String apiKey = 'SWR@PP-Key{TGTewre5t3434tgds+_+ssfghyhr5re634%*_*%4rg3344}';

  // ============ SESSION MANAGEMENT ============
  static const String login = '/api/app/login';
  static const String sessionInfo = '/api/app/info';
  static const String logout = '/api/app/logout';
  static const String deleteAllSessions = '/api/app/delete/all';
  static const String changePassword = '/api/app/changepassword';
  static const String deleteAccount = '/api/app/deleteaccount';

  // ============ SERVER MANAGEMENT ============
  static const String allServers = '/api/app/allserver/id';
  static const String changeCountry = '/api/app/changecountry';
  static const String sendPoints = '/api/app/points';
  static const String lastConnection = '/api/app/lastconnection';

  // ============ FAVORITES MANAGEMENT ============
  static const String addFavorite = '/api/app/favorite/add';
  static const String removeFavorite = '/api/app/favorite/remove';
  static const String viewFavorites = '/api/app/favorite/view';

  // ============ PROTOCOL & SETTINGS ============
  static const String changeProtocol = '/api/app/changeprotocol';
  static const String appData = '/api/app/data';

  // ============ ACCOUNT INFORMATION ============
  static const String viewTraffic = '/api/app/viewtraffic';
  static const String setPushId = '/api/app/pushid';

  // ============ LOCATION ============
  static const String lookup = '/api/app/lookup';

  // ============ WIREGUARD ============
  static const String setWireGuardKey = '/v4/session/wg/set';

  // ============ SUBSCRIPTIONS (Optional) ============
  static const String processAndroid = '/subscriptions/android';
  static const String validateAccount = '/subscriptions/validate';
  static const String newAccount = '/v4/account/new';
  static const String initialPayment = '/v4/account/payment/android/initial';
  static const String addFunds = '/v4/account/payment/android/add';
}
