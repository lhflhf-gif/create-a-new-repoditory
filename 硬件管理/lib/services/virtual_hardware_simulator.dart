import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'hardware_transport.dart';

/// 内置虚拟硬件节点预设描述
class VirtualHardwarePreset {
  final String presetId;
  final String deviceId;
  final String bleName;
  final String title;
  final String mcuName;
  final String summary;
  final int initialRssi;
  final Map<String, dynamic> infoPayload;

  const VirtualHardwarePreset({
    required this.presetId,
    required this.deviceId,
    required this.bleName,
    required this.title,
    required this.mcuName,
    required this.summary,
    required this.initialRssi,
    required this.infoPayload,
  });
}

/// 内置虚拟硬件模拟器预设库（2 个完整模拟蓝牙节点，无真机硬件也能验证全链路闭环）
class VirtualHardwareCatalog {
  static const String stm32PresetId = 'virtual_stm32f103';
  static const String stc89PresetId = 'virtual_stc89c52';

  static const VirtualHardwarePreset stm32Node = VirtualHardwarePreset(
    presetId: stm32PresetId,
    deviceId: 'SIM:32:F1:03:C8:01',
    bleName: 'RTL8762-STM32-Node01',
    title: '虚拟节点 1 · STM32 环境与舵机控制箱',
    mcuName: 'STM32F103C8T6',
    summary: 'DS18B20温度 · 人体红外 · 板载LED · SG90舵机',
    initialRssi: -52,
    infoPayload: {
      'mcu': 'STM32F103C8T6',
      'sensors': [
        {'id': 's1', 'type': 'TEMP', 'name': 'DS18B20温度', 'unit': '°C'},
        {'id': 's2', 'type': 'PIR', 'name': '人体红外', 'unit': ''},
      ],
      'actuators': [
        {'id': 'a1', 'type': 'SWITCH', 'name': '板载LED'},
        {
          'id': 'a2',
          'type': 'SLIDER',
          'name': 'SG90舵机',
          'min': 0,
          'max': 180,
          'unit': '°',
        },
      ],
      'displays': [],
    },
  );

  static const VirtualHardwarePreset stc89Node = VirtualHardwarePreset(
    presetId: stc89PresetId,
    deviceId: 'SIM:89:C5:20:51:02',
    bleName: 'JDY23-STC89C52-Node02',
    title: '虚拟节点 2 · STC89 液位报警与液晶终端',
    mcuName: 'STC89C52',
    summary: '物理按钮计数 · 水位检测 · 蜂鸣器 · LCD1602显示屏',
    initialRssi: -61,
    infoPayload: {
      'mcu': 'STC89C52',
      'sensors': [
        {'id': 's1', 'type': 'BTN', 'name': '物理按钮', 'unit': '次'},
        {'id': 's2', 'type': 'WATER', 'name': '水位检测', 'unit': '%'},
      ],
      'actuators': [
        {'id': 'a1', 'type': 'TRIGGER', 'name': '蜂鸣器'},
      ],
      'displays': [
        {'id': 'd1', 'type': 'LCD1602', 'name': '1602液晶屏'},
      ],
    },
  );

  static const List<VirtualHardwarePreset> all = [
    stm32Node,
    stc89Node,
  ];

  static VirtualHardwarePreset findById(String? presetId) {
    return all.firstWhere(
      (p) => p.presetId == presetId,
      orElse: () => stm32Node,
    );
  }
}

/// 虚拟蓝牙硬件节点传输实现（与真实 BLE 走完全一致的握手、解析、遥测与控制闭环）
class VirtualHardwareTransport implements HardwareTransport {
  final VirtualHardwarePreset preset;

  final StreamController<String> _lineController =
      StreamController<String>.broadcast();
  final StreamController<bool> _connectedController =
      StreamController<bool>.broadcast();
  final StreamController<int> _rssiController =
      StreamController<int>.broadcast();

  final Random _random = Random();
  Timer? _telemetryTimer;
  Timer? _rssiTimer;

  bool _isConnected = false;

  // 虚拟节点 1（STM32）内部仿真状态
  double _simTemp = 25.8;
  int _simPir = 0;
  bool _simLedOn = false;
  num _simServoAngle = 90;

  // 虚拟节点 2（STC89）内部仿真状态
  int _simButtonCount = 3;
  double _simWaterLevel = 54.0;
  double _waterDelta = 3.2;
  String _simLcdText = 'READY';

  int _tickCount = 0;

  VirtualHardwareTransport({required this.preset});

  @override
  String get deviceId => preset.deviceId;

  @override
  Stream<String> get lineStream => _lineController.stream;

  @override
  Stream<bool> get connectedStream => _connectedController.stream;

  @override
  Stream<int> get rssiStream => _rssiController.stream;

  @override
  bool get isConnected => _isConnected;

  @override
  String get channelSummary => 'SIM-BLE · SVC:FFE0 · WR:FFE1 · NTF:FFE1';

  @override
  Future<void> connect() async {
    // 模拟真实 BLE 建连与服务发现耗时
    await Future<void>.delayed(const Duration(milliseconds: 450));
    _isConnected = true;
    _tickCount = 0;

    if (!_connectedController.isClosed) {
      _connectedController.add(true);
    }
    if (!_rssiController.isClosed) {
      _rssiController.add(preset.initialRssi);
    }

    _rssiTimer?.cancel();
    _rssiTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_isConnected || _rssiController.isClosed) return;
      final jitter = _random.nextInt(7) - 3;
      _rssiController.add(preset.initialRssi + jitter);
    });
  }

  @override
  Future<void> sendString(String data) async {
    if (!_isConnected) {
      throw StateError('虚拟硬件未连接');
    }

    final trimmed = data.trim();
    if (trimmed.isEmpty) return;

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        final cmd = decoded['cmd']?.toString().toUpperCase();
        if (cmd == 'INFO') {
          // 模拟单片机收到 {"cmd":"INFO"}\n 后组织并返回自描述 JSON
          Future<void>.delayed(const Duration(milliseconds: 320), () {
            if (!_isConnected || _lineController.isClosed) return;
            _lineController.add(jsonEncode(preset.infoPayload));
            _startTelemetryStream();
          });
          return;
        }

        if (cmd == 'SET') {
          final id = decoded['id']?.toString() ?? '';
          final val = decoded['val'];
          _applySimulatedActuator(id, val);
          Future<void>.delayed(const Duration(milliseconds: 120), () {
            if (!_isConnected || _lineController.isClosed) return;
            _lineController.add(
              jsonEncode({'ack': 'SET', 'id': id, 'val': val, 'ok': true}),
            );
            // 立即回传一帧实时状态，体现即时响应
            _emitTelemetryFrame();
          });
          return;
        }

        if (cmd == 'DISP') {
          final id = decoded['id']?.toString() ?? 'd1';
          final text = decoded['text']?.toString() ?? '';
          _simLcdText = text;
          Future<void>.delayed(const Duration(milliseconds: 140), () {
            if (!_isConnected || _lineController.isClosed) return;
            _lineController.add(
              jsonEncode({
                'ack': 'DISP',
                'id': id,
                'text': _simLcdText,
                'ok': true,
              }),
            );
          });
          return;
        }
      }
    } catch (_) {
      // 非 JSON 自由串口指令：模拟原样回显
      Future<void>.delayed(const Duration(milliseconds: 120), () {
        if (!_isConnected || _lineController.isClosed) return;
        _lineController.add('ECHO[${preset.mcuName}]: $trimmed');
      });
    }
  }

  void _applySimulatedActuator(String id, dynamic val) {
    if (preset.presetId == VirtualHardwareCatalog.stm32PresetId) {
      if (id == 'a1') {
        _simLedOn = val == 1 || val == true || val == '1';
      } else if (id == 'a2' && val is num) {
        _simServoAngle = val;
      }
    } else if (preset.presetId == VirtualHardwareCatalog.stc89PresetId) {
      // 蜂鸣器触发无需持久化状态，仅触发一次模拟发声确认
      if (id == 'a1' && _simServoAngle >= 0) {
        // no-op
      }
    }
  }

  void _startTelemetryStream() {
    _telemetryTimer?.cancel();
    // 握手后先迅速推第一帧初始传感器数值
    Future<void>.delayed(const Duration(milliseconds: 220), () {
      if (_isConnected) _emitTelemetryFrame();
    });

    _telemetryTimer = Timer.periodic(
      const Duration(milliseconds: 1400),
      (_) => _emitTelemetryFrame(),
    );
  }

  void _emitTelemetryFrame() {
    if (!_isConnected || _lineController.isClosed) return;
    _tickCount++;

    if (preset.presetId == VirtualHardwareCatalog.stm32PresetId) {
      // LED 开启时轻微升温，更贴近真实硬件工况
      final bias = _simLedOn ? 0.08 : -0.02;
      _simTemp = (_simTemp + ((_random.nextDouble() - 0.48) * 0.45) + bias)
          .clamp(22.5, 31.8);
      // 每隔数帧模拟一次人体红外感应触发
      if (_tickCount % 5 == 0) {
        _simPir = _simPir == 0 ? 1 : 0;
      } else if (_simPir == 1 && _tickCount % 5 == 2) {
        _simPir = 0;
      }

      final frame = {
        's1': double.parse(_simTemp.toStringAsFixed(1)),
        's2': _simPir,
      };
      _lineController.add(jsonEncode(frame));
    } else {
      // STC89C52：模拟物理按钮间歇按下计数 + 水位平缓起伏
      if (_tickCount % 4 == 0) {
        _simButtonCount += 1;
      }
      _simWaterLevel += _waterDelta + (_random.nextDouble() - 0.5) * 1.4;
      if (_simWaterLevel >= 86.0) {
        _simWaterLevel = 86.0;
        _waterDelta = -3.4;
      } else if (_simWaterLevel <= 24.0) {
        _simWaterLevel = 24.0;
        _waterDelta = 3.6;
      }

      final frame = {
        's1': _simButtonCount,
        's2': double.parse(_simWaterLevel.toStringAsFixed(1)),
      };
      _lineController.add(jsonEncode(frame));
    }
  }

  @override
  Future<void> disconnect() async {
    _isConnected = false;
    _telemetryTimer?.cancel();
    _telemetryTimer = null;
    _rssiTimer?.cancel();
    _rssiTimer = null;
    if (!_connectedController.isClosed) {
      _connectedController.add(false);
    }
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _lineController.close();
    await _connectedController.close();
    await _rssiController.close();
  }
}
