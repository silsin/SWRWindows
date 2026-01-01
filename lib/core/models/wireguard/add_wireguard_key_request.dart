/// Request to set WireGuard public key
class AddWireGuardKeyRequest {
  final String sessionToken;
  final String publicKey;
  final String? connectedPublicKey;
  final String? kemPublicKey1;
  final String? kemLibraryVersion;

  AddWireGuardKeyRequest({
    required this.sessionToken,
    required this.publicKey,
    this.connectedPublicKey,
    this.kemPublicKey1,
    this.kemLibraryVersion,
  });

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = {
      'session_token': sessionToken,
      'public_key': publicKey,
    };

    if (connectedPublicKey != null) {
      data['connected_public_key'] = connectedPublicKey;
    }
    if (kemPublicKey1 != null) {
      data['kem_public_key1'] = kemPublicKey1;
    }
    if (kemLibraryVersion != null) {
      data['kem_library_version'] = kemLibraryVersion;
    }

    return data;
  }
}
