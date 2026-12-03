import 'package:flutter/material.dart';
import '../models/hardware_models.dart';
import '../theme/industrial_theme.dart';
import 'industrial_widgets.dart';

/// 根据传感器类型自动匹配工业图标
IconData iconForSensorType(String type) {
  switch (type.toUpperCase()) {
    case 'TEMP':
    case 'TEMPERATURE':
      return Icons.thermostat_rounded;
    case 'HUMI':
    case 'HUMIDITY':
      return Icons.water_drop_outlined;
    case 'WATER':
    case 'LEVEL':
      return Icons.waves_rounded;
    case 'LIGHT':
    case 'LUX':
      return Icons.light_mode_rounded;
    case 'PIR':
    case 'MOTION':
    case 'HUMAN':
      return Icons.directions_walk_rounded;
    case 'BTN':
    case 'BUTTON':
    case 'KEY':
      return Icons.radio_button_checked_rounded;
    case 'GAS':
    case 'SMOKE':
    case 'CO2':
      return Icons.air_rounded;
    case 'FIRE':
    case 'FLAME':
      return Icons.local_fire_department_rounded;
    case 'VOLT':
    case 'VOLTAGE':
    case 'CURR':
    case 'POWER':
      return Icons.bolt_rounded;
    default:
      return Icons.sensors_rounded;
  }
}

/// 数值类传感器大字号实时数据卡片（自动适配温度、水位、光照、电压等）
class NumericSensorCard extends StatelessWidget {
  final SensorDescriptor sensor;
  final dynamic value;
  final DateTime? updatedAt;

  const NumericSensorCard({
    super.key,
    required this.sensor,
    required this.value,
    this.updatedAt,
  });

  double? get _numericValue {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  Color get _accent {
    switch (sensor.normalizedType) {
      case 'TEMP':
      case 'TEMPERATURE':
        final v = _numericValue;
        if (v != null && v >= 32) return IndustrialColors.coral;
        return IndustrialColors.cyan;
      case 'WATER':
      case 'LEVEL':
      case 'HUMI':
      case 'HUMIDITY':
        return const Color(0xFF38BDF8);
      case 'LIGHT':
      case 'LUX':
        return IndustrialColors.amber;
      case 'BTN':
      case 'BUTTON':
        return IndustrialColors.emerald;
      default:
        return IndustrialColors.emerald;
    }
  }

  double? get _gaugeRatio {
    final v = _numericValue;
    if (v == null) return null;
    if (sensor.unit.contains('%') ||
        sensor.normalizedType == 'WATER' ||
        sensor.normalizedType == 'HUMI') {
      return (v / 100.0).clamp(0.0, 1.0);
    }
    if (sensor.normalizedType == 'TEMP' ||
        sensor.normalizedType == 'TEMPERATURE') {
      return ((v + 10) / 70.0).clamp(0.0, 1.0);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent;
    final displayText = value == null ? '--' : '$value';
    final ratio = _gaugeRatio;
    final isCounterBtn = sensor.isCounterButton;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value != null
              ? withOpacityCompat(accent, 0.42)
              : IndustrialColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: withOpacityCompat(accent, 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  iconForSensorType(sensor.normalizedType),
                  size: 16,
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sensor.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: IndustrialColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${sensor.id.toUpperCase()} · ${sensor.normalizedType}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: IndustrialColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (isCounterBtn)
                StatusPulseDot(
                  color: value != null ? IndustrialColors.emerald : IndustrialColors.textMuted,
                  pulsing: updatedAt != null &&
                      DateTime.now().difference(updatedAt!).inSeconds < 2,
                  size: 8,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  displayText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: value == null
                        ? IndustrialColors.textMuted
                        : IndustrialColors.textPrimary,
                  ),
                ),
              ),
              if (sensor.unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  sensor.unit,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ],
            ],
          ),
          if (ratio != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 5,
                color: accent,
                backgroundColor: IndustrialColors.bgTerminal,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              updatedAt == null
                  ? '等待数据上报'
                  : isCounterBtn
                      ? '累计触发计数 · 实时同步'
                      : '实时遥测正常',
              style: const TextStyle(
                fontSize: 10,
                color: IndustrialColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 状态 / 触发类传感器指示灯卡片（自动适配人体红外 PIR、按钮状态、门磁、火焰等）
class StatusSensorCard extends StatelessWidget {
  final SensorDescriptor sensor;
  final dynamic value;

  const StatusSensorCard({
    super.key,
    required this.sensor,
    required this.value,
  });

  bool get _isTriggered {
    if (value == null) return false;
    if (value is bool) return value as bool;
    if (value is num) return (value as num) != 0;
    final str = value.toString().trim().toLowerCase();
    return str == '1' || str == 'true' || str == 'on' || str == 'high';
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;
    final triggered = _isTriggered;
    final accent = !hasValue
        ? IndustrialColors.textMuted
        : triggered
            ? IndustrialColors.coral
            : IndustrialColors.emerald;

    final statusText = !hasValue
        ? '待上报'
        : triggered
            ? '已触发'
            : '正常';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: triggered
            ? withOpacityCompat(IndustrialColors.coral, 0.1)
            : IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: withOpacityCompat(accent, triggered ? 0.85 : 0.4),
          width: triggered ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: withOpacityCompat(accent, 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  iconForSensorType(sensor.normalizedType),
                  size: 16,
                  color: accent,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sensor.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: IndustrialColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${sensor.id.toUpperCase()} · ${sensor.normalizedType}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: IndustrialColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              StatusPulseDot(
                color: accent,
                pulsing: triggered,
                size: 13,
              ),
              const SizedBox(width: 10),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            !hasValue
                ? '监听上报中...'
                : triggered
                    ? '检测到触发信号 (VAL=$value)'
                    : '传感器处于正常待机态 (VAL=$value)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 10,
              color: IndustrialColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// 执行器：SWITCH 开关控件卡片（发送 {"cmd":"SET","id":"a1","val":1/0}\n）
class SwitchActuatorCard extends StatelessWidget {
  final ActuatorDescriptor actuator;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const SwitchActuatorCard({
    super.key,
    required this.actuator,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accent = value ? IndustrialColors.emerald : IndustrialColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value
              ? withOpacityCompat(IndustrialColors.emerald, 0.55)
              : IndustrialColors.borderSubtle,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: withOpacityCompat(accent, 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.power_settings_new_rounded,
              color: accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actuator.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: IndustrialColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${actuator.id.toUpperCase()} · SWITCH · ${value ? "ON (1)" : "OFF (0)"}',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: enabled ? onChanged : null,
          ),
        ],
      ),
    );
  }
}

/// 执行器：SLIDER 滑动条控件卡片（拖动结束发送 {"cmd":"SET","id":"a2","val":90}\n）
class SliderActuatorCard extends StatefulWidget {
  final ActuatorDescriptor actuator;
  final double value;
  final bool enabled;
  final ValueChanged<double> onChangeEnd;

  const SliderActuatorCard({
    super.key,
    required this.actuator,
    required this.value,
    required this.enabled,
    required this.onChangeEnd,
  });

  @override
  State<SliderActuatorCard> createState() => _SliderActuatorCardState();
}

class _SliderActuatorCardState extends State<SliderActuatorCard> {
  double? _draggingValue;

  bool get _isIntegerRange =>
      widget.actuator.min == widget.actuator.min.roundToDouble() &&
      widget.actuator.max == widget.actuator.max.roundToDouble();

  String _formatVal(double v) {
    return _isIntegerRange ? v.round().toString() : v.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final current = (_draggingValue ?? widget.value)
        .clamp(widget.actuator.min, widget.actuator.max);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: withOpacityCompat(IndustrialColors.amber, 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: withOpacityCompat(IndustrialColors.amber, 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: IndustrialColors.amber,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.actuator.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: IndustrialColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${widget.actuator.id.toUpperCase()} · SLIDER [${_formatVal(widget.actuator.min)} ~ ${_formatVal(widget.actuator.max)}${widget.actuator.unit}]',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: IndustrialColors.bgTerminal,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: withOpacityCompat(IndustrialColors.amber, 0.55),
                  ),
                ),
                child: Text(
                  '${_formatVal(current)}${widget.actuator.unit}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: IndustrialColors.amber,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Slider(
            value: current,
            min: widget.actuator.min,
            max: widget.actuator.max,
            onChanged: widget.enabled
                ? (v) => setState(() => _draggingValue = v)
                : null,
            onChangeEnd: widget.enabled
                ? (v) {
                    setState(() => _draggingValue = null);
                    widget.onChangeEnd(v);
                  }
                : null,
          ),
        ],
      ),
    );
  }
}

/// 执行器：TRIGGER 点按触发控件卡片（点击发送 {"cmd":"SET","id":"a3","val":1}\n）
class TriggerActuatorCard extends StatefulWidget {
  final ActuatorDescriptor actuator;
  final bool enabled;
  final VoidCallback onTrigger;

  const TriggerActuatorCard({
    super.key,
    required this.actuator,
    required this.enabled,
    required this.onTrigger,
  });

  @override
  State<TriggerActuatorCard> createState() => _TriggerActuatorCardState();
}

class _TriggerActuatorCardState extends State<TriggerActuatorCard> {
  bool _flashing = false;

  void _handleTap() {
    if (!widget.enabled) return;
    setState(() => _flashing = true);
    widget.onTrigger();
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _flashing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _flashing ? IndustrialColors.coral : IndustrialColors.amber;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _flashing
            ? withOpacityCompat(IndustrialColors.amber, 0.14)
            : IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: withOpacityCompat(accent, _flashing ? 0.85 : 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: withOpacityCompat(accent, 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.notifications_active_rounded,
              color: accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.actuator.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: IndustrialColors.textPrimary,
                  ),
                ),
                Text(
                  '${widget.actuator.id.toUpperCase()} · TRIGGER 瞬态触发',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: IndustrialColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: widget.enabled
                  ? accent
                  : IndustrialColors.borderSubtle,
              foregroundColor: IndustrialColors.bgCanvas,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            onPressed: widget.enabled ? _handleTap : null,
            icon: const Icon(Icons.bolt_rounded, size: 17),
            label: Text(
              _flashing ? '已触发!' : '立即触发',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// 显示器控制区卡片（仅当自描述 JSON 包含 displays 时自动渲染，发送 {"cmd":"DISP","id":"d1","text":"..."}\n）
class DisplayControlCard extends StatefulWidget {
  final DisplayDescriptor display;
  final String currentText;
  final bool enabled;
  final ValueChanged<String> onSend;

  const DisplayControlCard({
    super.key,
    required this.display,
    required this.currentText,
    required this.enabled,
    required this.onSend,
  });

  @override
  State<DisplayControlCard> createState() => _DisplayControlCardState();
}

class _DisplayControlCardState extends State<DisplayControlCard> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submit([String? overrideText]) {
    final text = (overrideText ?? _textController.text).trim();
    if (text.isEmpty) return;
    widget.onSend(text);
    if (overrideText == null) {
      _textController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.currentText.isEmpty ? 'WAITING FOR DISP CMD...' : widget.currentText;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: withOpacityCompat(IndustrialColors.violet, 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.tv_rounded,
                size: 18,
                color: IndustrialColors.violet,
              ),
              const SizedBox(width: 8),
              Text(
                widget.display.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: IndustrialColors.textPrimary,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: withOpacityCompat(IndustrialColors.violet, 0.14),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${widget.display.id.toUpperCase()} · ${widget.display.normalizedType}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10,
                    color: IndustrialColors.violet,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 拟真工业液晶屏内容预览框
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0A170D),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: withOpacityCompat(IndustrialColors.lcdPhosphor, 0.4),
                width: 1.2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SCREEN PREVIEW (${widget.display.normalizedType})',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 9,
                    color: withOpacityCompat(IndustrialColors.lcdPhosphor, 0.55),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: IndustrialColors.lcdPhosphor,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // 快捷发送芯片
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['HELLO', 'IOT FORGE', 'STATUS OK', 'CLEAR']
                .map(
                  (preset) => ActionChip(
                    label: Text(
                      preset,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                    backgroundColor: IndustrialColors.bgTerminal,
                    side: const BorderSide(color: IndustrialColors.borderSubtle),
                    onPressed: widget.enabled ? () => _submit(preset) : null,
                  ),
                )
                .toList(),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _textController,
                  enabled: widget.enabled,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13,
                    color: IndustrialColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: '输入要推送至屏幕的文本（如 HELLO）',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: IndustrialColors.violet,
                  foregroundColor: IndustrialColors.bgCanvas,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                ),
                onPressed: widget.enabled ? () => _submit() : null,
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text(
                  '发送',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 底部可折叠【原始串口日志】调试控制台
class RawSerialConsolePanel extends StatefulWidget {
  final List<SerialLogEntry> logs;
  final bool enabled;
  final bool initiallyExpanded;
  final VoidCallback onClear;
  final void Function(String command, bool appendNewline) onSendRaw;

  const RawSerialConsolePanel({
    super.key,
    required this.logs,
    required this.enabled,
    this.initiallyExpanded = false,
    required this.onClear,
    required this.onSendRaw,
  });

  @override
  State<RawSerialConsolePanel> createState() => _RawSerialConsolePanelState();
}

class _RawSerialConsolePanelState extends State<RawSerialConsolePanel> {
  final TextEditingController _cmdController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late bool _expanded;
  bool _appendNewline = true;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  void didUpdateWidget(covariant RawSerialConsolePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initiallyExpanded && !oldWidget.initiallyExpanded) {
      _expanded = true;
    }
    if (widget.logs.length != oldWidget.logs.length && _expanded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _cmdController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _send() {
    final text = _cmdController.text;
    if (text.trim().isEmpty) return;
    widget.onSendRaw(text, _appendNewline);
    _cmdController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: IndustrialColors.borderSubtle),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.terminal_rounded,
                    size: 18,
                    color: IndustrialColors.cyan,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '原始串口日志',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: IndustrialColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: IndustrialColors.bgTerminal,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: IndustrialColors.borderSubtle),
                    ),
                    child: Text(
                      '${widget.logs.length} LINES',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 10,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (_expanded && widget.logs.isNotEmpty)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: '清空日志',
                      icon: const Icon(
                        Icons.delete_sweep_rounded,
                        size: 18,
                        color: IndustrialColors.textSecondary,
                      ),
                      onPressed: widget.onClear,
                    ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: IndustrialColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1, color: IndustrialColors.borderSubtle),
            // 串口日志输出区
            Container(
              height: 210,
              width: double.infinity,
              color: IndustrialColors.bgTerminal,
              padding: const EdgeInsets.all(10),
              child: widget.logs.isEmpty
                  ? const Center(
                      child: Text(
                        '暂无串口收发数据流',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          color: IndustrialColors.textMuted,
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      itemCount: widget.logs.length,
                      itemBuilder: (context, index) {
                        final entry = widget.logs[index];
                        final Color tagColor;
                        final String tagPrefix;
                        switch (entry.direction) {
                          case SerialLogDirection.tx:
                            tagColor = IndustrialColors.cyan;
                            tagPrefix = 'TX>';
                            break;
                          case SerialLogDirection.rx:
                            tagColor = IndustrialColors.emerald;
                            tagPrefix = 'RX<';
                            break;
                          case SerialLogDirection.system:
                            tagColor = IndustrialColors.amber;
                            tagPrefix = 'SYS';
                            break;
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: SelectableText.rich(
                            TextSpan(
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                height: 1.35,
                              ),
                              children: [
                                TextSpan(
                                  text: '[${entry.formattedTime}] ',
                                  style: const TextStyle(
                                    color: IndustrialColors.textMuted,
                                  ),
                                ),
                                TextSpan(
                                  text: '$tagPrefix ',
                                  style: TextStyle(
                                    color: tagColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                TextSpan(
                                  text: entry.payload,
                                  style: const TextStyle(
                                    color: IndustrialColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            // 手动发送测试指令区
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => setState(() => _appendNewline = !_appendNewline),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _appendNewline
                            ? withOpacityCompat(IndustrialColors.cyan, 0.16)
                            : IndustrialColors.bgTerminal,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _appendNewline
                              ? IndustrialColors.cyan
                              : IndustrialColors.borderSubtle,
                        ),
                      ),
                      child: Text(
                        r'\n',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _appendNewline
                              ? IndustrialColors.cyan
                              : IndustrialColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _cmdController,
                      enabled: widget.enabled,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: IndustrialColors.textPrimary,
                      ),
                      decoration: const InputDecoration(
                        hintText: '手动发送测试指令，如 {"cmd":"INFO"}',
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: widget.enabled
                          ? IndustrialColors.cyan
                          : IndustrialColors.borderSubtle,
                      foregroundColor: IndustrialColors.bgCanvas,
                    ),
                    onPressed: widget.enabled ? _send : null,
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
