import 'package:material_ui/material_ui.dart';

import '../models/student.dart';
import '../services/attendance_store.dart';
import '../theme.dart';
import '../widgets/result_card.dart' show formatTime;

class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key, required this.store});

  final AttendanceStore store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final students = store.students;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Row(
              children: [
                Expanded(child: _Stat(value: store.total, label: 'إجمالي الحضور')),
                const SizedBox(width: 10),
                Expanded(child: _Stat(value: store.flaggedCount, label: 'حالات اشتباه')),
              ],
            ),
            const SizedBox(height: 16),
            SurfaceCard(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: students.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40, horizontal: 10),
                      child: Text('لا يوجد طلاب مسجلين حتى الآن',
                          textAlign: TextAlign.center, style: TextStyle(color: AppColors.inkDim, fontSize: 14)),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < students.length; i++)
                          _StudentRow(student: students[i], last: i == students.length - 1, store: store),
                      ],
                    ),
            ),
            if (students.isNotEmpty) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => _confirmClear(context),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('مسح كل البيانات (بداية امتحان جديد)'),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('مسح كل البيانات؟'),
        content: const Text('سيتم حذف كل سجلات الحضور وحالات الاشتباه من هذا الجهاز. لا يمكن التراجع.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('مسح', style: TextStyle(color: AppColors.alertText)),
          ),
        ],
      ),
    );
    if (ok == true) store.clearAll();
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.gold)),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.inkDim)),
        ],
      ),
    );
  }
}

class _StudentRow extends StatelessWidget {
  const _StudentRow({required this.student, required this.last, required this.store});
  final Student student;
  final bool last;
  final AttendanceStore store;

  @override
  Widget build(BuildContext context) {
    final s = student;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: s.flagged ? AppColors.alertDim : null,
        borderRadius: BorderRadius.circular(8),
        border: last ? null : const Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('لجنة ${s.committee}  •  ${formatTime(s.time)}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.inkDim)),
                if (s.phone.isNotEmpty || s.guardianPhone.isNotEmpty)
                  Text(
                    [
                      if (s.phone.isNotEmpty) 'الطالب: ${s.phone}',
                      if (s.guardianPhone.isNotEmpty) 'ولي الأمر: ${s.guardianPhone}',
                    ].join('  •  '),
                    style: const TextStyle(fontSize: 12, color: AppColors.inkDim),
                  ),
                const SizedBox(height: 6),
                _Pill(flagged: s.flagged),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              backgroundColor: s.flagged ? AppColors.alert : null,
              foregroundColor: s.flagged ? Colors.white : AppColors.alertText,
              side: const BorderSide(color: AppColors.alert),
              textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
            ),
            onPressed: () => store.toggleFlag(s),
            child: Text(s.flagged ? 'إلغاء الإبلاغ' : 'إبلاغ عن اشتباه'),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.flagged});
  final bool flagged;

  @override
  Widget build(BuildContext context) {
    final color = flagged ? AppColors.alertText : AppColors.ok;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: (flagged ? AppColors.alert : AppColors.ok).withValues(alpha: flagged ? 0.2 : 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(flagged ? 'مشتبه به' : 'عادي',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
    );
  }
}
