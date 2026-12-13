import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// نوع الجهاز حسب تصنيف البلوتوث (BluetoothClass.Device.Major).
enum BtKind { phone, computer, audio, wearable, other, unknown }

BtKind btKindFromMajor(int? major) {
  switch (major) {
    case 0x0200:
      return BtKind.phone;
    case 0x0100:
      return BtKind.computer;
    case 0x0400:
      return BtKind.audio;
    case 0x0700:
      return BtKind.wearable;
    case null:
    case 0x1F00:
      return BtKind.unknown;
    default:
      return BtKind.other;
  }
}

class BtDevice {
  BtDevice({required this.address, this.name, this.rssi, this.major, required this.sources, required this.lastSeen});

  final String address;
  String? name;
  int? rssi;
  int? major;
  final Set<String> sources; // classic / ble
  DateTime lastSeen;

  BtKind get kind => btKindFromMajor(major);
  bool get hasName => name != null && name!.trim().isNotEmpty;
}

class WifiNetwork {
  const WifiNetwork({required this.ssid, required this.bssid, required this.level, required this.frequency});

  final String ssid;
  final String bssid;
  final int level;
  final int frequency;

  bool get hidden => ssid.trim().isEmpty;
  String get band => frequency >= 5900 ? '6GHz' : (frequency >= 4900 ? '5GHz' : '2.4GHz');

  /// تخمين تقريبي: أسماء شائعة لنقاط اتصال الموبايلات (Hotspot).
  bool get looksLikePhoneHotspot {
    final s = ssid.toLowerCase();
    const hints = [
      'iphone', 'ipad', 'android', 'androidap', 'galaxy', 'samsung', 'redmi', 'xiaomi', 'poco',
      'oppo', 'realme', 'vivo', 'huawei', 'honor', 'infinix', 'tecno', 'itel', 'nokia', 'oneplus',
      'pixel', 'motorola', 'moto ', 'hotspot', 'direct-',
    ];
    return hints.any(s.contains);
  }
}

class WifiScanResult {
  const WifiScanResult({required this.fresh, required this.networks});
  final bool fresh; // false = أندرويد رفض فحص جديد ورجّع آخر نتائج محفوظة
  final List<WifiNetwork> networks;
}

class ScannerStatus {
  const ScannerStatus({
    required this.bluetoothSupported,
    required this.bluetoothOn,
    required this.wifiSupported,
    required this.wifiOn,
    required this.locationOn,
  });

  final bool bluetoothSupported;
  final bool bluetoothOn;
  final bool wifiSupported;
  final bool wifiOn;
  final bool locationOn;
}

class ScannerException implements Exception {
  ScannerException(this.code);
  final String code;

  String get messageAr {
    switch (code) {
      case 'off':
        return 'البلوتوث مقفول على هذا الجهاز — شغّله الأول ثم ابدأ الفحص';
      case 'wifiOff':
        return 'الواي فاي مقفول على هذا الجهاز — شغّله الأول ثم ابدأ الفحص';
      case 'locationOff':
        return 'خدمة الموقع (GPS) مقفولة — أندرويد يشترط تشغيلها لقراءة الشبكات المحيطة';
      case 'permission':
        return 'لم يتم منح الصلاحيات المطلوبة — افتح إعدادات التطبيق واسمح بها';
      case 'unsupported':
        return 'هذا الجهاز لا يدعم الفحص المطلوب';
      case 'platform':
        return 'فحص الأجهزة القريبة متاح على أندرويد فقط (iOS لا يسمح للتطبيقات بقراءة الشبكات المحيطة)';
      default:
        return 'تعذّر بدء الفحص — حاول تاني';
    }
  }
}

/// غلاف حول القناة الأصلية في MainActivity.kt.
class NearbyScanner {
  static const _method = MethodChannel('exam_attendance/scanner');
  static const _events = EventChannel('exam_attendance/scanner/events');

  Stream<Map<dynamic, dynamic>>? _stream;
  Stream<Map<dynamic, dynamic>> get events =>
      _stream ??= _events.receiveBroadcastStream().map((e) => e as Map<dynamic, dynamic>);

  bool get supported => Platform.isAndroid;

  Future<ScannerStatus> status() async {
    if (!supported) throw ScannerException('platform');
    final m = await _method.invokeMapMethod<String, dynamic>('status') ?? {};
    return ScannerStatus(
      bluetoothSupported: m['bluetoothSupported'] == true,
      bluetoothOn: m['bluetoothOn'] == true,
      wifiSupported: m['wifiSupported'] == true,
      wifiOn: m['wifiOn'] == true,
      locationOn: m['locationOn'] == true,
    );
  }

  /// يطلب صلاحيات البلوتوث + الموقع. يرجّع true لو اتمنحت.
  Future<bool> requestBluetoothPermissions() async {
    final res = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final scan = res[Permission.bluetoothScan]?.isGranted ?? false;
    final loc = res[Permission.locationWhenInUse]?.isGranted ?? false;
    return scan && loc;
  }

  Future<bool> requestWifiPermissions() async {
    final res = await [
      Permission.locationWhenInUse,
      Permission.nearbyWifiDevices,
    ].request();
    return res[Permission.locationWhenInUse]?.isGranted ?? false;
  }

  Future<void> startBluetooth({int seconds = 12}) async {
    if (!supported) throw ScannerException('platform');
    if (!await requestBluetoothPermissions()) throw ScannerException('permission');
    final r = await _method.invokeMethod<String>('startBluetooth', {'seconds': seconds});
    if (r != 'ok') throw ScannerException(r ?? 'failed');
  }

  Future<void> stopBluetooth() async {
    if (!supported) return;
    await _method.invokeMethod('stopBluetooth');
  }

  Future<WifiScanResult> scanWifi() async {
    if (!supported) throw ScannerException('platform');
    if (!await requestWifiPermissions()) throw ScannerException('permission');
    try {
      final m = await _method.invokeMapMethod<String, dynamic>('scanWifi') ?? {};
      final list = (m['results'] as List? ?? const [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .map((e) => WifiNetwork(
                ssid: '${e['ssid'] ?? ''}',
                bssid: '${e['bssid'] ?? ''}',
                level: (e['level'] as num?)?.toInt() ?? -100,
                frequency: (e['frequency'] as num?)?.toInt() ?? 0,
              ))
          .toList()
        ..sort((a, b) => b.level.compareTo(a.level));
      return WifiScanResult(fresh: m['fresh'] == true, networks: list);
    } on PlatformException catch (e) {
      throw ScannerException(e.code);
    }
  }
}

/// تقدير القرب من قوة الإشارة (RSSI بالـ dBm). تقريبي ويتأثر بالحوائط والأجسام.
enum Proximity { veryNear, near, far }

Proximity proximityOf(int? rssi) {
  if (rssi == null) return Proximity.far;
  if (rssi >= -60) return Proximity.veryNear;
  if (rssi >= -75) return Proximity.near;
  return Proximity.far;
}
