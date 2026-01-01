/// Generic body for API requests usually containing just the API key
class GeneralBody {
  final String key;

  GeneralBody({required this.key});

  Map<String, dynamic> toJson() {
    return {
      'key': key,
    };
  }
}
