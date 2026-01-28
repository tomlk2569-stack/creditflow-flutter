import 'package:flutter/material.dart';
import 'theme_controller.dart';

class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = ThemeScope.of(context);
    final isDark = theme.mode == ThemeMode.dark;

    return IconButton(
      tooltip: isDark ? 'Modo claro' : 'Modo oscuro',
      icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
      onPressed: theme.toggle,
    );
  }
}
