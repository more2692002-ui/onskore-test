
import 'package:flutter/material.dart';

class AppearanceScope extends InheritedWidget {
  const AppearanceScope({
    super.key, required this.mode, required this.select, required super.child,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> select;

  static AppearanceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>();

  @override
  bool updateShouldNotify(AppearanceScope oldWidget) => mode != oldWidget.mode;
}

