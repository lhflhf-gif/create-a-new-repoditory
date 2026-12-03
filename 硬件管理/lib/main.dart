import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/device_hub_screen.dart';
import 'services/hardware_hub_controller.dart';
import 'theme/industrial_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 深色工业状态栏与导航栏沉浸式样式
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: IndustrialColors.bgCanvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final hubController = HardwareHubController();
  await hubController.init();

  runApp(IoTForgeApp(controller: hubController));
}

class IoTForgeApp extends StatefulWidget {
  final HardwareHubController controller;

  const IoTForgeApp({super.key, required this.controller});

  @override
  State<IoTForgeApp> createState() => _IoTForgeAppState();
}

class _IoTForgeAppState extends State<IoTForgeApp> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IoT Forge 硬件智联',
      debugShowCheckedModeBanner: false,
      theme: IndustrialTheme.darkTheme,
      home: DeviceHubScreen(controller: widget.controller),
    );
  }
}
