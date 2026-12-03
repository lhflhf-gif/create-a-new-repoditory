import 'dart:io';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// 蓝牙扫描前置检查结果
class BlePrerequisiteResult {
  final bool ready;
  final String? title;
  final String? message;
  final bool needsAppSettings;
  final bool needsBluetoothOn;
  final bool needsLocationOn;

  const BlePrerequisiteResult({
    required this.ready,
    this.title,
    this.message,
    this.needsAppSettings = false,
    this.needsBluetoothOn = false,
    this.needsLocationOn = false,
  });

  static const BlePrerequisiteResult ok = BlePrerequisiteResult(ready: true);
}

/// Android 12+ 蓝牙与定位动态权限及开关状态检查服务
class BlePermissionService {
  /// 扫描前一键校验：动态权限 + 蓝牙适配器状态 + 定位服务开关
  Future<BlePrerequisiteResult> ensureScanPrerequisites() async {
    // 1. 硬件支持检查
    final supported = await FlutterBluePlus.isSupported;
    if (!supported) {
      return const BlePrerequisiteResult(
        ready: false,
        title: '设备不支持低功耗蓝牙',
        message: '当前设备未检测到 BLE 蓝牙硬件模块，您可使用首页右上角【虚拟硬件演示】体验完整功能。',
      );
    }

    // 2. Android 12+ (API 31+) 动态申请 BLUETOOTH_SCAN、BLUETOOTH_CONNECT 和定位权限
    if (Platform.isAndroid) {
      final statuses = await <Permission>[
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();

      final scanStatus = statuses[Permission.bluetoothScan];
      final connectStatus = statuses[Permission.bluetoothConnect];
      final locationStatus = statuses[Permission.locationWhenInUse];

      final permanentlyDenied =
          (scanStatus?.isPermanentlyDenied ?? false) ||
              (connectStatus?.isPermanentlyDenied ?? false) ||
              (locationStatus?.isPermanentlyDenied ?? false);

      final scanGranted = scanStatus?.isGranted ?? false;
      final connectGranted = connectStatus?.isGranted ?? false;
      final locationGranted = locationStatus?.isGranted ?? false;

      // 在 Android 12+ 上，BLUETOOTH_SCAN 与 BLUETOOTH_CONNECT 必须授予；
      // 在 Android 11 及以下，permission_handler 会直接返回蓝牙权限 granted，关键校验定位权限。
      if (!scanGranted || !connectGranted || !locationGranted) {
        return BlePrerequisiteResult(
          ready: false,
          title: '缺少蓝牙或定位权限',
          message: permanentlyDenied
              ? '您已永久拒绝蓝牙或位置权限，请在系统应用权限设置中开启“附近设备（蓝牙）”与“位置信息”权限。'
              : '扫描与连接 BLE 物联网节点需要授予“附近设备（蓝牙扫描/连接）”及“定位”权限，请允许后重试。',
          needsAppSettings: permanentlyDenied,
        );
      }

      // 3. 检查定位服务（GPS）总开关（Android BLE 扫描常用必需项）
      final locationService = await Permission.locationWhenInUse.serviceStatus;
      if (locationService == ServiceStatus.disabled) {
        return const BlePrerequisiteResult(
          ready: false,
          title: '请开启系统定位开关',
          message: 'Android 扫描周边 BLE 低功耗蓝牙设备需要开启系统“位置信息（定位）”开关，请在下拉控制中心开启后重试。',
          needsLocationOn: true,
        );
      }
    }

    // 4. 检查蓝牙适配器总开关状态
    BluetoothAdapterState adapterState = FlutterBluePlus.adapterStateNow;
    if (adapterState == BluetoothAdapterState.unknown) {
      try {
        adapterState = await FlutterBluePlus.adapterState
            .where((s) => s != BluetoothAdapterState.unknown)
            .first
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        adapterState = FlutterBluePlus.adapterStateNow;
      }
    }

    if (adapterState != BluetoothAdapterState.on) {
      return const BlePrerequisiteResult(
        ready: false,
        title: '蓝牙未开启',
        message: '请先开启手机蓝牙开关，以便搜索并自动识别周围的物联网硬件节点。',
        needsBluetoothOn: true,
      );
    }

    return BlePrerequisiteResult.ok;
  }

  /// 仅校验连接权限与蓝牙开关（用于首页直连已保存节点）
  Future<BlePrerequisiteResult> ensureConnectPrerequisites() async {
    final supported = await FlutterBluePlus.isSupported;
    if (!supported) {
      return const BlePrerequisiteResult(
        ready: false,
        title: '设备不支持低功耗蓝牙',
        message: '当前设备不支持 BLE 蓝牙通信。',
      );
    }

    if (Platform.isAndroid) {
      final statuses = await <Permission>[
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
      ].request();

      final connectStatus = statuses[Permission.bluetoothConnect];
      if (!(connectStatus?.isGranted ?? false)) {
        return BlePrerequisiteResult(
          ready: false,
          title: '缺少蓝牙连接权限',
          message: '连接硬件节点需要开启“附近设备 / 蓝牙连接”权限。',
          needsAppSettings: connectStatus?.isPermanentlyDenied ?? false,
        );
      }
    }

    final adapterState = FlutterBluePlus.adapterStateNow;
    if (adapterState != BluetoothAdapterState.on) {
      return const BlePrerequisiteResult(
        ready: false,
        title: '蓝牙未开启',
        message: '请先开启手机蓝牙开关后再连接硬件节点。',
        needsBluetoothOn: true,
      );
    }

    return BlePrerequisiteResult.ok;
  }

  /// 尝试在 Android 上一键拉起开启蓝牙弹窗
  Future<bool> requestEnableBluetooth() async {
    if (!Platform.isAndroid) return false;
    try {
      await FlutterBluePlus.turnOn();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 打开系统应用权限设置页
  Future<void> openSystemSettings() async {
    await openAppSettings();
  }
}
