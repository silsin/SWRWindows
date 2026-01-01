/// Generic response model for API calls
class GeneralResponse {
  final bool success;
  final int code;
  final String description;

  GeneralResponse({
    required this.success,
    required this.code,
    required this.description,
  });

  factory GeneralResponse.fromJson(Map<String, dynamic> json) {
    return GeneralResponse(
      success: json['success'] ?? false,
      code: json['code'] ?? 0,
      description: json['description'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'code': code,
      'description': description,
    };
  }
}
