import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../models/student.dart';
import '../theme.dart';

class GenerateScreen extends StatefulWidget {
  const GenerateScreen({super.key});

  @override
  State<GenerateScreen> createState() => _GenerateScreenState();
}

class _GenerateScreenState extends State<GenerateScreen> {
  final _name = TextEditingController();
  final _committee = TextEditingController();
  final _phone = TextEditingController();
  final _guardian = TextEditingController();
  String? _data;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _committee, _phone, _guardian]) {
      c.dispose();
    }
    super.dispose();
  }

  void _generate() {
    final name = _name.text.trim();
    final committee = _committee.text.trim();
    FocusScope.of(context).unfocus();
    if (name.isEmpty || committee.isEmpty) {
      setState(() {
        _data = null;
        _error = 'اكتب الاسم ورقم اللجنة الأول';
      });
      return;
    }
    setState(() {
      _error = null;
      _data = StudentPayload(
        name: name,
        committee: committee,
        phone: _phone.text.trim(),
        guardianPhone: _guardian.text.trim(),
      ).toQrString();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(controller: _name, decoration: const InputDecoration(hintText: 'اسم الطالب')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: _committee,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: 'رقم اللجنة')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(hintText: 'رقم تليفون الطالب')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: _guardian,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(hintText: 'رقم تليفون ولي الأمر')),
                  const SizedBox(height: 14),
                  FilledButton(onPressed: _generate, child: const Text('توليد رمز QR')),
                  const SizedBox(height: 18),
                  Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                    alignment: Alignment.center,
                    child: _data != null
                        ? QrImageView(
                            data: _data!,
                            version: QrVersions.auto,
                            errorCorrectionLevel: QrErrorCorrectLevel.M,
                            size: 260,
                            backgroundColor: Colors.white,
                          )
                        : Text(_error ?? '', style: const TextStyle(color: Color(0xFF555555), fontSize: 13)),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'افتح التطبيق على جهاز تاني (أو اطبع الرمز)، وفي تبويب «تسجيل الدخول» شغّل الكاميرا ووجّهها نحو الرمز، فيتسجّل حضور الطالب تلقائيًا ويظهر في لوحة المتابعة.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.inkDim, height: 1.7),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
