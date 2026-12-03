import 'package:flutter/material.dart';
import '../models/hardware_models.dart';
import '../services/hardware_hub_controller.dart';
import '../theme/industrial_theme.dart';
import 'industrial_widgets.dart';

/// 首页 Device Hub 的单个硬件节点卡片（自动展示握手识别出的彩色硬件标签）
class HardwareNodeCard extends StatelessWidget {
  final HardwareNode node;
  final DeviceSessionState session;
  final VoidCallback onTap;
  final VoidCallback onToggleConnect;
  final VoidCallback onDelete;

  const HardwareNodeCard({
    super.key,
    required this.node,
    required this.session,
    required this.onTap,
    required this.onToggleConnect,
    required this.onDelete,
  });

  Color get _statusColor {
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

  String get _statusLabel {
    switch (session.connectionState) {
      case HardwareConnectionState.connected:
        return '在线';
      case HardwareConnectionState.connecting:
        return '连接中';
      case HardwareConnectionState.handshaking:
        return '握手中';
      case HardwareConnectionState.disconnected:
        return '离线';
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = node.profile;
    final tags = profile != null ? profile.buildAutoTags() : <HardwareTag>[];
    final isOnline = session.isOnline;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: IndustrialColors.bgSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isOnline
              ? withOpacityCompat(IndustrialColors.cyan, 0.5)
              : IndustrialColors.borderSubtle,
          width: isOnline ? 1.2 : 1.0,
        ),
        boxShadow: isOnline
            ? [
                BoxShadow(
                  color: withOpacityCompat(IndustrialColors.cyan, 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 顶行：状态 LED + 设备名 + 虚拟标记 + 操作菜单
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    StatusPulseDot(
                      color: _statusColor,
                      pulsing: session.isBusy || isOnline,
                      size: 10,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  node.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: IndustrialColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (node.isVirtual) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: withOpacityCompat(
                                      IndustrialColors.violet,
                                      0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: withOpacityCompat(
                                        IndustrialColors.violet,
                                        0.5,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    '虚拟模拟',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: IndustrialColors.violet,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Text(
                                node.id,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: IndustrialColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              RssiSignalBars(rssi: session.liveRssi ?? node.lastRssi),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // 状态胶囊 + 快捷开关
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: withOpacityCompat(_statusColor, 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: withOpacityCompat(_statusColor, 0.45),
                        ),
                      ),
                      child: Text(
                        _statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _statusColor,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: IndustrialColors.textSecondary,
                      ),
                      color: IndustrialColors.bgSurfaceElevated,
                      onSelected: (value) {
                        if (value == 'toggle') {
                          onToggleConnect();
                        } else if (value == 'delete') {
                          onDelete();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem<String>(
                          value: 'toggle',
                          child: Row(
                            children: [
                              Icon(
                                isOnline
                                    ? Icons.bluetooth_disabled_rounded
                                    : Icons.bluetooth_connected_rounded,
                                size: 16,
                                color: IndustrialColors.cyan,
                              ),
                              const SizedBox(width: 8),
                              Text(isOnline ? '断开连接' : '连接并识别'),
                            ],
                          ),
                        ),
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: IndustrialColors.coral,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '移除节点',
                                style: TextStyle(color: IndustrialColors.coral),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 12),
                const Divider(height: 1, color: IndustrialColors.borderSubtle),
                const SizedBox(height: 10),

                // 自动生成的彩色硬件标签区（离线也能看到上次握手缓存的标签）
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: tags.map((t) => HardwareTagChip(tag: t)).toList(),
                  )
                else if (node.lastProtocolMode == ProtocolMode.genericSerial ||
                    session.protocolMode == ProtocolMode.genericSerial)
                  const Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      HardwareTagChip(
                        tag: HardwareTag(
                          label: '通用串口调试模式',
                          category: HardwareTagCategory.fallback,
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 13,
                        color: IndustrialColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '点击卡片建立蓝牙连接，自动握手识别主控与外设标签',
                        style: const TextStyle(
                          fontSize: 12,
                          color: IndustrialColors.textMuted,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
