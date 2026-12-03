import 'dart:convert';

/// 硬件蓝牙连接状态
enum HardwareConnectionState {
  disconnected,
  connecting,
  handshaking,
  connected,
}

/// 协议工作模式
enum ProtocolMode {
  unknown,
  selfDescribing,
  genericSerial,
}

/// 串口日志方向
enum SerialLogDirection {
  tx,
  rx,
  system,
}

/// 首页彩色硬件标签分类
enum HardwareTagCategory {
  mcu,
  sensor,
  actuator,
  display,
  fallback,
}

/// 自动生成的硬件标签
class HardwareTag {
  final String label;
  final HardwareTagCategory category;

  const HardwareTag({
    required this.label,
    required this.category,
  });
}

/// 传感器自描述模型
class SensorDescriptor {
  final String id;
  final String type;
  final String name;
  final String unit;

  const SensorDescriptor({
    required this.id,
    required this.type,
    required this.name,
    this.unit = '',
  });

  String get normalizedType => type.trim().toUpperCase();

  /// 是否为带计数的物理按钮（如 BTN + "次"）
  bool get isCounterButton =>
      (normalizedType == 'BTN' || normalizedType == 'BUTTON') &&
      unit.trim().isNotEmpty;

  /// 是否应渲染为状态/触发指示灯类传感器
  bool get isTriggerOrStatus {
    const statusTypes = <String>{
      'PIR',
      'MOTION',
      'HUMAN',
      'DOOR',
      'FIRE',
      'FLAME',
      'GAS',
      'SMOKE',
      'TOUCH',
      'BOOL',
      'SWITCH_IN',
      'REED',
      'HALL',
      'VIBRATION',
      'IR',
      'ALARM',
      'KEY',
    };
    const numericTypes = <String>{
      'TEMP',
      'TEMPERATURE',
      'HUMI',
      'HUMIDITY',
      'WATER',
      'LEVEL',
      'LIGHT',
      'LUX',
      'VOLT',
      'VOLTAGE',
      'CURR',
      'CURRENT',
      'POWER',
      'PRESS',
      'PRESSURE',
      'DIST',
      'DISTANCE',
      'RPM',
      'PH',
      'CO2',
      'PM25',
      'ADC',
      'COUNT',
      'SPEED',
      'WEIGHT',
    };

    if (statusTypes.contains(normalizedType)) return true;
    if (normalizedType == 'BTN' || normalizedType == 'BUTTON') {
      return unit.trim().isEmpty;
    }
    if (numericTypes.contains(normalizedType)) return false;
    return unit.trim().isEmpty;
  }

  factory SensorDescriptor.fromJson(Map<String, dynamic> json) {
    return SensorDescriptor(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'UNKNOWN').toString().toUpperCase(),
      name: (json['name'] ?? json['id'] ?? '传感器').toString(),
      unit: (json['unit'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'unit': unit,
      };
}

/// 执行器自描述模型
class ActuatorDescriptor {
  final String id;
  final String type;
  final String name;
  final double min;
  final double max;
  final String unit;

  const ActuatorDescriptor({
    required this.id,
    required this.type,
    required this.name,
    this.min = 0,
    this.max = 100,
    this.unit = '',
  });

  String get normalizedType => type.trim().toUpperCase();

  bool get isSwitch => normalizedType == 'SWITCH' || normalizedType == 'RELAY';
  bool get isSlider =>
      normalizedType == 'SLIDER' ||
      normalizedType == 'PWM' ||
      normalizedType == 'SERVO';
  bool get isTrigger =>
      normalizedType == 'TRIGGER' ||
      normalizedType == 'PULSE' ||
      normalizedType == 'BEEP';

  factory ActuatorDescriptor.fromJson(Map<String, dynamic> json) {
    final rawMin = json['min'];
    final rawMax = json['max'];
    final parsedMin = rawMin is num ? rawMin.toDouble() : double.tryParse('$rawMin') ?? 0.0;
    final parsedMax = rawMax is num ? rawMax.toDouble() : double.tryParse('$rawMax') ?? 100.0;
    return ActuatorDescriptor(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'SWITCH').toString().toUpperCase(),
      name: (json['name'] ?? json['id'] ?? '执行器').toString(),
      min: parsedMin,
      max: parsedMax > parsedMin ? parsedMax : parsedMin + 100.0,
      unit: (json['unit'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'min': min,
        'max': max,
        'unit': unit,
      };
}

/// 显示器自描述模型
class DisplayDescriptor {
  final String id;
  final String type;
  final String name;

  const DisplayDescriptor({
    required this.id,
    required this.type,
    required this.name,
  });

  String get normalizedType => type.trim().toUpperCase();

  factory DisplayDescriptor.fromJson(Map<String, dynamic> json) {
    return DisplayDescriptor(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? 'LCD').toString().toUpperCase(),
      name: (json['name'] ?? json['id'] ?? '显示屏').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
      };
}

/// 硬件自描述完整档案（握手后自动解析并本地缓存）
class HardwareProfile {
  final String mcu;
  final List<SensorDescriptor> sensors;
  final List<ActuatorDescriptor> actuators;
  final List<DisplayDescriptor> displays;
  final DateTime recognizedAt;

  const HardwareProfile({
    required this.mcu,
    required this.sensors,
    required this.actuators,
    required this.displays,
    required this.recognizedAt,
  });

  /// 自动生成首页卡片展示的彩色硬件标签（全程零手动配置）
  List<HardwareTag> buildAutoTags() {
    final tags = <HardwareTag>[];
    if (mcu.trim().isNotEmpty) {
      tags.add(HardwareTag(label: mcu.trim(), category: HardwareTagCategory.mcu));
    }
    for (final s in sensors) {
      tags.add(HardwareTag(label: s.name, category: HardwareTagCategory.sensor));
    }
    for (final a in actuators) {
      tags.add(HardwareTag(label: a.name, category: HardwareTagCategory.actuator));
    }
    for (final d in displays) {
      tags.add(HardwareTag(label: d.name, category: HardwareTagCategory.display));
    }
    return tags;
  }

  int get totalPeripherals => sensors.length + actuators.length + displays.length;

  factory HardwareProfile.fromJson(Map<String, dynamic> json) {
    final rawSensors = json['sensors'];
    final rawActuators = json['actuators'];
    final rawDisplays = json['displays'];

    final sensors = <SensorDescriptor>[];
    if (rawSensors is List) {
      for (final item in rawSensors) {
        if (item is Map<String, dynamic>) {
          sensors.add(SensorDescriptor.fromJson(item));
        } else if (item is Map) {
          sensors.add(SensorDescriptor.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final actuators = <ActuatorDescriptor>[];
    if (rawActuators is List) {
      for (final item in rawActuators) {
        if (item is Map<String, dynamic>) {
          actuators.add(ActuatorDescriptor.fromJson(item));
        } else if (item is Map) {
          actuators.add(ActuatorDescriptor.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final displays = <DisplayDescriptor>[];
    if (rawDisplays is List) {
      for (final item in rawDisplays) {
        if (item is Map<String, dynamic>) {
          displays.add(DisplayDescriptor.fromJson(item));
        } else if (item is Map) {
          displays.add(DisplayDescriptor.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final parsedTime = json['recognizedAt'] is String
        ? DateTime.tryParse(json['recognizedAt'] as String)
        : null;

    return HardwareProfile(
      mcu: (json['mcu'] ?? 'UNKNOWN MCU').toString(),
      sensors: sensors,
      actuators: actuators,
      displays: displays,
      recognizedAt: parsedTime ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'mcu': mcu,
        'sensors': sensors.map((e) => e.toJson()).toList(),
        'actuators': actuators.map((e) => e.toJson()).toList(),
        'displays': displays.map((e) => e.toJson()).toList(),
        'recognizedAt': recognizedAt.toIso8601String(),
      };
}

/// 已管理的硬件节点（持久化于本地）
class HardwareNode {
  final String id;
  final String name;
  final bool isVirtual;
  final String? virtualPresetId;
  final int? lastRssi;
  final HardwareProfile? profile;
  final ProtocolMode lastProtocolMode;
  final DateTime? lastConnectedAt;

  const HardwareNode({
    required this.id,
    required this.name,
    this.isVirtual = false,
    this.virtualPresetId,
    this.lastRssi,
    this.profile,
    this.lastProtocolMode = ProtocolMode.unknown,
    this.lastConnectedAt,
  });

  HardwareNode copyWith({
    String? id,
    String? name,
    bool? isVirtual,
    String? virtualPresetId,
    int? lastRssi,
    HardwareProfile? profile,
    bool clearProfile = false,
    ProtocolMode? lastProtocolMode,
    DateTime? lastConnectedAt,
  }) {
    return HardwareNode(
      id: id ?? this.id,
      name: name ?? this.name,
      isVirtual: isVirtual ?? this.isVirtual,
      virtualPresetId: virtualPresetId ?? this.virtualPresetId,
      lastRssi: lastRssi ?? this.lastRssi,
      profile: clearProfile ? null : (profile ?? this.profile),
      lastProtocolMode: lastProtocolMode ?? this.lastProtocolMode,
      lastConnectedAt: lastConnectedAt ?? this.lastConnectedAt,
    );
  }

  factory HardwareNode.fromJson(Map<String, dynamic> json) {
    ProtocolMode mode = ProtocolMode.unknown;
    final modeName = json['lastProtocolMode']?.toString();
    for (final value in ProtocolMode.values) {
      if (value.name == modeName) {
        mode = value;
        break;
      }
    }

    HardwareProfile? profile;
    if (json['profile'] is Map) {
      profile = HardwareProfile.fromJson(
        Map<String, dynamic>.from(json['profile'] as Map),
      );
    }

    return HardwareNode(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '未命名硬件节点').toString(),
      isVirtual: json['isVirtual'] == true,
      virtualPresetId: json['virtualPresetId']?.toString(),
      lastRssi: json['lastRssi'] is num ? (json['lastRssi'] as num).toInt() : null,
      profile: profile,
      lastProtocolMode: mode,
      lastConnectedAt: json['lastConnectedAt'] is String
          ? DateTime.tryParse(json['lastConnectedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isVirtual': isVirtual,
        'virtualPresetId': virtualPresetId,
        'lastRssi': lastRssi,
        'profile': profile?.toJson(),
        'lastProtocolMode': lastProtocolMode.name,
        'lastConnectedAt': lastConnectedAt?.toIso8601String(),
      };

  static String encodeList(List<HardwareNode> nodes) {
    return jsonEncode(nodes.map((e) => e.toJson()).toList());
  }

  static List<HardwareNode> decodeList(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((e) => HardwareNode.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

/// 串口收发日志条目
class SerialLogEntry {
  final DateTime timestamp;
  final SerialLogDirection direction;
  final String payload;

  const SerialLogEntry({
    required this.timestamp,
    required this.direction,
    required this.payload,
  });

  String get formattedTime {
    final h = timestamp.hour.toString().padLeft(2, '0');
    final m = timestamp.minute.toString().padLeft(2, '0');
    final s = timestamp.second.toString().padLeft(2, '0');
    final ms = (timestamp.millisecond ~/ 10).toString().padLeft(2, '0');
    return '$h:$m:$s.$ms';
  }
}
