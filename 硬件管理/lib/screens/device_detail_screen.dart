import 'package:flutter/material.dart';
import '../models/hardware_models.dart';
import '../services/hardware_hub_controller.dart';
import '../theme/industrial_theme.dart';
import '../widgets/dynamic_hardware_widgets.dart';
import '../widgets/industrial_widgets.dart';

/// 硬件详情页：全自动动态 UI 渲染（顶部信息卡 + 传感器区 + 执行器区 + 显示器区 + 原始串口日志）
class DeviceDetailScreen extends StatefulWidget {
  final HardwareHubController controller;
  final String nodeId;
  final bool autoConnect;

  const DeviceDetailScreen({
    super.key,
    required this.controller,
    required this.nodeId,
    this.autoConnect = false,
  });

  @override
  State<DeviceDetailScreen> createState() => _DeviceDetailScreenState();
}

class _DeviceDetailScreenState extends State<DeviceDetailScreen> {
  String? _lastShownFallbackNotice;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerUpdated);
    if (widget.autoConnect) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _connectWithFeedback();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    super.dispose();
  }

  void _onControllerUpdated() {
    if (!mounted) return;
    final session = widget.controller.getSession(widget.nodeId);
    final notice = session.fallbackNotice;
    if (notice != null && notice != _lastShownFallbackNotice) {
      _lastShownFallbackNotice = notice;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: IndustrialColors.amber,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(notice)),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } else if (notice == null) {
      _lastShownFallbackNotice = null;
    }
  }

  Future<void> _connectWithFeedback() async {
    final err = await widget.controller.connectNode(widget.nodeId);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err)),
      );
    }
  }

  Future<void> _toggleConnection(bool targetConnect) async {
    if (targetConnect) {
      await _connectWithFeedback();
    } else {
      await widget.controller.disconnectNode(widget.nodeId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final node = widget.controller.getNode(widget.nodeId);
        if (node == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('硬件详情')),
            body: const Center(child: Text('该硬件节点已被移除')),
          );
        }

        final session = widget.controller.getSession(node.id);
        final profile = node.profile;
        final isOnline = session.isOnline;
        final isGenericFallback =
            session.protocolMode == ProtocolMode.genericSerial;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  node.id,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: IndustrialColors.textSecondary,
                  ),
                ),
              ],
            ),
            actions: [
              if (node.isVirtual)
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: withOpacityCompat(IndustrialColors.violet, 0.16),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: withOpacityCompat(IndustrialColors.violet, 0.5),
                    ),
                  ),
                  child: const Text(
                    '虚拟仿真',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: IndustrialColors.violet,
                    ),
                  ),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
            children: [
              // 1. 顶部设备信息卡（MCU 型号、蓝牙连接开关、RSSI、重新识别按钮）
              _TopDeviceInfoCard(
                node: node,
                session: session,
                onToggleConnection: _toggleConnection,
                onReidentify: () =>
                    widget.controller.resendInfoHandshake(node.id),
              ),

              // 3 秒握手超时兜底提示横幅
              if (session.fallbackNotice != null) ...[
                const SizedBox(height: 12),
                _FallbackProtocolBanner(message: session.fallbackNotice!),
              ],

              const SizedBox(height: 18),

              // 2. 传感器实时状态区（自动匹配大字号数值卡 / 状态触发指示灯卡）
              if (profile != null && profile.sensors.isNotEmpty) ...[
                IndustrialSectionHeader(
                  title: '传感器实时状态',
                  codeTag: 'SENSORS · ${profile.sensors.length}',
                  accent: IndustrialColors.emerald,
                ),
                _buildSensorsGrid(profile.sensors, session),
                const SizedBox(height: 20),
              ],

              // 3. 执行器控制区（自动匹配 SWITCH / SLIDER / TRIGGER）
              if (profile != null && profile.actuators.isNotEmpty) ...[
                IndustrialSectionHeader(
                  title: '执行器控制',
                  codeTag: 'ACTUATORS · ${profile.actuators.length}',
                  accent: IndustrialColors.amber,
                ),
                for (final actuator in profile.actuators)
                  _buildActuatorControl(node.id, actuator, session, isOnline),
                const SizedBox(height: 16),
              ],

              // 4. 显示器控制区（仅当自描述 JSON 包含 displays 时自动渲染）
              if (profile != null && profile.displays.isNotEmpty) ...[
                IndustrialSectionHeader(
                  title: '显示器控制',
                  codeTag: 'DISPLAYS · ${profile.displays.length}',
                  accent: IndustrialColors.violet,
                ),
                for (final display in profile.displays)
                  DisplayControlCard(
                    display: display,
                    currentText: session.displayTexts[display.id] ?? '',
                    enabled: isOnline,
                    onSend: (text) async {
                      final err = await widget.controller.sendDisplayCommand(
                        node.id,
                        display,
                        text,
                      );
                      if (err != null && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(err)),
                        );
                      }
                    },
                  ),
                const SizedBox(height: 16),
              ],

              // 尚未识别到自描述档案时的友好引导卡片
              if (profile == null) ...[
                _NoProfileStateCard(
                  connectionState: session.connectionState,
                  isGenericFallback: isGenericFallback,
                  onReconnectOrReidentify: () =>
                      widget.controller.resendInfoHandshake(node.id),
                ),
                const SizedBox(height: 18),
              ],

              // 5. 底部可折叠【原始串口日志】调试控制台
              RawSerialConsolePanel(
                logs: session.logs,
                enabled: isOnline,
                initiallyExpanded: isGenericFallback,
                onClear: () => widget.controller.clearLogs(node.id),
                onSendRaw: (cmd, appendNewline) async {
                  final err = await widget.controller.sendRawSerial(
                    node.id,
                    cmd,
                    appendNewline: appendNewline,
                  );
                  if (err != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(err)),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSensorsGrid(
    List<SensorDescriptor> sensors,
    DeviceSessionState session,
  ) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sensors.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.08,
      ),
      itemBuilder: (context, index) {
        final sensor = sensors[index];
        final value = session.sensorValues[sensor.id];
        final updatedAt = session.sensorUpdatedAt[sensor.id];

        if (sensor.isTriggerOrStatus) {
          return StatusSensorCard(sensor: sensor, value: value);
        }
        return NumericSensorCard(
          sensor: sensor,
          value: value,
          updatedAt: updatedAt,
        );
      },
    );
  }

  Widget _buildActuatorControl(
    String nodeId,
    ActuatorDescriptor actuator,
    DeviceSessionState session,
    bool isOnline,
  ) {
    if (actuator.isSlider) {
      final rawVal = session.actuatorValues[actuator.id];
      final currentVal = rawVal is num
          ? rawVal.toDouble()
          : ((actuator.min + actuator.max) / 2).roundToDouble();
      return SliderActuatorCard(
        actuator: actuator,
        value: currentVal,
        enabled: isOnline,
        onChangeEnd: (val) async {
          final err = await widget.controller.sendActuatorCommand(
            nodeId,
            actuator,
            val,
          );
          if (err != null && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(err)),
            );
          }
        },
      );
    }

    if (actuator.isTrigger) {
      return TriggerActuatorCard(
        actuator: actuator,
        enabled: isOnline,
        onTrigger: () async {
          final err = await widget.controller.sendActuatorCommand(
            nodeId,
            actuator,
            1,
          );
          if (err != null && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(err)),
            );
          }
        },
      );
    }

    // 默认按 SWITCH 处理
    final boolVal = session.actuatorValues[actuator.id] == true;
    return SwitchActuatorCard(
      actuator: actuator,
      value: boolVal,
      enabled: isOnline,
      onChanged: (val) async {
        final err = await widget.controller.sendActuatorCommand(
          nodeId,
          actuator,
          val,
        );
        if (err != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err)),
          );
        }
      },
    );
  }
}

/// 顶部设备信息卡（单片机主控型号 + 蓝牙开关 + RSSI + 【重新识别】按钮）
class _TopDeviceInfoCard extends StatelessWidget {
  final HardwareNode node;
  final DeviceSessionState session;
  final ValueChanged<bool> onToggleConnection;
  final VoidCallback onReidentify;

  const _TopDeviceInfoCard({
    required this.node,
    required this.session,
    required this.onToggleConnection,
    required this.onReidentify,
  });

  Color get _stateColor {
    switch (session.connectionState) {
      case HardwareConnectionState.connected:
        return IndustrialColors.emerald;
      case HardwareConnectionState.connecting:
      case HardwareConnectionState.handshaking:
        return IndustrialColors.amber;
      case HardwareConnectionState.disconnected:
        return IndustrialColors.textMuted;
    }
  }

  String get _stateText {
    switch (session.connectionState) {
      case HardwareConnectionState.connected:
        return session.protocolMode == ProtocolMode.genericSerial
            ? '已连接 · 通用串口'
            : '已连接 · 实时同步';
      case HardwareConnectionState.connecting:
        return '正在建立 BLE 连接...';
      case HardwareConnectionState.handshaking:
        return '正在发送 INFO 自动握手...';
      case HardwareConnectionState.disconnected:
        return '蓝牙未连接';
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = node.profile;
    final mcuTitle = profile?.mcu ??
        (session.protocolMode == ProtocolMode.genericSerial
            ? 'GENERIC UART'
            : '等待主控识别');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            IndustrialColors.bgSurfaceElevated,
            IndustrialColors.bgSurface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: session.isOnline
              ? withOpacityCompat(IndustrialColors.cyan, 0.55)
              : IndustrialColors.borderHighlight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 主控芯片徽章
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: withOpacityCompat(IndustrialColors.cyan, 0.14),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: withOpacityCompat(IndustrialColors.cyan, 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.memory_rounded,
                  color: IndustrialColors.cyan,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '主控芯片 / MCU MODEL',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: IndustrialColors.textMuted,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mcuTitle,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: IndustrialColors.cyan,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        StatusPulseDot(
                          color: _stateColor,
                          pulsing: session.isBusy || session.isOnline,
                          size: 8,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            _stateText,
                            style: TextStyle(
                              fontSize: 12,
                              color: _stateColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // 蓝牙连接状态开关
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Switch(
                    value: session.isOnline ||
                        session.connectionState ==
                            HardwareConnectionState.connecting,
                    onChanged: onToggleConnection,
                  ),
                  Text(
                    session.isOnline ? 'BLE ON' : 'BLE OFF',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      color: IndustrialColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),

          if (session.isBusy) ...[
            const SizedBox(height: 12),
            const ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(3)),
              child: LinearProgressIndicator(
                minHeight: 3,
                color: IndustrialColors.amber,
                backgroundColor: IndustrialColors.bgTerminal,
              ),
            ),
          ],

          const SizedBox(height: 14),
          const Divider(height: 1, color: IndustrialColors.borderSubtle),
          const SizedBox(height: 12),

          // 底行：RSSI 信号值 + 通道摘要 + 【重新识别】刷新按钮
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RssiSignalBars(rssi: session.liveRssi ?? node.lastRssi),
                    if (session.channelSummary != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        session.channelSummary!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 10,
                          color: IndustrialColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: IndustrialColors.cyan,
                  backgroundColor: withOpacityCompat(IndustrialColors.cyan, 0.1),
                  side: BorderSide(
                    color: withOpacityCompat(IndustrialColors.cyan, 0.55),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: session.isBusy ? null : onReidentify,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text(
                  '重新识别',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FallbackProtocolBanner extends StatelessWidget {
  final String message;

  const _FallbackProtocolBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: withOpacityCompat(IndustrialColors.amber, 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: withOpacityCompat(IndustrialColors.amber, 0.6),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: IndustrialColors.amber,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: IndustrialColors.amber,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoProfileStateCard extends StatelessWidget {
  final HardwareConnectionState connectionState;
  final bool isGenericFallback;
  final VoidCallback onReconnectOrReidentify;

  const _NoProfileStateCard({
    required this.connectionState,
    required this.isGenericFallback,
    required this.onReconnectOrReidentify,
  });

  @override
  Widget build(BuildContext context) {
    final isWorking = connectionState == HardwareConnectionState.connecting ||
        connectionState == HardwareConnectionState.handshaking;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: IndustrialColors.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(
            isWorking
                ? Icons.sync_rounded
                : isGenericFallback
                    ? Icons.terminal_rounded
                    : Icons.auto_awesome_rounded,
            size: 36,
            color: isGenericFallback
                ? IndustrialColors.amber
                : IndustrialColors.cyan,
          ),
          const SizedBox(height: 10),
          Text(
            isWorking
                ? '正在执行自描述协议握手...'
                : isGenericFallback
                    ? '当前处于通用串口调试模式'
                    : '尚未获取到硬件自描述档案',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: IndustrialColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isWorking
                ? 'App 已自动发送 {"cmd":"INFO"}，正在等待硬件返回主控与外设配置 JSON。'
                : isGenericFallback
                    ? '您可以在下方【原始串口日志】中直接查看实时收发数据流或手动发送指令；若硬件固件支持协议，可点击“重新识别”。'
                    : '开启蓝牙连接后将自动发送 {"cmd":"INFO"} 握手指令，无需任何手动参数配置。',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: IndustrialColors.textSecondary,
            ),
          ),
          if (!isWorking) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onReconnectOrReidentify,
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: const Text('发送 INFO 重新识别'),
            ),
          ],
        ],
      ),
    );
  }
}
