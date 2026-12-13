import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/nearby_scanner.dart';
import '../theme.dart';

/// صفحة كشف الأجهزة القريبة: تعرض شبكات/نقاط اتصال الواي فاي وأجهزة البلوتوث
/// الظاهرة حول التابلت بأسمائها، لمعرفة لو في حد في اللجنة فاتح بلوتوث أو هوتسبوت.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _scanner = NearbyScanner();
  late final TabController _tabs = TabController(length: 2, vsync: this);
  StreamSubscription<Map<dynamic, dynamic>>? _sub;

  ScannerStatus? _status;
  final Map<String, BtDevice> _bt = {};
  List<WifiNetwork> _wifi = [];
  bool _wifiFresh = true;

  bool _btScanning = false;
  bool _wifiScanning = false;
  String? _btError;
  String? _wifiError;
  DateTime? _lastScan;

  bool _showUnnamed = false;
  bool _nearOnly = false;
  bool _auto = false;
  Timer? _autoTimer;

  bool get _busy => _btScanning || _wifiScanning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_scanner.supported) {
      _sub = _scanner.events.listen(_onEvent, onError: (_) {});
      _refreshStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoTimer?.cancel();
    _sub?.cancel();
    _scanner.stopBluetooth();
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    try {
      final s = await _scanner.status();
      if (mounted) setState(() => _status = s);
    } catch (_) {}
  }

  void _onEvent(Map<dynamic, dynamic> e) {
    switch (e['type']) {
      case 'bt':
        final addr = '${e['address']}';
        final name = e['name'] as String?;
        final rssi = (e['rssi'] as num?)?.toInt();
        final major = (e['major'] as num?)?.toInt();
        final src = '${e['source']}';
        setState(() {
          final d = _bt[addr];
          if (d == null) {
            _bt[addr] = BtDevice(
              address: addr, name: name, rssi: rssi, major: major, sources: {src}, lastSeen: DateTime.now());
          } else {
            if (name != null && name.trim().isNotEmpty) d.name = name;
            if (rssi != null) d.rssi = rssi;
            d.major ??= major;
            d.sources.add(src);
            d.lastSeen = DateTime.now();
          }
        });
        break;
      case 'btFinished':
        setState(() => _btScanning = false);
        break;
      case 'bleFailed':
        // الـ Classic شغال لوحده، مش محتاجين نوقف الفحص.
        break;
    }
  }

  Future<void> _scanAll() async {
    if (_busy) return;
    await _refreshStatus();
    setState(() {
      _lastScan = DateTime.now();
      _bt.clear();
      _btError = null;
      _wifiError = null;
    });
    await Future.wait([_scanBluetooth(), _scanWifi()]);
  }

  Future<void> _scanBluetooth() async {
    setState(() => _btScanning = true);
    try {
      await _scanner.startBluetooth(seconds: 12);
    } on ScannerException catch (e) {
      if (mounted) {
        setState(() {
          _btScanning = false;
          _btError = e.messageAr;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _btScanning = false;
          _btError = ScannerException('failed').messageAr;
        });
      }
    }
  }

  Future<void> _scanWifi() async {
    setState(() => _wifiScanning = true);
    try {
      final r = await _scanner.scanWifi();
      if (mounted) {
        setState(() {
          _wifi = r.networks;
          _wifiFresh = r.fresh;
        });
      }
    } on ScannerException catch (e) {
      if (mounted) setState(() => _wifiError = e.messageAr);
    } catch (_) {
      if (mounted) setState(() => _wifiError = ScannerException('failed').messageAr);
    } finally {
      if (mounted) setState(() => _wifiScanning = false);
    }
  }

  void _toggleAuto(bool v) {
    setState(() => _auto = v);
    _autoTimer?.cancel();
    if (v) {
      _scanAll();
      // أندرويد يسمح بـ 4 عمليات فحص واي فاي كل دقيقتين، فـ 30 ثانية آمنة.
      _autoTimer = Timer.periodic(const Duration(seconds: 30), (_) => _scanAll());
    }
  }

  List<BtDevice> get _btVisible {
    final list = _bt.values.where((d) {
      if (!_showUnnamed && !d.hasName) return false;
      if (_nearOnly && proximityOf(d.rssi) == Proximity.far) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        // الموبايلات الأول، بعدين الأقرب.
        final pa = a.kind == BtKind.phone ? 0 : 1;
        final pb = b.kind == BtKind.phone ? 0 : 1;
        if (pa != pb) return pa - pb;
        return (b.rssi ?? -200).compareTo(a.rssi ?? -200);
      });
    return list;
  }

  List<WifiNetwork> get _wifiVisible {
    final list = _wifi.where((w) {
      if (!_showUnnamed && w.hidden) return false;
      if (_nearOnly && proximityOf(w.level) == Proximity.far) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        final pa = a.looksLikePhoneHotspot ? 0 : 1;
        final pb = b.looksLikePhoneHotspot ? 0 : 1;
        if (pa != pb) return pa - pb;
        return b.level.compareTo(a.level);
      });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    if (!_scanner.supported) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SurfaceCard(
            child: Text(ScannerException('platform').messageAr,
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.inkDim, height: 1.7)),
          ),
        ),
      );
    }

    final btList = _btVisible;
    final wifiList = _wifiVisible;
    final phones = _bt.values.where((d) => d.kind == BtKind.phone).length;
    final hotspots = _wifi.where((w) => w.looksLikePhoneHotspot).length;

    return NestedScrollView(
      headerSliverBuilder: (context, _) => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          sliver: SliverList.list(children: [
            _statusRow(),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _stat('${_bt.length}', 'أجهزة بلوتوث', sub: phones > 0 ? '$phones منها موبايل' : null)),
              const SizedBox(width: 10),
              Expanded(
                  child: _stat('${_wifi.length}', 'شبكات واي فاي',
                      sub: hotspots > 0 ? '$hotspots قد تكون هوتسبوت' : null)),
            ]),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _scanAll,
              icon: _busy
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.bg))
                  : const Icon(Icons.radar),
              label: Text(_busy ? 'جارٍ الفحص…' : 'فحص الأجهزة القريبة'),
            ),
            const SizedBox(height: 6),
            _switch('فحص تلقائي كل 30 ثانية', _auto, _toggleAuto),
            _switch('القريبة فقط (داخل اللجنة تقريبًا)', _nearOnly, (v) => setState(() => _nearOnly = v)),
            _switch('إظهار الأجهزة/الشبكات بدون اسم', _showUnnamed, (v) => setState(() => _showUnnamed = v)),
            if (_lastScan != null)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text('آخر فحص: ${TimeOfDay.fromDateTime(_lastScan!).format(context)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.inkDim)),
              ),
          ]),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _TabsHeader(TabBar(
            controller: _tabs,
            labelColor: AppColors.gold,
            unselectedLabelColor: AppColors.inkDim,
            indicatorColor: AppColors.gold,
            dividerColor: AppColors.line,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontFamily: 'Cairo'),
            tabs: [
              Tab(text: 'بلوتوث (${btList.length})'),
              Tab(text: 'واي فاي (${wifiList.length})'),
            ],
          )),
        ),
      ],
      body: TabBarView(
        controller: _tabs,
        children: [
          _listOr(
            error: _btError,
            scanning: _btScanning,
            emptyText: _lastScan == null
                ? 'اضغط «فحص الأجهزة القريبة» للبدء'
                : 'لم يتم العثور على أجهزة بلوتوث ظاهرة',
            children: [for (final d in btList) _BtTile(device: d)],
          ),
          _listOr(
            error: _wifiError,
            scanning: _wifiScanning,
            emptyText: _lastScan == null ? 'اضغط «فحص الأجهزة القريبة» للبدء' : 'لم يتم العثور على شبكات',
            banner: !_wifiFresh && _wifi.isNotEmpty
                ? 'أندرويد سمح بعدد محدود من عمليات الفحص — المعروض هو آخر نتيجة محفوظة، جرّب بعد دقيقة'
                : null,
            children: [for (final w in wifiList) _WifiTile(net: w)],
          ),
        ],
      ),
    );
  }

  Widget _listOr({
    String? error,
    required bool scanning,
    required String emptyText,
    String? banner,
    required List<Widget> children,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        if (error != null) _notice(error, AppColors.alert),
        if (banner != null) _notice(banner, AppColors.goldDim),
        if (scanning) const LinearProgressIndicator(minHeight: 2, color: AppColors.gold),
        if (children.isEmpty && error == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Text(scanning ? 'جارٍ البحث…' : emptyText,
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.inkDim)),
          ),
        ...children,
        const SizedBox(height: 16),
        const Text(
          'ملاحظات: يظهر هنا كل جهاز بلوتوث في وضع الظهور أو يبث إشارات BLE (سماعات، ساعات، موبايلات…)، '
          'وكل شبكة/هوتسبوت واي فاي حوالين التابلت. الموبايل اللي الواي فاي بتاعه شغال بس مش عامل هوتسبوت '
          'لا يمكن لأي تطبيق اكتشافه، وكذلك البلوتوث المفتوح لكن غير ظاهر. القرب محسوب من قوة الإشارة وهو تقريبي.',
          style: TextStyle(fontSize: 12, color: AppColors.inkDim, height: 1.7),
        ),
      ],
    );
  }

  Widget _notice(String text, Color color) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(text, style: const TextStyle(fontSize: 13, height: 1.6)),
            if (text == ScannerException('permission').messageAr)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(onPressed: openAppSettings, child: const Text('فتح الإعدادات')),
              ),
          ],
        ),
      );

  Widget _statusRow() {
    final s = _status;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip(Icons.bluetooth, 'بلوتوث التابلت', s?.bluetoothOn),
        _chip(Icons.wifi, 'واي فاي التابلت', s?.wifiOn),
        _chip(Icons.location_on_outlined, 'الموقع', s?.locationOn),
      ],
    );
  }

  Widget _chip(IconData icon, String label, bool? on) {
    final color = on == null ? AppColors.inkDim : (on ? AppColors.ok : AppColors.alertText);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 5),
        Text('$label: ${on == null ? '—' : (on ? 'شغال' : 'مقفول')}',
            style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _stat(String value, String label, {String? sub}) => SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.gold)),
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.inkDim)),
          if (sub != null)
            Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.alertText, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontSize: 13.5)),
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppColors.gold,
      );
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Container(color: AppColors.bg, child: tabBar);

  @override
  bool shouldRebuild(covariant _TabsHeader old) => true;
}

String _proximityLabel(Proximity p) => switch (p) {
      Proximity.veryNear => 'قريب جدًا',
      Proximity.near => 'قريب',
      Proximity.far => 'بعيد',
    };

Color _proximityColor(Proximity p) => switch (p) {
      Proximity.veryNear => AppColors.alertText,
      Proximity.near => AppColors.gold,
      Proximity.far => AppColors.inkDim,
    };

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.color = AppColors.inkDim});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w700)),
      );
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tags,
    required this.rssi,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> tags;
  final int? rssi;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final p = proximityOf(rssi);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight ? AppColors.alertDim : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlight ? AppColors.alert : AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: highlight ? AppColors.alertText : AppColors.gold),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.inkDim)),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: tags),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(_proximityLabel(p),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _proximityColor(p))),
              if (rssi != null)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text('$rssi dBm', style: const TextStyle(fontSize: 11.5, color: AppColors.inkDim)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BtTile extends StatelessWidget {
  const _BtTile({required this.device});
  final BtDevice device;

  @override
  Widget build(BuildContext context) {
    final d = device;
    final (IconData icon, String kind) = switch (d.kind) {
      BtKind.phone => (Icons.smartphone, 'موبايل'),
      BtKind.computer => (Icons.laptop, 'كمبيوتر/تابلت'),
      BtKind.audio => (Icons.headphones, 'سماعة/صوت'),
      BtKind.wearable => (Icons.watch, 'ساعة ذكية'),
      BtKind.other => (Icons.devices_other, 'جهاز آخر'),
      BtKind.unknown => (Icons.bluetooth, 'غير معروف'),
    };
    final suspicious = d.kind == BtKind.phone || d.kind == BtKind.audio || d.kind == BtKind.wearable;
    return _DeviceCard(
      icon: icon,
      title: d.hasName ? d.name! : 'جهاز بدون اسم',
      subtitle: d.address,
      rssi: d.rssi,
      highlight: suspicious && proximityOf(d.rssi) != Proximity.far,
      tags: [
        _Tag(kind, color: suspicious ? AppColors.alertText : AppColors.inkDim),
        for (final s in d.sources) _Tag(s == 'ble' ? 'BLE' : 'Classic'),
      ],
    );
  }
}

class _WifiTile extends StatelessWidget {
  const _WifiTile({required this.net});
  final WifiNetwork net;

  @override
  Widget build(BuildContext context) {
    final w = net;
    final hotspot = w.looksLikePhoneHotspot;
    return _DeviceCard(
      icon: hotspot ? Icons.wifi_tethering : Icons.wifi,
      title: w.hidden ? 'شبكة مخفية' : w.ssid,
      subtitle: w.bssid,
      rssi: w.level,
      highlight: hotspot && proximityOf(w.level) != Proximity.far,
      tags: [
        if (hotspot) const _Tag('قد يكون هوتسبوت موبايل', color: AppColors.alertText),
        _Tag(w.band),
      ],
    );
  }
}
