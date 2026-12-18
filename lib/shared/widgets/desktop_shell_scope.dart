import 'package:flutter/widgets.dart';

/// Indique aux écrans rendus à l'intérieur du shell Desktop ([HomeShellPage])
/// que le bandeau d'information réseau et les actions d'en-tête globales
/// (aide contextuelle, verrouillage, statut cloud) sont déjà portés par le shell.
class DesktopShellScope extends InheritedWidget {
  const DesktopShellScope({
    super.key,
    required this.isInsideShell,
    required super.child,
  });

  final bool isInsideShell;

  static bool isActive(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<DesktopShellScope>();
    return scope?.isInsideShell ?? false;
  }

  @override
  bool updateShouldNotify(DesktopShellScope oldWidget) =>
      isInsideShell != oldWidget.isInsideShell;
}
