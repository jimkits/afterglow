import 'package:flutter/material.dart';

import 'govee_ble.dart';
import 'home_page.dart';
import 'light_controller.dart';

void main() => runApp(AfterglowApp(controller: LightController(GoveeBle())));

class AfterglowApp extends StatelessWidget {
  const AfterglowApp({super.key, required this.controller});

  final LightController controller;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Afterglow',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C7BFF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF0E0F14),
    ),
    home: HomePage(controller: controller),
  );
}
