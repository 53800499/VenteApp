import 'package:flutter/material.dart';

import '../../core/responsive/screen_type.dart';
import 'app_tokens.dart';

/// Classification multi-appareils d'ARIKE, du petit smartphone jusqu'au PC Windows
/// en passant par toutes les tailles de tablettes (7", 8–10", 10–13").
enum DeviceSizeClass {
  /// Smartphones compacts (< 360 dp, ex. 320–359 dp).
  smallPhone,

  /// Smartphones standards (360–599 dp).
  phone,

  /// Petites tablettes 7" portrait / téléphones pliables ouverts (600–719 dp).
  smallTablet,

  /// Tablettes 8"–10" portrait (720–839 dp).
  mediumTablet,

  /// Grandes tablettes 10"–13" paysage ou grand portrait (840–1199 dp).
  largeTablet,

  /// Écrans Windows Desktop et moniteurs larges (>= 1200 dp).
  desktop,
}

extension DeviceSizeClassX on DeviceSizeClass {
  bool get isPhone =>
      this == DeviceSizeClass.smallPhone || this == DeviceSizeClass.phone;

  bool get isTablet =>
      this == DeviceSizeClass.smallTablet ||
      this == DeviceSizeClass.mediumTablet ||
      this == DeviceSizeClass.largeTablet;

  bool get isDesktop => this == DeviceSizeClass.desktop;

  /// Vrai pour tous les appareils principalement tactiles (téléphones & tablettes).
  bool get isTouchFirst => !isDesktop;

  String get label => switch (this) {
        DeviceSizeClass.smallPhone => 'Petit téléphone (< 360 dp)',
        DeviceSizeClass.phone => 'Téléphone standard (360–599 dp)',
        DeviceSizeClass.smallTablet => 'Petite tablette 7" (600–719 dp)',
        DeviceSizeClass.mediumTablet => 'Tablette 8–10" (720–839 dp)',
        DeviceSizeClass.largeTablet => 'Grande tablette 10–13" (840–1199 dp)',
        DeviceSizeClass.desktop => 'Desktop Windows (>= 1200 dp)',
      };
}

/// Spécification ergonomique et visuelle complète pour un format d'écran donné.
@immutable
class DeviceStyleSpec {
  const DeviceStyleSpec({
    required this.deviceClass,
    required this.screenType,
    required this.horizontalPadding,
    required this.verticalPadding,
    required this.gridGutter,
    required this.sectionSpacing,
    required this.gridColumns,
    required this.kpiColumns,
    required this.kpiBaseHeight,
    required this.controlHeight,
    required this.minTouchTarget,
    required this.formMaxWidth,
    required this.readableMaxWidth,
    required this.modalMaxWidth,
    required this.useNavigationRail,
    required this.autoCollapseSidebar,
    required this.useDesktopDialog,
    required this.useDataTable,
    required this.cardRadius,
    required this.controlRadius,
    required this.bodyFontScale,
    required this.displayFontScale,
    required this.iconSize,
  });

  final DeviceSizeClass deviceClass;
  final ScreenType screenType;

  /// Marge horizontale externe des écrans.
  final double horizontalPadding;

  /// Marge verticale externe des écrans.
  final double verticalPadding;

  /// Gouttière entre cartes / tuiles d'une grille.
  final double gridGutter;

  /// Espacement vertical entre sections métier.
  final double sectionSpacing;

  /// Nombre de colonnes par défaut pour les grilles de contenu.
  final int gridColumns;

  /// Nombre de colonnes pour les grilles KPI.
  final int kpiColumns;

  /// Hauteur de base d'une tuile KPI (hors sous-titre).
  final double kpiBaseHeight;

  /// Hauteur recommandée des champs et boutons principaux.
  final double controlHeight;

  /// Cible tactile minimale recommandée (48 dp sur tactile, 40 dp desktop).
  final double minTouchTarget;

  /// Largeur maximale ergonomique d'un formulaire.
  final double formMaxWidth;

  /// Largeur maximale ergonomique d'un écran de lecture (rapports, aide, paramètres).
  final double readableMaxWidth;

  /// Largeur maximale des modales / dialogues adaptatifs.
  final double modalMaxWidth;

  /// Indique si le shell utilise une barre latérale / rail plutôt qu'une barre basse.
  final bool useNavigationRail;

  /// Indique si la barre latérale doit démarrer repliée (74 dp) pour préserver l'espace utile.
  final bool autoCollapseSidebar;

  /// Indique si les modales doivent s'afficher en dialogue centré plutôt qu'en bottom sheet.
  final bool useDesktopDialog;

  /// Indique si la largeur autorise un tableau DataTable.
  final bool useDataTable;

  /// Rayon d'arrondi des cartes.
  final double cardRadius;

  /// Rayon d'arrondi des boutons et champs de saisie.
  final double controlRadius;

  /// Facteur d'échelle recommandé pour les textes courants.
  final double bodyFontScale;

  /// Facteur d'échelle recommandé pour les titres / montants KPI.
  final double displayFontScale;

  /// Taille standard des icônes d'action.
  final double iconSize;

  EdgeInsets get pagePadding => EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: verticalPadding,
      );

  double kpiTileHeight({bool withSubtitle = false}) =>
      withSubtitle ? kpiBaseHeight + 44.0 : kpiBaseHeight;
}

/// Guide de style centralisé ARIKE pour chaque format d'appareil, du petit
/// smartphone jusqu'aux tablettes de toutes tailles et au Desktop Windows.
abstract final class DeviceStyleGuide {
  static const double smallPhoneMax = 359.0;
  static const double phoneMax = 599.0;
  static const double smallTabletMax = 719.0;
  static const double mediumTabletMax = 839.0;
  static const double largeTabletMax = 1199.0;
  static const double expandedSidebarMin = 1024.0;
  static const double contentDataTableMin = 560.0;

  static const smallPhoneSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.smallPhone,
    screenType: ScreenType.compact,
    horizontalPadding: 12.0,
    verticalPadding: 12.0,
    gridGutter: 8.0,
    sectionSpacing: 12.0,
    gridColumns: 1,
    kpiColumns: 2,
    kpiBaseHeight: 128.0,
    controlHeight: 48.0,
    minTouchTarget: 48.0,
    formMaxWidth: double.infinity,
    readableMaxWidth: double.infinity,
    modalMaxWidth: double.infinity,
    useNavigationRail: false,
    autoCollapseSidebar: false,
    useDesktopDialog: false,
    useDataTable: false,
    cardRadius: AppRadius.sm,
    controlRadius: 10.0,
    bodyFontScale: 0.95,
    displayFontScale: 0.90,
    iconSize: 20.0,
  );

  static const phoneSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.phone,
    screenType: ScreenType.compact,
    horizontalPadding: AppSpacing.md,
    verticalPadding: AppSpacing.md,
    gridGutter: 12.0,
    sectionSpacing: AppSpacing.md,
    gridColumns: 1,
    kpiColumns: 2,
    kpiBaseHeight: 136.0,
    controlHeight: AppSizes.controlHeight,
    minTouchTarget: 48.0,
    formMaxWidth: double.infinity,
    readableMaxWidth: double.infinity,
    modalMaxWidth: double.infinity,
    useNavigationRail: false,
    autoCollapseSidebar: false,
    useDesktopDialog: false,
    useDataTable: false,
    cardRadius: AppRadius.md,
    controlRadius: AppRadius.sm,
    bodyFontScale: 1.0,
    displayFontScale: 1.0,
    iconSize: AppSizes.iconMd,
  );

  static const smallTabletSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.smallTablet,
    screenType: ScreenType.medium,
    horizontalPadding: 20.0,
    verticalPadding: AppSpacing.md,
    gridGutter: 14.0,
    sectionSpacing: AppSpacing.md,
    gridColumns: 2,
    kpiColumns: 2,
    kpiBaseHeight: 132.0,
    controlHeight: 50.0,
    minTouchTarget: 48.0,
    formMaxWidth: 540.0,
    readableMaxWidth: 680.0,
    modalMaxWidth: 520.0,
    useNavigationRail: true,
    autoCollapseSidebar: true,
    useDesktopDialog: false,
    useDataTable: true,
    cardRadius: AppRadius.md,
    controlRadius: AppRadius.sm,
    bodyFontScale: 1.0,
    displayFontScale: 1.04,
    iconSize: AppSizes.iconMd,
  );

  static const mediumTabletSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.mediumTablet,
    screenType: ScreenType.medium,
    horizontalPadding: AppSpacing.lg,
    verticalPadding: 20.0,
    gridGutter: AppSpacing.md,
    sectionSpacing: 20.0,
    gridColumns: 2,
    kpiColumns: 3,
    kpiBaseHeight: 128.0,
    controlHeight: 50.0,
    minTouchTarget: 48.0,
    formMaxWidth: 560.0,
    readableMaxWidth: 760.0,
    modalMaxWidth: 540.0,
    useNavigationRail: true,
    autoCollapseSidebar: true,
    useDesktopDialog: false,
    useDataTable: true,
    cardRadius: AppRadius.md,
    controlRadius: AppRadius.sm,
    bodyFontScale: 1.0,
    displayFontScale: 1.06,
    iconSize: AppSizes.iconMd,
  );

  static const largeTabletSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.largeTablet,
    screenType: ScreenType.expanded,
    horizontalPadding: AppSpacing.lg,
    verticalPadding: 20.0,
    gridGutter: AppSpacing.md,
    sectionSpacing: AppSpacing.lg,
    gridColumns: 3,
    kpiColumns: 3,
    kpiBaseHeight: 124.0,
    controlHeight: 48.0,
    minTouchTarget: 44.0,
    formMaxWidth: 600.0,
    readableMaxWidth: 960.0,
    modalMaxWidth: 580.0,
    useNavigationRail: true,
    autoCollapseSidebar: true,
    useDesktopDialog: true,
    useDataTable: true,
    cardRadius: AppRadius.md,
    controlRadius: AppRadius.sm,
    bodyFontScale: 1.02,
    displayFontScale: 1.10,
    iconSize: AppSizes.iconMd,
  );

  static const desktopSpec = DeviceStyleSpec(
    deviceClass: DeviceSizeClass.desktop,
    screenType: ScreenType.expanded,
    horizontalPadding: AppSpacing.xl,
    verticalPadding: AppSpacing.lg,
    gridGutter: 20.0,
    sectionSpacing: AppSpacing.lg,
    gridColumns: 4,
    kpiColumns: 4,
    kpiBaseHeight: 120.0,
    controlHeight: 48.0,
    minTouchTarget: 40.0,
    formMaxWidth: 600.0,
    readableMaxWidth: 1080.0,
    modalMaxWidth: 620.0,
    useNavigationRail: true,
    autoCollapseSidebar: false,
    useDesktopDialog: true,
    useDataTable: true,
    cardRadius: AppRadius.md,
    controlRadius: AppRadius.sm,
    bodyFontScale: 1.0,
    displayFontScale: 1.12,
    iconSize: 20.0,
  );

  static DeviceSizeClass classify(double width) {
    if (width <= smallPhoneMax) return DeviceSizeClass.smallPhone;
    if (width <= phoneMax) return DeviceSizeClass.phone;
    if (width <= smallTabletMax) return DeviceSizeClass.smallTablet;
    if (width <= mediumTabletMax) return DeviceSizeClass.mediumTablet;
    if (width <= largeTabletMax) return DeviceSizeClass.largeTablet;
    return DeviceSizeClass.desktop;
  }

  static DeviceStyleSpec forWidth(double width) {
    return switch (classify(width)) {
      DeviceSizeClass.smallPhone => smallPhoneSpec,
      DeviceSizeClass.phone => phoneSpec,
      DeviceSizeClass.smallTablet => smallTabletSpec,
      DeviceSizeClass.mediumTablet => mediumTabletSpec,
      DeviceSizeClass.largeTablet => largeTabletSpec,
      DeviceSizeClass.desktop => desktopSpec,
    };
  }

  static DeviceStyleSpec of(BuildContext context) {
    return forWidth(MediaQuery.sizeOf(context).width);
  }

  /// Indique si la sidebar doit démarrer réduite selon la largeur de fenêtre.
  static bool shouldAutoCollapseSidebar(double windowWidth) =>
      windowWidth >= 600.0 && windowWidth < expandedSidebarMin;

  /// Indique si une zone de contenu dispose d'assez de largeur pour une DataTable.
  static bool shouldUseDataTable(double availableWidth) =>
      availableWidth >= contentDataTableMin;
}

extension DeviceStyleBuildContextX on BuildContext {
  DeviceStyleSpec get deviceStyle => DeviceStyleGuide.of(this);
  DeviceSizeClass get deviceClass => deviceStyle.deviceClass;
}
