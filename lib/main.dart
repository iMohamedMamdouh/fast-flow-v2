import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_screen.dart';
import 'services/attendance_store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar_EG');
  final store = AttendanceStore();
  await store.load();
  runApp(ExamAttendanceApp(store: store));
}

class ExamAttendanceApp extends StatelessWidget {
  const ExamAttendanceApp({super.key, required this.store});

  final AttendanceStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'نظام حضور الامتحان',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: HomeScreen(store: store),
    );
  }
}
