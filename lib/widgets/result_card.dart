import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/attendance_store.dart';
import '../theme.dart';

String formatTime(DateTime t) => DateFormat('h:mm:ss a', 'ar_EG').format(t);

class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.result});

  final CheckInResult result;

  @override
  Widget build(BuildContext context) {
    final p = result.payload;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.96, end: 1),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      builder: (context, v, child) => Opacity(
        opacity: ((v - 0.96) / 0.04).clamp(0, 1),
        child: Transform.scale(scale: v, child: child),
      ),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        borderColor: result.duplicate ? AppColors.alert : AppColors.ok,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(p.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            _row('اللجنة', p.committee),
            if (p.phone.isNotEmpty) _row('تليفون الطالب', p.phone),
            result.duplicate ? _row('الحالة', 'مسجل دخوله من قبل') : _row('الوقت', formatTime(result.time)),
          ],
        ),
      ),
    );
  }

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(k, style: const TextStyle(fontSize: 13.5, color: AppColors.inkDim)),
            Text(v, style: const TextStyle(fontSize: 13.5, color: AppColors.inkDim)),
          ],
        ),
      );
}
