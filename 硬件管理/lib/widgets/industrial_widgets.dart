import 'package:flutter/material.dart';
import '../models/hardware_models.dart';
import '../theme/industrial_theme.dart';

/// 工业极客风自动硬件彩色标签（如 [STM32F103C8T6]、[DS18B20温度]、[SG90舵机]、[1602液晶屏]）
class HardwareTagChip extends StatelessWidget {
  final HardwareTag tag;

  const HardwareTagChip({super.key, required this.tag});

  Color get _accent {
    switch (tag.category) {
      case HardwareTagCategory.mcu:
        return IndustrialColors.cyan;
      case HardwareTagCategory.sensor:
        return IndustrialColors.emerald;
      case HardwareTagCategory.actuator:
        return IndustrialColors.amber;
      case HardwareTagCategory.display:
        return IndustrialColors.violet;
      case HardwareTagCategory.fallback:
        return IndustrialColors.textSecondary;
    }
  }

  IconData get _icon {
    switch (tag.category) {
      case HardwareTagCategory.mcu:
        return Icons.memory_rounded;
      case HardwareTagCategory.sensor:
        return Icons.sensors_rounded;
      case HardwareTagCategory.actuator:
        return Icons.tune_rounded;
      case HardwareTagCategory.display:
        return Icons.tv_rounded;
      case HardwareTagCategory.fallback:
        return Icons.terminal_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: withOpacityCompat(accent, 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: withOpacityCompat(accent, 0.45),
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 12, color: accent),
          const SizedBox(width: 4),
          Text(
            tag.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              fontFamily: tag.category == HardwareTagCategory.mcu ? 'monospace' : null,
              color: accent,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 格工业信号强度指示器 + RSSI dBm 数值
class RssiSignalBars extends StatelessWidget {
  final int? rssi;
  final bool showLabel;

  const RssiSignalBars({
    super.key,
    required this.rssi,
    this.showLabel = true,
  });

  int _level(int value) {
    if (value >= -58) return 4;
    if (value >= -70) return 3;
    if (value >= -84) return 2;
    return 1;
  }

  Color _color(int? value) {
    if (value == null) return IndustrialColors.textMuted;
    if (value >= -60) return IndustrialColors.emerald;
    if (value >= -75) return IndustrialColors.cyan;
    if (value >= -88) return IndustrialColors.amber;
    return IndustrialColors.coral;
  }

  @override
  Widget build(BuildContext context) {
    final activeBars = rssi == null ? 0 : _level(rssi!);
    final color = _color(rssi);

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (int i = 1; i <= 4; i++)
          Container(
            width: 3,
            height: 4.0 + i * 2.8,
            margin: const EdgeInsets.only(right: 2),
            decoration: BoxDecoration(
              color: i <= activeBars ? color : IndustrialColors.borderSubtle,
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        if (showLabel) ...[
          const SizedBox(width: 4),
          Text(
            rssi == null ? '-- dBm' : '$rssi dBm',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: rssi == null
                  ? IndustrialColors.textMuted
                  : IndustrialColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// 发光 LED 状态点（支持呼吸脉冲动画）
class StatusPulseDot extends StatefulWidget {
  final Color color;
  final bool pulsing;
  final double size;

  const StatusPulseDot({
    super.key,
    required this.color,
    this.pulsing = false,
    this.size = 9,
  });

  @override
  State<StatusPulseDot> createState() => _StatusPulseDotState();
}

class _StatusPulseDotState extends State<StatusPulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.pulsing) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant StatusPulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulsing && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.pulsing && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final glow = widget.pulsing ? 0.25 + _controller.value * 0.55 : 0.45;
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: withOpacityCompat(widget.color, glow),
                blurRadius: widget.pulsing ? 8 : 5,
                spreadRadius: widget.pulsing ? 1.5 : 0.5,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// 工业分区标题头
class IndustrialSectionHeader extends StatelessWidget {
  final String title;
  final String codeTag;
  final Color accent;
  final Widget? trailing;

  const IndustrialSectionHeader({
    super.key,
    required this.title,
    required this.codeTag,
    required this.accent,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 3.5,
            height: 18,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
              boxShadow: [
                BoxShadow(
                  color: withOpacityCompat(accent, 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: IndustrialColors.textPrimary,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: withOpacityCompat(accent, 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              codeTag,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
          const Spacer(),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
