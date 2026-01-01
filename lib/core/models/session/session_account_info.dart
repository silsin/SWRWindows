/// Account information used in session responses
// NOTE: Ideally this would be in account/account.dart but to avoid circular deps
// and match the planned structure, I will create the full Account model separately
// and import it in session_new_response.dart.
// However, SessionAccountInfo is for traffic view endpoint.

class SessionAccountInfo {
  final bool success;
  final String accountName;
  final String traffic; // Total traffic strings
  final String upload;
  final String download;
  final String remaining;
  final String total;
  final int expire;
  final String period;

  SessionAccountInfo({
    required this.success,
    required this.accountName,
    required this.traffic,
    required this.upload,
    required this.download,
    required this.remaining,
    required this.total,
    required this.expire,
    required this.period,
  });

  factory SessionAccountInfo.fromJson(Map<String, dynamic> json) {
    return SessionAccountInfo(
      success: json['success'] ?? false,
      accountName: json['account'] ?? '',
      traffic: json['traffic'] ?? '0',
      upload: json['upload'] ?? '0',
      download: json['download'] ?? '0',
      remaining: json['remaining'] ?? '0',
      total: json['total'] ?? '0',
      expire: json['expire'] ?? 0,
      period: json['period'] ?? '',
    );
  }
}
