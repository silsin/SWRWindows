/// Response when setting WireGuard key
class AddWireGuardKeyResponse {
  final bool success;
  final String? ipAddress; // Assigned WireGuard IP
  final String? kemCiphertext1; // KEM Ciphertext

  AddWireGuardKeyResponse({
    required this.success,
    this.ipAddress,
    this.kemCiphertext1,
  });

  factory AddWireGuardKeyResponse.fromJson(Map<String, dynamic> json) {
    return AddWireGuardKeyResponse(
      success: json['success'] ?? false,
      ipAddress: json['ip_address'],
      kemCiphertext1: json['kem_ciphertext1'],
    );
  }
}
