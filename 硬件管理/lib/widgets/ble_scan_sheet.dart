import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../services/ble_permission_service.dart';
import '../services/hardware_hub_controller.dart';
import '../theme/industrial_theme.dart';
import 'industrial_widgets.dart';

/// 扫描结果回调模型
class SelectedBleDevice {
  final String id;
  final String name;
  final int rssi;

  const SelectedBleDevice({
    required this.id,
    required this.name,
    required this.rssi,
  });
}

/// 首页底部 BLE 蓝牙扫描抽屉（自动申请 Android 12+ 权限、检查开关、实时列举周边 BLE 节点）
class BleScanSheet extends StatefulWidget {
  final HardwareHubController controller;

  const BleScanSheet({super.key, required this.controller});

  @override
  State<BleScanSheet> createState() => _BleScanSheetState();
}

class _BleScanSheetState extends State<BleScanSheet> {
  StreamSubscription<List<ScanResult>>? _resultsSub;
  StreamSubscription<bool>? _scanningSub;

  List<ScanResult> _results = [];
  bool _isScanning = false;
  bool _checkingPrereq = true;
  bool _hideUnnamed = false;
  BlePrerequisiteResult? _prereqError;

  @override
  void initState() {
    super.initState();
    _resultsSub = FlutterBluePlus.scanResults.listen((list) {
      if (!mounted) return;
      final sorted = List<ScanResult>.from(list)
        ..sort((a, b) => b.rssi.compareTo(a.rssi));
      setState(() {
        _results = sorted;
      });
    });

    _scanningSub = FlutterBluePlus.isScanning.listen((scanning) {
      if (!mounted) return;
      setState(() {
        _isScanning = scanning;
      });
    });

    _prepareAndStartScan();
  }

  Future<void> _prepareAndStartScan() async {
    setState(() {
      _checkingPrereq = true;
      _prereqError = null;
    });

    final check = await widget.controller.permissionService
        .ensureScanPrerequisites();

    if (!mounted) return;
    if (!check.ready) {
      setState(() {
        _checkingPrereq = false;
        _prereqError = check;
      });
      return;
    }

    setState(() {
      _checkingPrereq = false;
      _prereqError = null;
    });
    await _startScan();
  }

  Future<void> _startScan() async {
    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
      await FlutterBluePlus.startScan(
        timeout: const Duration(seconds: 12),
        androidUsesFineLocation: true,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _prereqError = BlePrerequisiteResult(
          ready: false,
          title: '启动蓝牙扫描失败',
          message: '请确认手机蓝牙与定位开关均已打开。\n详情：$e',
        );
      });
    }
  }

  Future<void> _stopScan() async {
    try {
      if (FlutterBluePlus.isScanningNow) {
        await FlutterBluePlus.stopScan();
      }
    } catch (_) {}
  }

  String _resolveDeviceName(ScanResult r) {
    if (r.advertisementData.advName.trim().isNotEmpty) {
      return r.advertisementData.advName.trim();
    }
    if (r.device.platformName.trim().isNotEmpty) {
      return r.device.platformName.trim();
    }
    return '未命名 BLE 设备';
  }

  bool _hasDeviceName(ScanResult r) {
    return r.advertisementData.advName.trim().isNotEmpty ||
        r.device.platformName.trim().isNotEmpty;
  }

  @override
  void dispose() {
    _stopScan();
    _resultsSub?.cancel();
    _scanningSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visibleResults = _hideUnnamed
        ? _results.where(_hasDeviceName).toList()
        : _results;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: Column(
          children: [
            // 抽屉顶部拉手
            Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 12),
              decoration: BoxDecoration(
                color: IndustrialColors.borderHighlight,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // 标题栏
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  const Icon(
                    Icons.bluetooth_searching_rounded,
                    color: IndustrialColors.cyan,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '扫描周边 BLE 硬件节点',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: IndustrialColors.textPrimary,
                          ),
                        ),
                        Text(
                          '适配 RTL8762 / JDY / HC-08 / HM-10 等低功耗串口透传模块',
                          style: TextStyle(
                            fontSize: 11,
                            color: IndustrialColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_checkingPrereq && _prereqError == null)
                    TextButton.icon(
                      onPressed: _isScanning ? _stopScan : _startScan,
                      icon: Icon(
                        _isScanning ? Icons.stop_rounded : Icons.refresh_rounded,
                        size: 16,
                        color: _isScanning
                            ? IndustrialColors.amber
                            : IndustrialColors.cyan,
                      ),
                      label: Text(
                        _isScanning ? '停止' : '重扫',
                        style: TextStyle(
                          color: _isScanning
                              ? IndustrialColors.amber
                              : IndustrialColors.cyan,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            if (_isScanning)
              const LinearProgressIndicator(
                minHeight: 2,
                color: IndustrialColors.cyan,
                backgroundColor: IndustrialColors.borderSubtle,
              )
            else
              const Divider(height: 1, color: IndustrialColors.borderSubtle),

            // 筛选工具条
            if (!_checkingPrereq && _prereqError == null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      '发现 ${visibleResults.length} 台设备',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    FilterChip(
                      label: const Text(
                        '隐藏无名设备',
                        style: TextStyle(fontSize: 11),
                      ),
                      selected: _hideUnnamed,
                      onSelected: (v) => setState(() => _hideUnnamed = v),
                      selectedColor: withOpacityCompat(
                        IndustrialColors.cyan,
                        0.18,
                      ),
                      checkmarkColor: IndustrialColors.cyan,
                      backgroundColor: IndustrialColors.bgCanvas,
                      side: BorderSide(
                        color: _hideUnnamed
                            ? IndustrialColors.cyan
                            : IndustrialColors.borderSubtle,
                      ),
                    ),
                  ],
                ),
              ),

            // 主内容区
            Expanded(
              child: _buildBody(visibleResults),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<ScanResult> visibleResults) {
    if (_checkingPrereq) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: IndustrialColors.cyan),
            SizedBox(height: 14),
            Text(
              '正在检查蓝牙与定位权限及开关状态...',
              style: TextStyle(color: IndustrialColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (_prereqError != null) {
      final err = _prereqError!;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: IndustrialColors.bgCanvas,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: withOpacityCompat(IndustrialColors.amber, 0.5),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  err.needsBluetoothOn
                      ? Icons.bluetooth_disabled_rounded
                      : err.needsLocationOn
                          ? Icons.location_off_rounded
                          : Icons.security_rounded,
                  size: 40,
                  color: IndustrialColors.amber,
                ),
                const SizedBox(height: 12),
                Text(
                  err.title ?? '蓝牙扫描条件未满足',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: IndustrialColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  err.message ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: IndustrialColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    if (err.needsBluetoothOn)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: IndustrialColors.cyan,
                          foregroundColor: IndustrialColors.bgCanvas,
                        ),
                        onPressed: () async {
                          await widget.controller.permissionService
                              .requestEnableBluetooth();
                          await Future<void>.delayed(
                            const Duration(milliseconds: 700),
                          );
                          await _prepareAndStartScan();
                        },
                        icon: const Icon(Icons.bluetooth_rounded, size: 18),
                        label: const Text('一键开启蓝牙'),
                      ),
                    if (err.needsAppSettings)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: IndustrialColors.amber,
                          foregroundColor: IndustrialColors.bgCanvas,
                        ),
                        onPressed: () async {
                          await widget.controller.permissionService
                              .openSystemSettings();
                        },
                        icon: const Icon(Icons.settings_rounded, size: 18),
                        label: const Text('前往权限设置'),
                      ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: IndustrialColors.textPrimary,
                        side: const BorderSide(
                          color: IndustrialColors.borderHighlight,
                        ),
                      ),
                      onPressed: _prepareAndStartScan,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('重新检测并扫描'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (visibleResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.radar_rounded,
              size: 46,
              color: withOpacityCompat(IndustrialColors.cyan, 0.55),
            ),
            const SizedBox(height: 12),
            Text(
              _isScanning ? '正在搜索周围 BLE 硬件节点...' : '暂未发现蓝牙设备',
              style: const TextStyle(
                color: IndustrialColors.textSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              '请确保硬件节点已上电且蓝牙透传模块处于广播状态',
              style: TextStyle(
                color: IndustrialColors.textMuted,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: visibleResults.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final r = visibleResults[index];
        final name = _resolveDeviceName(r);
        final mac = r.device.remoteId.str;
        final alreadySaved = widget.controller.getNode(mac) != null;

        return Material(
          color: IndustrialColors.bgCanvas,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await _stopScan();
              if (!context.mounted) return;
              Navigator.of(context).pop(
                SelectedBleDevice(
                  id: mac,
                  name: name,
                  rssi: r.rssi,
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: IndustrialColors.borderSubtle),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: withOpacityCompat(IndustrialColors.cyan, 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: withOpacityCompat(IndustrialColors.cyan, 0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.developer_board_rounded,
                      color: IndustrialColors.cyan,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: IndustrialColors.textPrimary,
                                ),
                              ),
                            ),
                            if (alreadySaved) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: withOpacityCompat(
                                    IndustrialColors.emerald,
                                    0.15,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  '已管理',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: IndustrialColors.emerald,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          mac,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: IndustrialColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      RssiSignalBars(rssi: r.rssi),
                      const SizedBox(height: 4),
                      const Text(
                        '点击接入 →',
                        style: TextStyle(
                          fontSize: 11,
                          color: IndustrialColors.cyan,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
