/// 统一的硬件通信传输层抽象（真实 BLE 蓝牙 与 内置虚拟模拟器 共享同一协议栈）
abstract class HardwareTransport {
  String get deviceId;

  /// 已重组完成的文本行数据流（按 \n 切分）
  Stream<String> get lineStream;

  /// 连接状态变更流（true: 在线, false: 断开）
  Stream<bool> get connectedStream;

  /// 信号强度 RSSI 实时流（dBm）
  Stream<int> get rssiStream;

  /// 当前是否已建立底层连接并完成 Notify 订阅
  bool get isConnected;

  /// 自动发现的透传通道描述（如 SVC: FFE0 | WR: FFE1 | NTF: FFE1）
  String? get channelSummary;

  /// 建立连接、自动发现透传服务并订阅 Notify
  Future<void> connect();

  /// 断开连接
  Future<void> disconnect();

  /// 向硬件发送 UTF-8 文本指令
  Future<void> sendString(String data);

  /// 释放全部资源
  Future<void> dispose();
}
