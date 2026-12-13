import 'package:material_ui/material_ui.dart';

import '../services/attendance_store.dart';
import 'board_screen.dart';
import 'devices_screen.dart';
import 'generate_screen.dart';
import 'scan_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final AttendanceStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  static const _titles = ['تسجيل الدخول', 'لوحة المتابعة', 'توليد QR تجريبي', 'فحص الأجهزة القريبة'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('نظام حضور الامتحان', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
            Text(_titles[_index],
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
          ],
        ),
        toolbarHeight: 68,
      ),
      body: IndexedStack(
        index: _index,
        children: [
          ScanScreen(store: widget.store, active: _index == 0),
          BoardScreen(store: widget.store),
          const GenerateScreen(),
          const DevicesScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.qr_code_scanner), label: 'تسجيل الدخول'),
          NavigationDestination(icon: Icon(Icons.fact_check_outlined), label: 'المتابعة'),
          NavigationDestination(icon: Icon(Icons.qr_code_2), label: 'توليد QR'),
          NavigationDestination(icon: Icon(Icons.wifi_tethering), label: 'الأجهزة'),
        ],
      ),
    );
  }
}
