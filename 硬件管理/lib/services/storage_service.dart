import 'package:shared_preferences/shared_preferences.dart';
import '../models/hardware_models.dart';

/// 本地持久化存储服务：缓存已添加的硬件节点及其自动识别出的硬件档案与标签
class HardwareStorageService {
  static const String _storageKey = 'iot_forge_managed_hardware_nodes_v1';

  Future<List<HardwareNode>> loadNodes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return [];
      return HardwareNode.decodeList(raw);
    } catch (_) {
      return [];
    }
  }

  Future<void> saveNodes(List<HardwareNode> nodes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, HardwareNode.encodeList(nodes));
    } catch (_) {
      // 忽略持久化异常，避免影响主流程
    }
  }
}
