import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/student.dart';
import '../services/attendance_store.dart';
import '../theme.dart';
import '../widgets/result_card.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key, required this.store, required this.active});

  final AttendanceStore store;

  /// false لما المستخدم ينتقل لتبويب تاني، فنقفل الكاميرا.
  final bool active;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  final _controller = MobileScannerController(
    autoStart: false,
    facing: CameraFacing.back,
    formats: const [BarcodeFormat.qrCode],
  );

  bool _streaming = false;
  String _status = '';
  CheckInResult? _last;
  bool _manualOpen = false;
  String _lastRaw = '';
  DateTime _lastDecode = DateTime.fromMillisecondsSinceEpoch(0);

  final _mName = TextEditingController();
  final _mCommittee = TextEditingController();
  final _mPhone = TextEditingController();
  final _mGuardian = TextEditingController();

  @override
  void didUpdateWidget(covariant ScanScreen old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active && _streaming) _stopCamera();
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final c in [_mName, _mCommittee, _mPhone, _mGuardian]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _startCamera() async {
    setState(() => _status = 'جارٍ فتح الكاميرا…');
    try {
      await _controller.start();
      if (!mounted) return;
      setState(() {
        _streaming = true;
        _status = 'وجّه رمز QR داخل الإطار';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = 'تعذّر فتح الكاميرا — تأكد من السماح للتطبيق باستخدامها');
    }
  }

  Future<void> _stopCamera() async {
    await _controller.stop();
    if (!mounted) return;
    setState(() {
      _streaming = false;
      _status = '';
    });
  }

  void _onDetect(BarcodeCapture capture) {
    final raw = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
    if (raw == null) return;
    final now = DateTime.now();
    // نفس منطق نسخة الويب: تجاهل القراءات المتكررة خلال 1.2 ثانية.
    if (now.difference(_lastDecode).inMilliseconds < 1200) return;
    if (raw == _lastRaw && now.difference(_lastDecode).inSeconds < 4) return;
    _lastDecode = now;
    _lastRaw = raw;
    _handleScan(raw);
  }

  void _handleScan(String raw) {
    StudentPayload? p;
    try {
      p = StudentPayload.tryParse(raw);
    } on FormatException {
      setState(() => _status = 'بيانات الطالب في الرمز غير مكتملة');
      return;
    }
    if (p == null) {
      setState(() => _status = 'رمز QR غير مقروء بالصيغة المتوقعة');
      return;
    }
    _checkIn(p);
  }

  void _checkIn(StudentPayload p) {
    final r = widget.store.checkIn(p);
    if (r.duplicate) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _last = r;
      _status = _streaming ? 'وجّه رمز QR داخل الإطار' : '';
    });
  }

  void _manualSubmit() {
    final name = _mName.text.trim();
    final committee = _mCommittee.text.trim();
    if (name.isEmpty || committee.isEmpty) {
      setState(() => _status = 'اكتب اسم الطالب ورقم اللجنة على الأقل');
      return;
    }
    _checkIn(StudentPayload(
      name: name,
      committee: committee,
      phone: _mPhone.text.trim(),
      guardianPhone: _mGuardian.text.trim(),
    ));
    for (final c in [_mName, _mCommittee, _mPhone, _mGuardian]) {
      c.clear();
    }
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: const Color(0xFF081222),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.line),
                          ),
                          child: _streaming ? _cameraView() : _cameraOff(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 22,
                        child: Text(_status,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 14, color: AppColors.inkDim)),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _streaming ? _stopCamera : _startCamera,
                        child: Text(_streaming ? 'إيقاف الكاميرا' : 'تشغيل الكاميرا'),
                      ),
                      if (_streaming) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _controller.toggleTorch(),
                          icon: const Icon(Icons.flashlight_on_outlined, size: 18),
                          label: const Text('الفلاش'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() => _manualOpen = !_manualOpen),
                          child: const Text('أو أدخل بيانات الطالب يدويًا للتجربة',
                              style: TextStyle(
                                  color: AppColors.goldDim, fontSize: 13, decoration: TextDecoration.underline)),
                        ),
                      ),
                      if (_manualOpen) ...[
                        const SizedBox(height: 6),
                        TextField(controller: _mName, decoration: const InputDecoration(hintText: 'اسم الطالب')),
                        const SizedBox(height: 10),
                        TextField(
                            controller: _mCommittee,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: 'رقم اللجنة')),
                        const SizedBox(height: 10),
                        TextField(
                            controller: _mPhone,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(hintText: 'رقم تليفون الطالب')),
                        const SizedBox(height: 10),
                        TextField(
                            controller: _mGuardian,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(hintText: 'رقم تليفون ولي الأمر')),
                        const SizedBox(height: 10),
                        OutlinedButton(onPressed: _manualSubmit, child: const Text('تسجيل الدخول يدويًا')),
                      ],
                    ],
                  ),
                ),
                if (_last != null) ...[
                  const SizedBox(height: 16),
                  ResultCard(result: _last!, key: ValueKey(_last)),
                ],
                const SizedBox(height: 14),
                const Text(
                  'يتوقع التطبيق أن يحمل رمز QR بيانات الطالب بصيغة JSON، مثال:',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkDim, height: 1.7),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(6)),
                  child: const Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      '{"name":"محمد علي","committee":"12","phone":"01000000000","guardianPhone":"01111111111"}',
                      style: TextStyle(fontSize: 12, fontFamily: 'monospace'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _cameraOff() => const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('اضغط «تشغيل الكاميرا» لبدء مسح رمز QR',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.inkDim, fontSize: 14)),
        ),
      );

  Widget _cameraView() => Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('تعذّر تشغيل الكاميرا: ${error.errorCode.name}',
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.inkDim)),
              ),
            ),
          ),
          IgnorePointer(
            child: FractionallySizedBox(
              widthFactor: 0.72,
              heightFactor: 0.72,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.gold.withValues(alpha: 0.6), width: 2),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      );
}
