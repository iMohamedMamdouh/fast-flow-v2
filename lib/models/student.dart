import 'dart:convert';

class Student {
  Student({
    required this.name,
    required this.committee,
    this.phone = '',
    this.guardianPhone = '',
    required this.time,
    this.flagged = false,
  });

  final String name;
  final String committee;
  final String phone;
  final String guardianPhone;
  final DateTime time;
  bool flagged;

  /// مفتاح منع التكرار: نفس الاسم + نفس اللجنة = نفس الطالب.
  String get key => keyFor(name, committee);

  static String keyFor(String name, String committee) => '$name|$committee';

  Map<String, dynamic> toJson() => {
        'name': name,
        'committee': committee,
        'phone': phone,
        'guardianPhone': guardianPhone,
        'time': time.toIso8601String(),
        'flagged': flagged,
      };

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        name: '${j['name'] ?? ''}',
        committee: '${j['committee'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        guardianPhone: '${j['guardianPhone'] ?? ''}',
        time: DateTime.tryParse('${j['time']}') ?? DateTime.now(),
        flagged: j['flagged'] == true,
      );
}

/// بيانات الطالب كما يحملها رمز QR (نفس صيغة نسخة الويب).
class StudentPayload {
  const StudentPayload({required this.name, required this.committee, this.phone = '', this.guardianPhone = ''});

  final String name;
  final String committee;
  final String phone;
  final String guardianPhone;

  String toQrString() => jsonEncode({
        'name': name,
        'committee': committee,
        'phone': phone,
        'guardianPhone': guardianPhone,
      });

  /// يرجّع null لو الرمز مش JSON، ويرمي [FormatException] لو البيانات ناقصة.
  static StudentPayload? tryParse(String raw) {
    Object? data;
    try {
      data = jsonDecode(raw.trim());
    } catch (_) {
      return null;
    }
    if (data is! Map) return null;
    final name = '${data['name'] ?? ''}'.trim();
    final committee = '${data['committee'] ?? ''}'.trim();
    if (name.isEmpty || committee.isEmpty) {
      throw const FormatException('incomplete');
    }
    return StudentPayload(
      name: name,
      committee: committee,
      phone: '${data['phone'] ?? ''}'.trim(),
      guardianPhone: '${data['guardianPhone'] ?? ''}'.trim(),
    );
  }
}
