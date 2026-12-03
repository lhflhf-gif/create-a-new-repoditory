import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/hardware_models.dart';
import '../protocol/hardware_protocol.dart';
import 'ble_permission_service.dart';
import 'ble_transport.dart';
import 'hardware_transport.dart';
import 'storage_service.dart';
import 'virtual_hardware_simulator.dart';

/// 单个硬件节点的实时会话状态（不落盘，仅运行态维护）
class DeviceSessionState {
  final String nodeId;
  HardwareConnectionState connectionState;
  ProtocolMode protocolMode;
  int? liveRssi;
  String? channelSummary;
  String? statusMessage;
  String? fallbackNotice;
  final Map<String, dynamic> sensorValues;
  final Map<String, DateTime> sensorUpdatedAt;
  final Map<String, dynamic> actuatorValues;
  final Map<String, String> displayTexts;
  final List<SerialLogEntry> logs;

  DeviceSessionState({
    required this.nodeId,
    this.connectionState = HardwareConnectionState.disconnected,
    this.protocolMode = ProtocolMode.unknown,
    this.liveRssi,
    this.channelSummary,
    this.statusMessage,
    this.fallbackNotice,
    Map<String, dynamic>? sensorValues,
    Map<String, DateTime>? sensorUpdatedAt,
    Map<String, dynamic>? actuatorValues,
    Map<String, String>? displayTexts,
    List<SerialLogEntry>? logs,
  })  : sensorValues = sensorValues ?? <String, dynamic>{},
        sensorUpdatedAt = sensorUpdatedAt ?? <String, DateTime>{},
        actuatorValues = actuatorValues ?? <String, dynamic>{},
        displayTexts = displayTexts ?? <String, String>{},
        logs = logs ?? <SerialLogEntry>[];

  bool get isOnline =>
      connectionState == HardwareConnectionState.connected ||
      connectionState == HardwareConnectionState.handshaking;

  bool get isBusy =>
      connectionState == HardwareConnectionState.connecting ||
      connectionState == HardwareConnectionState.handshaking;
}

/// 物联网硬件管理系统核心状态控制器
class HardwareHubController extends ChangeNotifier {
  final HardwareStorageService _storage = HardwareStorageService();
  final BlePermissionService permissionService = BlePermissionService();

  final List<HardwareNode> _nodes = [];
  final Map<String, DeviceSessionState> _sessions = {};
  final Map<String, _ActiveConnection> _connections = {};

  bool _initialized = false;

  static const int _maxLogEntries = 260;

  bool get initialized => _initialized;
  List<HardwareNode> get nodes => List.unmodifiable(_nodes);

  int get totalNodeCount => _nodes.length;
  int get onlineNodeCount =>
      _sessions.values.where((session) => session.isOnline).length;

  /// 初始化：读取本地持久化缓存的硬件节点及其上次自动识别的硬件标签
  Future<void> init() async {
    if (_initialized) return;
    final loaded = await _storage.loadNodes();
    _nodes
      ..clear()
      ..addAll(loaded);
    for (final node in _nodes) {
      _sessions[node.id] = DeviceSessionState(
        nodeId: node.id,
        protocolMode: node.lastProtocolMode,
        liveRssi: node.lastRssi,
      );
    }
    _initialized = true;
    notifyListeners();
  }

  HardwareNode? getNode(String nodeId) {
    for (final n in _nodes) {
      if (n.id == nodeId) return n;
    }
    return null;
  }

  DeviceSessionState getSession(String nodeId) {
    return _sessions.putIfAbsent(
      nodeId,
      () {
        final node = getNode(nodeId);
        return DeviceSessionState(
          nodeId: nodeId,
          protocolMode: node?.lastProtocolMode ?? ProtocolMode.unknown,
          liveRssi: node?.lastRssi,
        );
      },
    );
  }

  /// 保存或更新从 BLE 扫描列表选中的真实硬件节点
  Future<HardwareNode> addOrUpdateBleNode({
    required String id,
    required String name,
    int? rssi,
  }) async {
    final normalizedName = name.trim().isEmpty ? 'BLE-${id.substring(id.length > 5 ? id.length - 5 : 0)}' : name.trim();
    final idx = _nodes.indexWhere((n) => n.id == id);
    late HardwareNode result;

    if (idx >= 0) {
      result = _nodes[idx].copyWith(
        name: normalizedName,
        lastRssi: rssi ?? _nodes[idx].lastRssi,
      );
      _nodes[idx] = result;
    } else {
      result = HardwareNode(
        id: id,
        name: normalizedName,
        isVirtual: false,
        lastRssi: rssi,
      );
      _nodes.insert(0, result);
    }

    final session = getSession(id);
    if (rssi != null) session.liveRssi = rssi;

    await _storage.saveNodes(_nodes);
    notifyListeners();
    return result;
  }

  /// 添加或激活内置虚拟硬件演示节点
  Future<HardwareNode> addOrUpdateVirtualNode(
    VirtualHardwarePreset preset,
  ) async {
    final idx = _nodes.indexWhere((n) => n.id == preset.deviceId);
    late HardwareNode result;

    if (idx >= 0) {
      result = _nodes[idx].copyWith(
        name: preset.bleName,
        isVirtual: true,
        virtualPresetId: preset.presetId,
        lastRssi: preset.initialRssi,
      );
      _nodes[idx] = result;
    } else {
      result = HardwareNode(
        id: preset.deviceId,
        name: preset.bleName,
        isVirtual: true,
        virtualPresetId: preset.presetId,
        lastRssi: preset.initialRssi,
      );
      _nodes.insert(0, result);
    }

    final session = getSession(preset.deviceId);
    session.liveRssi = preset.initialRssi;

    await _storage.saveNodes(_nodes);
    notifyListeners();
    return result;
  }

  /// 删除已管理的硬件节点
  Future<void> removeNode(String nodeId) async {
    await disconnectNode(nodeId);
    _nodes.removeWhere((n) => n.id == nodeId);
    _sessions.remove(nodeId);
    await _storage.saveNodes(_nodes);
    notifyListeners();
  }

  /// 连接硬件节点，自动订阅 Notify 并立即触发 {"cmd":"INFO"}\n 握手识别
  Future<String?> connectNode(String nodeId) async {
    final node = getNode(nodeId);
    if (node == null) return '未找到目标硬件节点';

    // 若不是虚拟节点，先校验蓝牙连接权限与适配器开关
    if (!node.isVirtual) {
      final check = await permissionService.ensureConnectPrerequisites();
      if (!check.ready) {
        return check.message ?? '蓝牙连接条件未就绪';
      }
    }

    await disconnectNode(nodeId);

    final session = getSession(nodeId);
    session.connectionState = HardwareConnectionState.connecting;
    session.fallbackNotice = null;
    session.statusMessage = node.isVirtual ? '正在接入虚拟蓝牙总线...' : '正在连接 BLE 并发现透传服务...';
    _appendLog(
      session,
      SerialLogDirection.system,
      '发起连接: ${node.name} (${node.id})',
    );
    notifyListeners();

    final HardwareTransport transport = node.isVirtual
        ? VirtualHardwareTransport(
            preset: VirtualHardwareCatalog.findById(node.virtualPresetId),
          )
        : BleHardwareTransport(deviceId: node.id);

    final active = _ActiveConnection(transport: transport);
    _connections[nodeId] = active;

    active.lineSub = transport.lineStream.listen(
      (line) => _handleIncomingLine(nodeId, line),
    );
    active.connSub = transport.connectedStream.listen((connected) {
      if (!connected) {
        _handleUnexpectedDisconnect(nodeId);
      }
    });
    active.rssiSub = transport.rssiStream.listen((rssi) {
      session.liveRssi = rssi;
      _updateNodeMetadata(nodeId, lastRssi: rssi);
      notifyListeners();
    });

    try {
      await transport.connect();
      session.channelSummary = transport.channelSummary;
      _appendLog(
        session,
        SerialLogDirection.system,
        'BLE 连接成功并已订阅 Notify (${transport.channelSummary ?? "UART"})',
      );

      _updateNodeMetadata(nodeId, lastConnectedAt: DateTime.now());
      await _storage.saveNodes(_nodes);

      // 核心协议：连接并订阅 Notify 成功后立即自动发送 {"cmd":"INFO"}\n 握手
      await _triggerInfoHandshake(nodeId);
      return null;
    } catch (e) {
      await _disposeActiveConnection(nodeId);
      session.connectionState = HardwareConnectionState.disconnected;
      session.statusMessage = '连接失败：$e';
      _appendLog(session, SerialLogDirection.system, '连接失败: $e');
      notifyListeners();
      return '连接失败：$e';
    }
  }

  /// 点击【重新识别】按钮重新发送 {"cmd":"INFO"}\n
  Future<void> resendInfoHandshake(String nodeId) async {
    final active = _connections[nodeId];
    if (active == null || !active.transport.isConnected) {
      await connectNode(nodeId);
      return;
    }
    await _triggerInfoHandshake(nodeId);
  }

  Future<void> _triggerInfoHandshake(String nodeId) async {
    final active = _connections[nodeId];
    final session = getSession(nodeId);
    if (active == null || !active.transport.isConnected) return;

    active.handshakeTimer?.cancel();
    session.connectionState = HardwareConnectionState.handshaking;
    session.fallbackNotice = null;
    session.statusMessage = '正在发送自描述握手指令...';
    notifyListeners();

    try {
      await active.transport.sendString(HardwareProtocol.infoCommand);
      _appendLog(
        session,
        SerialLogDirection.tx,
        HardwareProtocol.infoCommand.trim(),
      );
    } catch (e) {
      session.connectionState = HardwareConnectionState.connected;
      session.statusMessage = '发送握手指令失败：$e';
      _appendLog(session, SerialLogDirection.system, '发送 INFO 失败: $e');
      notifyListeners();
      return;
    }

    // 3 秒兼容兜底计时器：超时未收到标准自描述 JSON 自动切换为通用串口调试模式
    active.handshakeTimer = Timer(HardwareProtocol.handshakeTimeout, () async {
      final current = _connections[nodeId];
      if (current == null || !current.transport.isConnected) return;
      if (session.connectionState != HardwareConnectionState.handshaking) return;

      session.connectionState = HardwareConnectionState.connected;
      session.protocolMode = ProtocolMode.genericSerial;
      session.fallbackNotice = '未检测到自描述协议，已切换为通用串口调试模式';
      session.statusMessage = '通用串口调试模式';
      _appendLog(
        session,
        SerialLogDirection.system,
        '3秒握手超时：未检测到自描述协议，已切换为通用串口调试模式',
      );

      _updateNodeMetadata(
        nodeId,
        lastProtocolMode: ProtocolMode.genericSerial,
      );
      await _storage.saveNodes(_nodes);
      notifyListeners();
    });
  }

  Future<void> _handleIncomingLine(String nodeId, String line) async {
    final session = getSession(nodeId);
    _appendLog(session, SerialLogDirection.rx, line);

    final parsed = HardwareProtocol.parseLine(line);

    switch (parsed.type) {
      case ProtocolPacketType.profile:
        final profile = parsed.profile!;
        _connections[nodeId]?.handshakeTimer?.cancel();

        session.connectionState = HardwareConnectionState.connected;
        session.protocolMode = ProtocolMode.selfDescribing;
        session.fallbackNotice = null;
        session.statusMessage =
            '已自动识别 ${profile.mcu}（${profile.totalPeripherals} 个外设）';

        // 初始化执行器默认显示状态
        for (final act in profile.actuators) {
          if (act.isSwitch) {
            session.actuatorValues.putIfAbsent(act.id, () => false);
          } else if (act.isSlider) {
            session.actuatorValues.putIfAbsent(
              act.id,
              () => ((act.min + act.max) / 2).roundToDouble(),
            );
          }
        }

        _appendLog(
          session,
          SerialLogDirection.system,
          '自描述握手成功 -> MCU: ${profile.mcu} | 传感器:${profile.sensors.length} | 执行器:${profile.actuators.length} | 显示器:${profile.displays.length}',
        );

        _updateNodeMetadata(
          nodeId,
          profile: profile,
          lastProtocolMode: ProtocolMode.selfDescribing,
        );
        await _storage.saveNodes(_nodes);
        notifyListeners();
        break;

      case ProtocolPacketType.telemetry:
        final data = parsed.telemetry!;
        final now = DateTime.now();
        data.forEach((key, value) {
          session.sensorValues[key] = value;
          session.sensorUpdatedAt[key] = now;
        });
        notifyListeners();
        break;

      case ProtocolPacketType.ack:
        notifyListeners();
        break;

      case ProtocolPacketType.raw:
        notifyListeners();
        break;
    }
  }

  /// 发送执行器控制指令（SWITCH / SLIDER / TRIGGER）
  Future<String?> sendActuatorCommand(
    String nodeId,
    ActuatorDescriptor actuator,
    dynamic value,
  ) async {
    final active = _connections[nodeId];
    final session = getSession(nodeId);
    if (active == null || !active.transport.isConnected) {
      return '设备未连接，请先开启蓝牙连接';
    }

    dynamic wireVal = value;
    if (actuator.isSwitch) {
      final boolVal = value == true || value == 1;
      wireVal = boolVal ? 1 : 0;
      session.actuatorValues[actuator.id] = boolVal;
    } else if (actuator.isSlider) {
      final numVal = value is num ? value.toDouble() : double.tryParse('$value') ?? actuator.min;
      final isIntegerRange =
          actuator.min == actuator.min.roundToDouble() &&
          actuator.max == actuator.max.roundToDouble();
      wireVal = isIntegerRange ? numVal.round() : double.parse(numVal.toStringAsFixed(1));
      session.actuatorValues[actuator.id] = numVal;
    } else if (actuator.isTrigger) {
      wireVal = 1;
      session.actuatorValues[actuator.id] = DateTime.now().millisecondsSinceEpoch;
    }

    final cmd = HardwareProtocol.buildSetCommand(actuator.id, wireVal);
    notifyListeners();

    try {
      await active.transport.sendString(cmd);
      _appendLog(session, SerialLogDirection.tx, cmd.trim());
      notifyListeners();
      return null;
    } catch (e) {
      _appendLog(session, SerialLogDirection.system, '发送控制指令失败: $e');
      notifyListeners();
      return '指令发送失败：$e';
    }
  }

  /// 发送显示器内容控制指令：{"cmd":"DISP","id":"d1","text":"HELLO"}\n
  Future<String?> sendDisplayCommand(
    String nodeId,
    DisplayDescriptor display,
    String text,
  ) async {
    final active = _connections[nodeId];
    final session = getSession(nodeId);
    if (active == null || !active.transport.isConnected) {
      return '设备未连接，请先开启蓝牙连接';
    }

    final cmd = HardwareProtocol.buildDisplayCommand(display.id, text);
    session.displayTexts[display.id] = text;
    notifyListeners();

    try {
      await active.transport.sendString(cmd);
      _appendLog(session, SerialLogDirection.tx, cmd.trim());
      notifyListeners();
      return null;
    } catch (e) {
      _appendLog(session, SerialLogDirection.system, '发送显示指令失败: $e');
      notifyListeners();
      return '显示指令发送失败：$e';
    }
  }

  /// 原始串口调试发送任意测试文本
  Future<String?> sendRawSerial(
    String nodeId,
    String text, {
    bool appendNewline = true,
  }) async {
    final active = _connections[nodeId];
    final session = getSession(nodeId);
    if (active == null || !active.transport.isConnected) {
      return '设备未连接，无法发送串口数据';
    }

    final payload = appendNewline && !text.endsWith('\n') ? '$text\n' : text;
    try {
      await active.transport.sendString(payload);
      _appendLog(session, SerialLogDirection.tx, text);
      notifyListeners();
      return null;
    } catch (e) {
      _appendLog(session, SerialLogDirection.system, '串口发送失败: $e');
      notifyListeners();
      return '串口发送失败：$e';
    }
  }

  /// 清空指定设备的原始串口日志
  void clearLogs(String nodeId) {
    final session = getSession(nodeId);
    session.logs.clear();
    notifyListeners();
  }

  /// 主动断开硬件连接
  Future<void> disconnectNode(String nodeId) async {
    final session = _sessions[nodeId];
    await _disposeActiveConnection(nodeId);
    if (session != null &&
        session.connectionState != HardwareConnectionState.disconnected) {
      session.connectionState = HardwareConnectionState.disconnected;
      session.statusMessage = '已断开蓝牙连接';
      _appendLog(session, SerialLogDirection.system, '已主动断开连接');
      notifyListeners();
    }
  }

  void _handleUnexpectedDisconnect(String nodeId) {
    final session = _sessions[nodeId];
    _connections[nodeId]?.handshakeTimer?.cancel();
    if (session != null &&
        session.connectionState != HardwareConnectionState.disconnected) {
      session.connectionState = HardwareConnectionState.disconnected;
      session.statusMessage = '蓝牙连接已断开';
      _appendLog(session, SerialLogDirection.system, '底层蓝牙链路已断开');
      notifyListeners();
    }
  }

  Future<void> _disposeActiveConnection(String nodeId) async {
    final active = _connections.remove(nodeId);
    if (active != null) {
      active.handshakeTimer?.cancel();
      await active.lineSub?.cancel();
      await active.connSub?.cancel();
      await active.rssiSub?.cancel();
      await active.transport.dispose();
    }
  }

  void _updateNodeMetadata(
    String nodeId, {
    int? lastRssi,
    HardwareProfile? profile,
    ProtocolMode? lastProtocolMode,
    DateTime? lastConnectedAt,
  }) {
    final idx = _nodes.indexWhere((n) => n.id == nodeId);
    if (idx < 0) return;
    _nodes[idx] = _nodes[idx].copyWith(
      lastRssi: lastRssi,
      profile: profile,
      lastProtocolMode: lastProtocolMode,
      lastConnectedAt: lastConnectedAt,
    );
  }

  void _appendLog(
    DeviceSessionState session,
    SerialLogDirection direction,
    String payload,
  ) {
    session.logs.add(
      SerialLogEntry(
        timestamp: DateTime.now(),
        direction: direction,
        payload: payload,
      ),
    );
    if (session.logs.length > _maxLogEntries) {
      session.logs.removeRange(0, session.logs.length - _maxLogEntries);
    }
  }

  @override
  void dispose() {
    for (final active in _connections.values) {
      active.handshakeTimer?.cancel();
      active.lineSub?.cancel();
      active.connSub?.cancel();
      active.rssiSub?.cancel();
      active.transport.dispose();
    }
    _connections.clear();
    super.dispose();
  }
}

class _ActiveConnection {
  final HardwareTransport transport;
  StreamSubscription<String>? lineSub;
  StreamSubscription<bool>? connSub;
  StreamSubscription<int>? rssiSub;
  Timer? handshakeTimer;

  _ActiveConnection({required this.transport});
}
