import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/student.dart';

class CheckInResult {
  const CheckInResult({required this.payload, required this.duplicate, required this.time});
  final StudentPayload payload;
  final bool duplicate;
  final DateTime time;
}

/// حفظ الحضور على الجهاز نفسه، فلا يُمسح عند إغلاق التطبيق.
class AttendanceStore extends ChangeNotifier {
  static const storageKey = 'examAttendanceState_v1';

  final List<Student> _students = [];
  List<Student> get students => List.unmodifiable(_students);
  int get total => _students.length;
  int get flaggedCount => _students.where((s) => s.flagged).length;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    _students.clear();
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List;
        _students.addAll(list.map((e) => Student.fromJson(Map<String, dynamic>.from(e as Map))));
      } catch (_) {
        // بيانات تالفة: نبدأ من جديد.
      }
    }
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(_students.map((s) => s.toJson()).toList()));
  }

  CheckInResult checkIn(StudentPayload p) {
    final key = Student.keyFor(p.name, p.committee);
    final existing = _students.where((s) => s.key == key);
    if (existing.isNotEmpty) {
      return CheckInResult(payload: p, duplicate: true, time: existing.first.time);
    }
    final now = DateTime.now();
    _students.add(Student(
      name: p.name,
      committee: p.committee,
      phone: p.phone,
      guardianPhone: p.guardianPhone,
      time: now,
    ));
    _save();
    notifyListeners();
    return CheckInResult(payload: p, duplicate: false, time: now);
  }

  void toggleFlag(Student s) {
    s.flagged = !s.flagged;
    _save();
    notifyListeners();
  }

  void clearAll() {
    _students.clear();
    _save();
    notifyListeners();
  }
}
