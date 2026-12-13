import 'package:exam_attendance/models/student.dart';
import 'package:exam_attendance/services/nearby_scanner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StudentPayload.tryParse', () {
    test('يقرأ صيغة JSON المستخدمة في نسخة الويب', () {
      final p = StudentPayload.tryParse(
          '{"name":"محمد علي","committee":"12","phone":"01000000000","guardianPhone":"01111111111"}');
      expect(p, isNotNull);
      expect(p!.name, 'محمد علي');
      expect(p.committee, '12');
      expect(p.guardianPhone, '01111111111');
    });

    test('يرجّع null لو النص مش JSON', () {
      expect(StudentPayload.tryParse('hello'), isNull);
    });

    test('يرمي FormatException لو البيانات ناقصة', () {
      expect(() => StudentPayload.tryParse('{"name":"x"}'), throwsFormatException);
    });

    test('ذهاب وعودة', () {
      const p = StudentPayload(name: 'أ', committee: '3');
      expect(StudentPayload.tryParse(p.toQrString())!.committee, '3');
    });
  });

  test('Student JSON round trip', () {
    final s = Student(name: 'أ', committee: '1', time: DateTime(2026, 1, 1, 9), flagged: true);
    final back = Student.fromJson(s.toJson());
    expect(back.key, s.key);
    expect(back.flagged, isTrue);
    expect(back.time, s.time);
  });

  test('تقدير القرب وتخمين الهوتسبوت', () {
    expect(proximityOf(-50), Proximity.veryNear);
    expect(proximityOf(-70), Proximity.near);
    expect(proximityOf(-90), Proximity.far);
    expect(btKindFromMajor(0x0200), BtKind.phone);
    const w = WifiNetwork(ssid: "Ahmed's iPhone", bssid: '', level: -50, frequency: 2412);
    expect(w.looksLikePhoneHotspot, isTrue);
    const home = WifiNetwork(ssid: 'WE_12AB34', bssid: '', level: -50, frequency: 5180);
    expect(home.looksLikePhoneHotspot, isFalse);
    expect(home.band, '5GHz');
  });
}
