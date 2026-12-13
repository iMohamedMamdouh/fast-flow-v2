package com.examattendance.exam_attendance

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.location.LocationManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * فاحص الأجهزة القريبة (أندرويد فقط):
 *  - Wi-Fi: الشبكات ونقاط الاتصال (Hotspot) المحيطة عبر WifiManager.
 *  - Bluetooth Classic: الأجهزة الظاهرة (Discoverable) عبر startDiscovery.
 *  - Bluetooth LE: الأجهزة التي تبث إعلانات BLE (سماعات، ساعات، موبايلات…).
 */
class MainActivity : FlutterActivity() {
    private val methodName = "exam_attendance/scanner"
    private val eventsName = "exam_attendance/scanner/events"

    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    private var classicReceiver: BroadcastReceiver? = null
    private var bleCallback: ScanCallback? = null
    private var bleStop: Runnable? = null

    private var wifiReceiver: BroadcastReceiver? = null
    private var wifiTimeout: Runnable? = null
    private var wifiPending: MethodChannel.Result? = null

    private val btAdapter: BluetoothAdapter?
        get() = (getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    private val wifi: WifiManager?
        get() = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, eventsName).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                sink = events
            }

            override fun onCancel(arguments: Any?) {
                sink = null
            }
        })

        MethodChannel(messenger, methodName).setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "startBluetooth" -> result.success(startBluetooth(call.argument<Int>("seconds") ?: 12))
                "stopBluetooth" -> {
                    stopBluetooth()
                    result.success(null)
                }
                "scanWifi" -> scanWifi(result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        stopBluetooth()
        finishWifi()
        super.onDestroy()
    }

    // ───────────────────────── حالة الأجهزة ─────────────────────────

    private fun locationEnabled(): Boolean {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            lm.isLocationEnabled
        } else {
            @Suppress("DEPRECATION")
            lm.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
    }

    private fun status(): Map<String, Any> = mapOf(
        "bluetoothSupported" to (btAdapter != null),
        "bluetoothOn" to (btAdapter?.isEnabled == true),
        "wifiSupported" to (wifi != null),
        "wifiOn" to (wifi?.isWifiEnabled == true),
        "locationOn" to locationEnabled(),
        "sdk" to Build.VERSION.SDK_INT,
    )

    private fun emit(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }

    // ───────────────────────── البلوتوث ─────────────────────────

    @SuppressLint("MissingPermission")
    private fun startBluetooth(seconds: Int): String {
        val adapter = btAdapter ?: return "unsupported"
        if (!adapter.isEnabled) return "off"
        stopBluetooth()

        // 1) Classic discovery
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                when (intent.action) {
                    BluetoothDevice.ACTION_FOUND -> {
                        val device = deviceExtra(intent) ?: return
                        val name = intent.getStringExtra(BluetoothDevice.EXTRA_NAME) ?: safeName(device)
                        val rssi = intent.getShortExtra(BluetoothDevice.EXTRA_RSSI, Short.MIN_VALUE)
                        val cls = classExtra(intent)?.majorDeviceClass ?: safeMajor(device)
                        emit(
                            mapOf(
                                "type" to "bt",
                                "source" to "classic",
                                "address" to device.address,
                                "name" to name,
                                "rssi" to if (rssi == Short.MIN_VALUE) null else rssi.toInt(),
                                "major" to cls,
                            )
                        )
                    }
                    BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> emit(mapOf("type" to "classicFinished"))
                }
            }
        }
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(receiver, filter)
        }
        classicReceiver = receiver

        var classicOk = false
        try {
            if (adapter.isDiscovering) adapter.cancelDiscovery()
            classicOk = adapter.startDiscovery()
        } catch (e: SecurityException) {
            stopBluetooth()
            return "permission"
        }

        // 2) BLE scan
        var bleOk = false
        val scanner = adapter.bluetoothLeScanner
        if (scanner != null) {
            val cb = object : ScanCallback() {
                override fun onScanResult(callbackType: Int, result: ScanResult) {
                    val d = result.device
                    val name = result.scanRecord?.deviceName ?: safeName(d)
                    emit(
                        mapOf(
                            "type" to "bt",
                            "source" to "ble",
                            "address" to d.address,
                            "name" to name,
                            "rssi" to result.rssi,
                            "major" to safeMajor(d),
                        )
                    )
                }

                override fun onBatchScanResults(results: MutableList<ScanResult>) {
                    results.forEach { onScanResult(0, it) }
                }

                override fun onScanFailed(errorCode: Int) {
                    emit(mapOf("type" to "bleFailed", "code" to errorCode))
                }
            }
            try {
                val settings = ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
                    .build()
                scanner.startScan(null, settings, cb)
                bleCallback = cb
                bleOk = true
            } catch (e: SecurityException) {
                // نكتفي بالـ Classic
            }
        }

        if (!classicOk && !bleOk) {
            stopBluetooth()
            return "failed"
        }

        val stop = Runnable {
            stopBluetooth()
            emit(mapOf("type" to "btFinished"))
        }
        bleStop = stop
        main.postDelayed(stop, seconds * 1000L)
        return "ok"
    }

    @SuppressLint("MissingPermission")
    private fun stopBluetooth() {
        bleStop?.let { main.removeCallbacks(it) }
        bleStop = null
        val adapter = btAdapter
        bleCallback?.let { cb ->
            try {
                adapter?.bluetoothLeScanner?.stopScan(cb)
            } catch (e: Exception) {
            }
        }
        bleCallback = null
        try {
            if (adapter?.isDiscovering == true) adapter.cancelDiscovery()
        } catch (e: SecurityException) {
        }
        classicReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (e: Exception) {
            }
        }
        classicReceiver = null
    }

    @SuppressLint("MissingPermission")
    private fun safeName(d: BluetoothDevice): String? = try {
        d.name
    } catch (e: SecurityException) {
        null
    }

    @SuppressLint("MissingPermission")
    private fun safeMajor(d: BluetoothDevice): Int? = try {
        d.bluetoothClass?.majorDeviceClass
    } catch (e: SecurityException) {
        null
    }

    private fun deviceExtra(intent: Intent): BluetoothDevice? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE)
        }

    private fun classExtra(intent: Intent): BluetoothClass? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(BluetoothDevice.EXTRA_CLASS, BluetoothClass::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(BluetoothDevice.EXTRA_CLASS)
        }

    // ───────────────────────── الواي فاي ─────────────────────────

    private fun scanWifi(result: MethodChannel.Result) {
        val wm = wifi
        if (wm == null) {
            result.error("unsupported", "Wi-Fi not supported", null)
            return
        }
        if (!wm.isWifiEnabled) {
            // الفحص يظل ممكنًا والواي فاي مقفول لو خاصية "البحث عن الشبكات دائمًا" مفعّلة.
            @Suppress("DEPRECATION")
            val scanAlways = wm.isScanAlwaysAvailable
            if (!scanAlways) {
                result.error("wifiOff", "Wi-Fi is off", null)
                return
            }
        }
        if (!locationEnabled()) {
            result.error("locationOff", "Location services are off", null)
            return
        }
        finishWifi()
        wifiPending = result

        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                deliverWifi(fresh = intent.getBooleanExtra(WifiManager.EXTRA_RESULTS_UPDATED, true))
            }
        }
        val filter = IntentFilter(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            registerReceiver(receiver, filter)
        }
        wifiReceiver = receiver

        @Suppress("DEPRECATION")
        val started = try {
            wm.startScan()
        } catch (e: SecurityException) {
            false
        }
        if (!started) {
            // أندرويد يحدّ الفحص (4 مرات كل دقيقتين) — نرجّع آخر نتائج محفوظة.
            deliverWifi(fresh = false)
            return
        }
        val timeout = Runnable { deliverWifi(fresh = false) }
        wifiTimeout = timeout
        main.postDelayed(timeout, 10_000L)
    }

    @SuppressLint("MissingPermission")
    private fun deliverWifi(fresh: Boolean) {
        val pending = wifiPending ?: return
        wifiPending = null
        finishWifi()
        try {
            val list = wifi?.scanResults.orEmpty().map { r ->
                @Suppress("DEPRECATION")
                val ssid = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    r.wifiSsid?.toString()?.removeSurrounding("\"")
                } else {
                    r.SSID
                }
                mapOf(
                    "ssid" to (ssid ?: ""),
                    "bssid" to r.BSSID,
                    "level" to r.level,
                    "frequency" to r.frequency,
                )
            }
            pending.success(mapOf("fresh" to fresh, "results" to list))
        } catch (e: SecurityException) {
            pending.error("permission", e.message, null)
        }
    }

    private fun finishWifi() {
        wifiTimeout?.let { main.removeCallbacks(it) }
        wifiTimeout = null
        wifiReceiver?.let {
            try {
                unregisterReceiver(it)
            } catch (e: Exception) {
            }
        }
        wifiReceiver = null
    }
}
