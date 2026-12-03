# IoT Forge — 自适应物联网硬件管理系统（Flutter Android 原生 App）

一款面向 Android 手机的**深色现代工业极客风**原生 BLE 物联网硬件管理系统。核心特性为 **BLE 即插即用、零手动配置、硬件自描述自动识别与全动态 UI 渲染**。

## 核心功能亮点

1. **权限与 BLE 透传底层管理**
   - 集成 `flutter_blue_plus` 与 `permission_handler`，适配 RTL8762、JDY-08/16/18/23/31、HC-08、HM-10、Nordic NUS 等低功耗蓝牙透传模块。
   - 扫描前自动申请 Android 12+ `BLUETOOTH_SCAN`、`BLUETOOTH_CONNECT` 及定位权限，并友好提示开启蓝牙和定位开关。
   - 自动匹配透传服务与读写/通知特征值（支持单特征读写通知与双特征读写分离），自动协商 MTU、分包发送与 `\n` 行重组。

2. **首页：硬件系统总览（Device Hub）**
   - 顶部状态栏展示 **已管理硬件节点数** 与 **当前在线数**，提供醒目的 **【+ 扫描添加硬件】** 按钮。
   - 底部扫描抽屉实时列出周边 BLE 设备（设备名称、MAC 地址、实时 RSSI 信号强度与信号格）。
   - 硬件握手识别完成后，首页卡片自动生成彩色分类标签（MCU 主控、传感器、执行器、显示器），并通过 `SharedPreferences` 持久化，离线启动仍可直接查看。

3. **蓝牙自动握手与自描述协议**
   - 连接并订阅 Notify 后立即自动发送：`{"cmd":"INFO"}\n`
   - 自动解析主控 `mcu`、`sensors`、`actuators`、`displays` 并落盘缓存。
   - 3 秒内未收到标准自描述 JSON 时，自动平滑切换至 **通用串口调试模式** 并友好提示，不崩溃。

4. **硬件详情页（全自动动态 UI 渲染）**
   - **顶部信息卡**：主控芯片型号、蓝牙开关、实时 RSSI、透传通道信息与 **【重新识别】** 按钮。
   - **传感器实时状态区**：数值类（温度/水位/光照/按钮计数等）自动渲染大字号实时卡片；状态触发类（人体红外/门磁/报警等）自动渲染带发光颜色变化的指示灯卡片。
   - **执行器控制区**：`SWITCH`（开关）、`SLIDER`（带 min/max 范围与单位的滑动条，拖动结束发指令）、`TRIGGER`（点按瞬态触发）。
   - **显示器控制区**：仅当 JSON 含 `displays` 时自动渲染，内置工业液晶屏预览与文本下发框（`{"cmd":"DISP","id":"d1","text":"HELLO"}\n`）。
   - **可折叠【原始串口日志】**：支持查看带时间戳的 TX/RX/SYS 实时流并手动发送任意指令。

5. **内置虚拟硬件模拟器（无真机硬件即可验收）**
   - 首页右上角点击 **【虚拟硬件演示】**，内置 2 个完整虚拟节点：
     - **虚拟节点 1（STM32F103C8T6）**：DS18B20 温度、人体红外、板载 LED 开关、SG90 舵机。
     - **虚拟节点 2（STC89C52）**：物理按钮计数、水位检测、蜂鸣器、LCD1602 液晶屏。

---

## 真机运行与打包 APK 步骤

确保本机已安装 **Flutter SDK（推荐 3.22+）** 与 **Android SDK / JDK 17**。

```bash
# 1. 进入项目目录并拉取依赖
cd "c:\Users\lhf18\Desktop\硬件管理"
flutter pub get

# 2. 若需补全或刷新平台工具配置（不会覆盖已配置的 AndroidManifest 与源码）
flutter create . --platforms=android --org com.iotforge

# 3. 连接 Android 真机（开启 USB 调试）直接运行
flutter run

# 4. 编译生成可直接安装的 Release APK 包
flutter build apk --release
```

生成的安装包路径位于：
`build/app/outputs/flutter-apk/app-release.apk`

> **提示**：由于本开发环境中未安装 Flutter SDK，项目已预先补全完整的 `pubspec.yaml`、Gradle 8.5 + AGP 8.3.2 配置、`AndroidManifest.xml` 与全部 Dart 源码。首次在有 Flutter 环境的电脑执行 `flutter pub get` 后即可直接运行或编译 APK。

---

## 硬件端串口 JSON 协议速查

| 方向 | 场景 | JSON 报文（均以 `\n` 结尾） |
| :--- | :--- | :--- |
| App → 硬件 | 自动握手查询 | `{"cmd":"INFO"}\n` |
| 硬件 → App | 自描述档案响应 | `{"mcu":"STM32F103C8T6","sensors":[...],"actuators":[...],"displays":[...]}\n` |
| 硬件 → App | 传感器实时上报 | `{"s1":26.4,"s2":1,"s3":5}\n` |
| App → 硬件 | 执行器控制 | `{"cmd":"SET","id":"a1","val":1}\n` / `{"cmd":"SET","id":"a2","val":90}\n` |
| App → 硬件 | 显示屏内容推送 | `{"cmd":"DISP","id":"d1","text":"HELLO"}\n` |
