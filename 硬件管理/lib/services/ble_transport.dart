import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../protocol/hardware_protocol.dart';
import 'hardware_transport.dart';

/// 真实 BLE 低功耗蓝牙串口透传实现
/// 自动适配 RTL8762、JDY-08/16/18/23/31、HC-08、HM-10、Nordic NUS 等常见 BLE 透传模块
class BleHardwareTransport implements HardwareTransport {
  @override
  final String deviceId;

  final BluetoothDevice _device;
  final BleLineAssembler _assembler = BleLineAssembler();

  final StreamController<String> _lineController =
      StreamController<String>.broadcast();
  final StreamController<bool> _connectedController =
      StreamController<bool>.broadcast();
  final StreamController<int> _rssiController =
      StreamController<int>.broadcast();

  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;

  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _notifySub;
  Timer? _rssiTimer;
  Timer? _nonJsonFlushTimer;

  bool _isConnected = false;
  int _negotiatedMtu = 23;
  String? _channelSummary;

  /// 常见 BLE 串口透传服务 UUID 优先匹配表
  static const List<String> _preferredUartServiceHints = [
    'ffe0', // HC-08 / HM-10 / JDY 系列 / CC2541
    '6e400001', // Nordic UART Service (NUS) / RTL8762 常用
    'fff0', // RTL8762 / 通用国产 BLE 透传
    '49535343', // ISSC / Microchip 透传服务
    'ae00', // 部分国产透明传输模块
    'ff00', // 通用透传
    'ffe5', // 双服务透传模块
  ];

  /// 标准系统 GATT 服务（发现透传通道时跳过）
  static const Set<String> _ignoredSystemServices = {
    '1800', // Generic Access
    '1801', // Generic Attribute
    '180a', // Device Information
    '180f', // Battery Service
  };

  BleHardwareTransport({required this.deviceId})
      : _device = BluetoothDevice.fromId(deviceId);

  @override
  Stream<String> get lineStream => _lineController.stream;

  @override
  Stream<bool> get connectedStream => _connectedController.stream;

  @override
  Stream<int> get rssiStream => _rssiController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  String? get channelSummary => _channelSummary;

  @override
  Future<void> connect() async {
    await _cleanupSubscriptions();
    _assembler.clear();

    // 监听底层连接断开事件
    _connSub = _device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected && _isConnected) {
        _isConnected = false;
        _rssiTimer?.cancel();
        if (!_connectedController.isClosed) {
          _connectedController.add(false);
        }
      }
    });

    // 建立 BLE 连接
    await _device.connect(
      timeout: const Duration(seconds: 15),
      autoConnect: false,
    );

    // Android 主动协商更大 MTU，提升 JSON 自描述包与控制指令吞吐稳定性
    if (Platform.isAndroid) {
      try {
        _negotiatedMtu = await _device.requestMtu(247);
      } catch (_) {
        _negotiatedMtu = 23;
      }
    }

    // 自动发现服务与透传特征值（Write + Notify/Indicate）
    final services = await _device.discoverServices();
    final matched = _matchTransparentUartChannel(services);
    if (matched == null) {
      await _device.disconnect();
      throw StateError('未发现可用的 BLE 透明传输特征值（Notify/Write）');
    }

    _writeChar = matched.writeChar;
    _notifyChar = matched.notifyChar;
    _channelSummary =
        'SVC:${_shortUuid(matched.serviceUuid)} · WR:${_shortUuid(matched.writeChar.uuid.str)} · NTF:${_shortUuid(matched.notifyChar.uuid.str)}';

    // 先监听通知数据流，再开启 Notify 订阅
    _notifySub = _notifyChar!.onValueReceived.listen(_handleIncomingBytes);
    await _notifyChar!.setNotifyValue(true);

    _isConnected = true;
    if (!_connectedController.isClosed) {
      _connectedController.add(true);
    }

    // 立即读取一次 RSSI 并启动定时轮询
    _pollRssiOnce();
    _rssiTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _pollRssiOnce(),
    );
  }

  void _handleIncomingBytes(List<int> bytes) {
    if (bytes.isEmpty || _lineController.isClosed) return;
    _nonJsonFlushTimer?.cancel();

    final lines = _assembler.addBytes(bytes);
    for (final line in lines) {
      if (!_lineController.isClosed) {
        _lineController.add(line);
      }
    }

    // 兼容部分普通串口模块发送非 JSON 纯文本且未带 \n 的情况：
    // 若残留文本不以 '{' 开头，350ms 后自动冲刷输出到通用串口日志；
    // 若以 '{' 开头，则持续等待完整 JSON 和换行符，防止分包截断。
    _nonJsonFlushTimer = Timer(const Duration(milliseconds: 350), () {
      if (_lineController.isClosed) return;
      final preview = _assembler.flush();
      if (preview.isEmpty) return;
      if (preview.startsWith('{') && !preview.endsWith('}')) {
        // 尚未收齐 JSON，放回缓冲区等待后续分包
        _assembler.addText(preview);
        return;
      }
      _lineController.add(preview);
    });
  }

  Future<void> _pollRssiOnce() async {
    if (!_isConnected) return;
    try {
      final rssi = await _device.readRssi();
      if (!_rssiController.isClosed) {
        _rssiController.add(rssi);
      }
    } catch (_) {
      // 忽略单次 RSSI 读取失败
    }
  }

  /// 智能匹配 BLE 透明传输服务的读写与通知特征值
  _UartChannelMatch? _matchTransparentUartChannel(
    List<BluetoothService> services,
  ) {
    final customServices = services.where((s) {
      final short = _shortUuid(s.uuid.str).toLowerCase();
      return !_ignoredSystemServices.contains(short);
    }).toList();

    // 阶段 1：优先从知名串口透传服务 UUID 中同时找到 Write 和 Notify 特征值
    for (final hint in _preferredUartServiceHints) {
      for (final service in customServices) {
        final uuidLower = service.uuid.str.toLowerCase();
        if (!uuidLower.contains(hint)) continue;
        final pair = _findPairInService(service);
        if (pair != null) return pair;
      }
    }

    // 阶段 2：任意非系统服务内部同时具备 Write 与 Notify/Indicate
    for (final service in customServices) {
      final pair = _findPairInService(service);
      if (pair != null) return pair;
    }

    // 阶段 3：跨服务兜底（某些双服务透传模块如 FFE0 Notify + FFE5 Write）
    BluetoothCharacteristic? fallbackWrite;
    BluetoothCharacteristic? fallbackNotify;
    String fallbackServiceUuid = '';

    for (final service in customServices) {
      for (final c in service.characteristics) {
        if (fallbackNotify == null &&
            (c.properties.notify || c.properties.indicate)) {
          fallbackNotify = c;
          fallbackServiceUuid = service.uuid.str;
        }
        if (fallbackWrite == null &&
            (c.properties.write || c.properties.writeWithoutResponse)) {
          fallbackWrite = c;
        }
      }
    }

    if (fallbackWrite != null && fallbackNotify != null) {
      return _UartChannelMatch(
        serviceUuid: fallbackServiceUuid,
        writeChar: fallbackWrite,
        notifyChar: fallbackNotify,
      );
    }

    return null;
  }

  _UartChannelMatch? _findPairInService(BluetoothService service) {
    BluetoothCharacteristic? writeChar;
    BluetoothCharacteristic? notifyChar;

    for (final c in service.characteristics) {
      final canNotify = c.properties.notify || c.properties.indicate;
      final canWrite = c.properties.write || c.properties.writeWithoutResponse;

      if (canNotify && notifyChar == null) {
        notifyChar = c;
      }
      if (canWrite && writeChar == null) {
        writeChar = c;
      }
    }

    if (writeChar != null && notifyChar != null) {
      return _UartChannelMatch(
        serviceUuid: service.uuid.str,
        writeChar: writeChar,
        notifyChar: notifyChar,
      );
    }
    return null;
  }

  String _shortUuid(String uuid) {
    final cleaned = uuid.toUpperCase();
    if (cleaned.length >= 8 && cleaned.startsWith('0000')) {
      return cleaned.substring(4, 8);
    }
    return cleaned.length > 8 ? cleaned.substring(0, 8) : cleaned;
  }

  @override
  Future<void> sendString(String data) async {
    final writeChar = _writeChar;
    if (!_isConnected || writeChar == null) {
      throw StateError('蓝牙未连接，无法发送指令');
    }

    final bytes = utf8.encode(data);
    // 严格按协商 MTU 分包发送，避免 BLE 4.0 20 字节上限截断 JSON 指令
    final chunkSize = (_negotiatedMtu - 3).clamp(20, 180);
    final preferWithoutResponse =
        !writeChar.properties.write && writeChar.properties.writeWithoutResponse;

    for (var offset = 0; offset < bytes.length; offset += chunkSize) {
      final end = (offset + chunkSize < bytes.length)
          ? offset + chunkSize
          : bytes.length;
      final chunk = bytes.sublist(offset, end);

      try {
        await writeChar.write(
          chunk,
          withoutResponse: preferWithoutResponse,
        );
      } catch (_) {
        // 部分透传芯片声明属性与实际写入方式不一致，自动切换写入模式兜底
        await writeChar.write(
          chunk,
          withoutResponse: !preferWithoutResponse,
        );
      }

      if (end < bytes.length) {
        await Future<void>.delayed(const Duration(milliseconds: 18));
      }
    }
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    await _cleanupSubscriptions();
    try {
      await _device.disconnect();
    } catch (_) {
      // 忽略已断开状态
    }
    if (!_connectedController.isClosed) {
      _connectedController.add(false);
    }
  }

  Future<void> _cleanupSubscriptions() async {
    _rssiTimer?.cancel();
    _rssiTimer = null;
    _nonJsonFlushTimer?.cancel();
    _nonJsonFlushTimer = null;
    await _notifySub?.cancel();
    _notifySub = null;
    await _connSub?.cancel();
    _connSub = null;
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _lineController.close();
    await _connectedController.close();
    await _rssiController.close();
  }
}

class _UartChannelMatch {
  final String serviceUuid;
  final BluetoothCharacteristic writeChar;
  final BluetoothCharacteristic notifyChar;

  const _UartChannelMatch({
    required this.serviceUuid,
    required this.writeChar,
    required this.notifyChar,
  });
}
