import 'package:flutter/material.dart';

class ThemeService {
  ThemeService._internal();
  static final ThemeService instance = ThemeService._internal();

  final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(ThemeMode.light);

  bool get isDark => mode.value == ThemeMode.dark;

  void toggle() {
    mode.value = isDark ? ThemeMode.light : ThemeMode.dark;
  }
}
