/// Helper class for parsing time or duration strings from API
class Time {
  final String value; // Raw string value e.g. "123456"

  Time({required this.value});

  factory Time.fromJson(dynamic json) {
    return Time(value: json.toString());
  }

  int get asInt => int.tryParse(value) ?? 0;
}
