import '../../app/theme/device_style_guide.dart';
import 'screen_type.dart';

abstract final class Breakpoints {
  static const smallPhoneMax = DeviceStyleGuide.smallPhoneMax;
  static const compactMax = DeviceStyleGuide.phoneMax;
  static const smallTabletMax = DeviceStyleGuide.smallTabletMax;
  static const mediumMax = DeviceStyleGuide.mediumTabletMax;
  static const largeTabletMax = DeviceStyleGuide.largeTabletMax;
  static const tabletExpandedSidebarMin = DeviceStyleGuide.expandedSidebarMin;

  static const contentMaxCompact = double.infinity;
  static const contentMaxMedium = 720.0;
  static const contentMaxExpanded = double.infinity;

  static const formMaxWidth = 560.0;
  static const pinPadMaxWidth = 420.0;
  static const authMaxWidth = 480.0;

  /// Largeur à partir de laquelle on bascule en ergonomie desktop
  /// (dialogues centrés au lieu de bottom sheets, etc.).
  static const desktopMin = 840.0;

  /// Seuil à partir de la limite du mobile pour afficher les tableaux de données
  /// (DataTable) avec défilement horizontal fluide et colonnes ergonomiques (>= 600px).
  static const dataTableMin = 600.0;

  static bool isDesktopWidth(double width) => width >= desktopMin;

  /// Indique si la largeur d'écran permet d'afficher une DataTable moderne (hors mobile compact).
  static bool useDataTable(double width) => width >= dataTableMin;

  static DeviceSizeClass deviceClassOf(double width) =>
      DeviceStyleGuide.classify(width);

  static double horizontalPaddingForWidth(double width) =>
      DeviceStyleGuide.forWidth(width).horizontalPadding;

  static double gridGutterForWidth(double width) =>
      DeviceStyleGuide.forWidth(width).gridGutter;

  static double formWidthForWidth(double width) =>
      DeviceStyleGuide.forWidth(width).formMaxWidth;

  static ScreenType screenTypeOf(double width) {
    if (width <= compactMax) return ScreenType.compact;
    if (width <= mediumMax) return ScreenType.medium;
    return ScreenType.expanded;
  }

  static double contentMaxWidth(ScreenType type) {
    return switch (type) {
      ScreenType.compact => contentMaxCompact,
      ScreenType.medium => contentMaxMedium,
      ScreenType.expanded => contentMaxExpanded,
    };
  }

  static double horizontalPadding(ScreenType type) {
    return switch (type) {
      ScreenType.compact => 16,
      ScreenType.medium => 24,
      ScreenType.expanded => 32,
    };
  }

  static int gridColumns(
    ScreenType type, {
    int compact = 1,
    int medium = 2,
    int expanded = 3,
  }) {
    return switch (type) {
      ScreenType.compact => compact,
      ScreenType.medium => medium,
      ScreenType.expanded => expanded,
    };
  }

  static int kpiGridColumns(ScreenType type) {
    return switch (type) {
      ScreenType.compact => 2,
      ScreenType.medium => 3,
      ScreenType.expanded => 4,
    };
  }

  /// Hauteur minimale d'une tuile KPI pour éviter les débordements verticaux.
  static double kpiTileHeight(
    ScreenType type, {
    bool withSubtitle = false,
  }) {
    final base = switch (type) {
      ScreenType.compact => 136.0,
      ScreenType.medium => 128.0,
      ScreenType.expanded => 120.0,
    };
    return withSubtitle ? base + 44 : base;
  }

  static bool useNavigationRail(ScreenType type) => type != ScreenType.compact;

  static double navigationRailWidth(ScreenType type) {
    return type == ScreenType.expanded ? 88 : 72;
  }
}
