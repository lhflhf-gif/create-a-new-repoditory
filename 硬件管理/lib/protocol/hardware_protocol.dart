import 'dart:convert';
import '../models/hardware_models.dart';

/// 解析后的数据包类型
enum ProtocolPacketType {
  profile,
  telemetry,
  ack,
  raw,
}

/// 协议行解析结果
class ProtocolParseResult {
  final ProtocolPacketType type;
  final HardwareProfile? profile;
  final Map<String, dynamic>? telemetry;
  final Map<String, dynamic>? ack;
  final String rawLine;

  const ProtocolParseResult._({
    required this.type,
    required this.rawLine,
    this.profile,
    this.telemetry,
    this.ack,
  });

  factory ProtocolParseResult.profile(HardwareProfile profile, String raw) {
    return ProtocolParseResult._(
      type: ProtocolPacketType.profile,
      profile: profile,
      rawLine: raw,
    );
  }

  factory ProtocolParseResult.telemetry(Map<String, dynamic> data, String raw) {
    return ProtocolParseResult._(
      type: ProtocolPacketType.telemetry,
      telemetry: data,
      rawLine: raw,
    );
  }

  factory ProtocolParseResult.ack(Map<String, dynamic> ack, String raw) {
    return ProtocolParseResult._(
      type: ProtocolPacketType.ack,
      ack: ack,
      rawLine: raw,
    );
  }

  factory ProtocolParseResult.raw(String raw) {
    return ProtocolParseResult._(
      type: ProtocolPacketType.raw,
      rawLine: raw,
    );
  }
}

/// 自适应物联网硬件蓝牙协议编解码器
class HardwareProtocol {
  /// 握手查询指令（严格按约定末尾带 \n）
  static const String infoCommand = '{"cmd":"INFO"}\n';

  /// 握手超时时间：3 秒未收到标准 JSON 自动切通用串口调试模式
  static const Duration handshakeTimeout = Duration(seconds: 3);

  /// 构造执行器控制指令：{"cmd":"SET","id":"a1","val":1}\n
  static String buildSetCommand(String id, dynamic value) {
    return '${jsonEncode({'cmd': 'SET', 'id': id, 'val': value})}\n';
  }

  /// 构造显示器控制指令：{"cmd":"DISP","id":"d1","text":"HELLO"}\n
  static String buildDisplayCommand(String id, String text) {
    return '${jsonEncode({'cmd': 'DISP', 'id': id, 'text': text})}\n';
  }

  /// 解析从 BLE 串口收到的一行文本
  static ProtocolParseResult parseLine(String rawLine) {
    final trimmed = rawLine.trim();
    if (trimmed.isEmpty) {
      return ProtocolParseResult.raw(rawLine);
    }

    final jsonCandidate = _extractJsonObject(trimmed);
    if (jsonCandidate == null) {
      return ProtocolParseResult.raw(trimmed);
    }

    try {
      final decoded = jsonDecode(jsonCandidate);
      if (decoded is! Map) {
        return ProtocolParseResult.raw(trimmed);
      }
      final map = Map<String, dynamic>.from(decoded);

      // 1. 判断是否为自描述 INFO 数据包
      if (_isSelfDescribingProfile(map)) {
        final profile = HardwareProfile.fromJson(map);
        return ProtocolParseResult.profile(profile, trimmed);
      }

      // 2. 判断是否为纯控制应答包（例如 {"ack":"SET","ok":true}）
      if (_isAckPacket(map)) {
        return ProtocolParseResult.ack(map, trimmed);
      }

      // 3. 判断是否为传感器实时上报数据包（如 {"s1": 26.4, "s2": 1, "s3": 5}）
      final telemetry = _extractTelemetry(map);
      if (telemetry.isNotEmpty) {
        return ProtocolParseResult.telemetry(telemetry, trimmed);
      }

      return ProtocolParseResult.raw(trimmed);
    } catch (_) {
      return ProtocolParseResult.raw(trimmed);
    }
  }

  static bool _isSelfDescribingProfile(Map<String, dynamic> map) {
    final hasMcu = map['mcu'] is String && (map['mcu'] as String).trim().isNotEmpty;
    final hasSensors = map['sensors'] is List;
    final hasActuators = map['actuators'] is List;
    final hasDisplays = map['displays'] is List;
    return hasMcu || hasSensors || hasActuators || hasDisplays;
  }

  static bool _isAckPacket(Map<String, dynamic> map) {
    const ackKeys = {'ack', 'ok', 'status', 'msg', 'err', 'error'};
    if (map.isEmpty) return false;
    final allAckKeys = map.keys.every((k) => ackKeys.contains(k.toLowerCase()));
    return allAckKeys;
  }

  static Map<String, dynamic> _extractTelemetry(Map<String, dynamic> map) {
    // 兼容平铺格式 {"s1": 26.4, "s2": 1} 与嵌套格式 {"data": {"s1": 26.4}}
    final source = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;

    const reservedKeys = {'cmd', 'ack', 'ok', 'status', 'msg', 'error', 'mcu'};
    final result = <String, dynamic>{};
    source.forEach((key, value) {
      if (reservedKeys.contains(key.toLowerCase())) return;
      if (value is num || value is bool || value is String) {
        result[key] = value;
      }
    });
    return result;
  }

  static String? _extractJsonObject(String input) {
    final start = input.indexOf('{');
    final end = input.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      return null;
    }
    return input.substring(start, end + 1);
  }
}

/// BLE 分包粘包行重组缓冲器
/// 解决 BLE 4.0 默认 20 字节 MTU 导致的 JSON 分片接收问题
class BleLineAssembler {
  final StringBuffer _buffer = StringBuffer();
  static const int _maxBufferChars = 8192;

  /// 喂入新收到的字节片段，返回所有已组装完成的整行文本
  List<String> addBytes(List<int> bytes) {
    if (bytes.isEmpty) return const [];
    final chunk = utf8.decode(bytes, allowMalformed: true);
    return addText(chunk);
  }

  /// 喂入字符串片段，按 \n / \r\n 切分出完整数据行
  List<String> addText(String chunk) {
    if (chunk.isEmpty) return const [];
    _buffer.write(chunk);

    var content = _buffer.toString();
    // 防止硬件持续发乱码不带换行导致内存膨胀
    if (content.length > _maxBufferChars) {
      content = content.substring(content.length - _maxBufferChars);
    }

    final lines = <String>[];
    var newlineIdx = content.indexOf('\n');
    while (newlineIdx != -1) {
      final line = content.substring(0, newlineIdx).replaceAll('\r', '').trim();
      if (line.isNotEmpty) {
        lines.add(line);
      }
      content = content.substring(newlineIdx + 1);
      newlineIdx = content.indexOf('\n');
    }

    _buffer.clear();
    if (content.isNotEmpty) {
      _buffer.write(content);
    }
    return lines;
  }

  /// 强制冲刷缓冲区残留（用于非换行结束的调试输出）
  String flush() {
    final leftover = _buffer.toString().trim();
    _buffer.clear();
    return leftover;
  }

  void clear() {
    _buffer.clear();
  }
}
