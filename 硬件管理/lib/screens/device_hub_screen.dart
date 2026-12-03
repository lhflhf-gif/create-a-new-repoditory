import 'package:flutter/material.dart';
import '../models/hardware_models.dart';
import '../services/hardware_hub_controller.dart';
import '../services/virtual_hardware_simulator.dart';
import '../theme/industrial_theme.dart';
import '../widgets/ble_scan_sheet.dart';
import '../widgets/hardware_node_card.dart';
import '../widgets/industrial_widgets.dart';
import 'device_detail_screen.dart';

/// 首页：硬件系统总览（Device Hub）
class DeviceHubScreen extends StatelessWidget {
  final HardwareHubController controller;

  const DeviceHubScreen({super.key, required this.controller});

  Future<void> _openBleScanSheet(BuildContext context) async {
    final selected = await showModalBottomSheet<SelectedBleDevice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: IndustrialColors.bgSurface,
      builder: (_) => BleScanSheet(controller: controller),
    );

    if (selected == null || !context.mounted) return;

    final node = await controller.addOrUpdateBleNode(
      id: selected.id,
      name: selected.name,
      rssi: selected.rssi,
    );

    if (!context.mounted) return;
    _openDetailPage(context, node, autoConnect: true);
  }

  Future<void> _openVirtualDemoSheet(BuildContext context) async {
    final preset = await showModalBottomSheet<VirtualHardwarePreset>(
      context: context,
      backgroundColor: IndustrialColors.bgSurface,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: IndustrialColors.borderHighlight,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: withOpacityCompat(IndustrialColors.violet, 0.16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: withOpacityCompat(IndustrialColors.violet, 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.science_rounded,
                      color: IndustrialColors.violet,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '虚拟硬件演示（内置蓝牙模拟器）',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: IndustrialColors.textPrimary,
                          ),
                        ),
                        Text(
                          '点击任意虚拟节点，完整演示连接 → INFO 握手 → 自动打标签 → 动态 UI 生成闭环',
                          style: TextStyle(
                            fontSize: 11,
                            color: IndustrialColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final item in VirtualHardwareCatalog.all) ...[
                _VirtualPresetCard(
                  preset: item,
                  onTap: () => Navigator.of(sheetCtx).pop(item),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );

    if (preset == null || !context.mounted) return;
    final node = await controller.addOrUpdateVirtualNode(preset);
    if (!context.mounted) return;
    _openDetailPage(context, node, autoConnect: true);
  }

  void _openDetailPage(
    BuildContext context,
    HardwareNode node, {
    required bool autoConnect,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeviceDetailScreen(
          controller: controller,
          nodeId: node.id,
          autoConnect: autoConnect,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteNode(
    BuildContext context,
    HardwareNode node,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: IndustrialColors.bgSurfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: IndustrialColors.borderHighlight),
        ),
        title: const Text(
          '移除硬件节点',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: IndustrialColors.textPrimary,
          ),
        ),
        content: Text(
          '确定从总览列表中移除“${node.name}”及其本地硬件标签缓存吗？',
          style: const TextStyle(color: IndustrialColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: IndustrialColors.coral,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('移除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.removeNode(node.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final nodes = controller.nodes;

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 64,
            title: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        withOpacityCompat(IndustrialColors.cyan, 0.25),
                        withOpacityCompat(IndustrialColors.emerald, 0.18),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: withOpacityCompat(IndustrialColors.cyan, 0.65),
                    ),
                  ),
                  child: const Icon(
                    Icons.memory_rounded,
                    color: IndustrialColors.cyan,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'IoT Forge',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: IndustrialColors.textPrimary,
                      ),
                    ),
                    Text(
                      '自适应物联网硬件中枢',
                      style: TextStyle(
                        fontSize: 11,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              // 首页右上角【虚拟硬件演示】入口
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: IndustrialColors.violet,
                    backgroundColor: withOpacityCompat(
                      IndustrialColors.violet,
                      0.12,
                    ),
                    side: BorderSide(
                      color: withOpacityCompat(IndustrialColors.violet, 0.55),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => _openVirtualDemoSheet(context),
                  icon: const Icon(Icons.science_rounded, size: 16),
                  label: const Text(
                    '虚拟硬件演示',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: !controller.initialized
              ? const Center(
                  child: CircularProgressIndicator(color: IndustrialColors.cyan),
                )
              : CustomScrollView(
                  slivers: [
                    // 顶部工业统计状态栏 + 醒目的【+ 扫描添加硬件】按钮
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                        child: _TopTelemetryBanner(
                          totalCount: controller.totalNodeCount,
                          onlineCount: controller.onlineNodeCount,
                          onScanAdd: () => _openBleScanSheet(context),
                        ),
                      ),
                    ),

                    if (nodes.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyHubPlaceholder(
                          onScanAdd: () => _openBleScanSheet(context),
                          onVirtualDemo: () => _openVirtualDemoSheet(context),
                        ),
                      )
                    else ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                          child: IndustrialSectionHeader(
                            title: '已管理硬件系统',
                            codeTag: 'DEVICE HUB',
                            accent: IndustrialColors.cyan,
                            trailing: Text(
                              '点击卡片进入动态面板',
                              style: const TextStyle(
                                fontSize: 11,
                                color: IndustrialColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final node = nodes[index];
                              final session = controller.getSession(node.id);
                              return HardwareNodeCard(
                                node: node,
                                session: session,
                                onTap: () => _openDetailPage(
                                  context,
                                  node,
                                  autoConnect: !session.isOnline,
                                ),
                                onToggleConnect: () async {
                                  if (session.isOnline) {
                                    await controller.disconnectNode(node.id);
                                  } else {
                                    final err =
                                        await controller.connectNode(node.id);
                                    if (err != null && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text(err)),
                                      );
                                    }
                                  }
                                },
                                onDelete: () =>
                                    _confirmDeleteNode(context, node),
                              );
                            },
                            childCount: nodes.length,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// 顶部状态总览卡片（已管理硬件节点数 + 当前在线数 + 【+ 扫描添加硬件】按钮）
class _TopTelemetryBanner extends StatelessWidget {
  final int totalCount;
  final int onlineCount;
  final VoidCallback onScanAdd;

  const _TopTelemetryBanner({
    required this.totalCount,
    required this.onlineCount,
    required this.onScanAdd,
  });

  @override
  Widget build(BuildContext context) {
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
        border: Border.all(color: IndustrialColors.borderHighlight),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: '已管理硬件节点数',
                  value: '$totalCount',
                  unit: 'NODES',
                  accent: IndustrialColors.cyan,
                ),
              ),
              Container(
                width: 1,
                height: 44,
                color: IndustrialColors.borderSubtle,
              ),
              Expanded(
                child: _MetricTile(
                  label: '当前在线数',
                  value: '$onlineCount',
                  unit: 'ONLINE',
                  accent: onlineCount > 0
                      ? IndustrialColors.emerald
                      : IndustrialColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: IndustrialColors.cyan,
                foregroundColor: IndustrialColors.bgCanvas,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              onPressed: onScanAdd,
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              label: const Text(
                '+ 扫描添加硬件',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color accent;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: IndustrialColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              unit,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: withOpacityCompat(accent, 0.75),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EmptyHubPlaceholder extends StatelessWidget {
  final VoidCallback onScanAdd;
  final VoidCallback onVirtualDemo;

  const _EmptyHubPlaceholder({
    required this.onScanAdd,
    required this.onVirtualDemo,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: withOpacityCompat(IndustrialColors.cyan, 0.08),
                shape: BoxShape.circle,
                border: Border.all(
                  color: withOpacityCompat(IndustrialColors.cyan, 0.35),
                ),
              ),
              child: const Icon(
                Icons.bluetooth_connected_rounded,
                size: 34,
                color: IndustrialColors.cyan,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '零手动配置 · 硬件即插即用',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: IndustrialColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '连接任意支持自描述协议的 BLE 硬件节点后，App 将自动发送 {"cmd":"INFO"} 握手指令，自动打上主控与外设标签并动态生成专属监控控制界面。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: IndustrialColors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: IndustrialColors.violet,
                    side: BorderSide(
                      color: withOpacityCompat(IndustrialColors.violet, 0.6),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                  ),
                  onPressed: onVirtualDemo,
                  icon: const Icon(Icons.science_rounded, size: 18),
                  label: const Text('无硬件体验虚拟演示'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VirtualPresetCard extends StatelessWidget {
  final VirtualHardwarePreset preset;
  final VoidCallback onTap;

  const _VirtualPresetCard({
    required this.preset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isStm32 = preset.presetId == VirtualHardwareCatalog.stm32PresetId;
    final accent = isStm32 ? IndustrialColors.cyan : IndustrialColors.emerald;

    return Material(
      color: IndustrialColors.bgCanvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: withOpacityCompat(accent, 0.45),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: withOpacityCompat(accent, 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  isStm32 ? Icons.developer_board_rounded : Icons.memory_rounded,
                  color: accent,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preset.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: IndustrialColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${preset.mcuName} · ${preset.deviceId}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preset.summary,
                      style: const TextStyle(
                        fontSize: 12,
                        color: IndustrialColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.play_arrow_rounded,
                color: accent,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
