import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

// Quiet paper, living ink. Warm neutrals (Tailwind's stone) for every
// surface, and one accent: indigo, for things you can press and strokes you
// have earned. Amber only ever means "look at this" (May be incomplete, Needs
// screenshots) and is used small. Red is for something that can't go on or
// can't be undone. Each pair used for text is WCAG AA or better.

abstract final class Stone {
  static const s50 = Color(0xFFFAFAF9);
  static const s100 = Color(0xFFF5F5F4);
  static const s200 = Color(0xFFE7E5E4);
  static const s300 = Color(0xFFD6D3D1);
  static const s400 = Color(0xFFA8A29E);
  static const s500 = Color(0xFF78716C);
  static const s600 = Color(0xFF57534E);
  static const s700 = Color(0xFF44403C);
  static const s800 = Color(0xFF292524);
  static const s900 = Color(0xFF1C1917);
  static const s950 = Color(0xFF0C0A09);
}

abstract final class Indigo {
  static const i50 = Color(0xFFEEF2FF);
  static const i100 = Color(0xFFE0E7FF);
  static const i200 = Color(0xFFC7D2FE);
  static const i300 = Color(0xFFA5B4FC);
  static const i400 = Color(0xFF818CF8);
  static const i600 = Color(0xFF4F46E5);
  static const i700 = Color(0xFF4338CA);
  static const i800 = Color(0xFF3730A3);
  static const i900 = Color(0xFF312E81);
  static const i950 = Color(0xFF1E1B4B);
}

const lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Indigo.i600,
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Indigo.i50,
  onPrimaryContainer: Indigo.i700,
  secondary: Stone.s600,
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Stone.s200,
  onSecondaryContainer: Stone.s900,
  tertiary: Color(0xFFB45309), // amber-700
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFEF3C7), // amber-100
  onTertiaryContainer: Color(0xFF78350F), // amber-900
  error: Color(0xFFB91C1C), // red-700
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFEE2E2), // red-100
  onErrorContainer: Color(0xFF7F1D1D), // red-900
  surface: Stone.s50,
  onSurface: Stone.s900,
  onSurfaceVariant: Stone.s600,
  outline: Stone.s500,
  outlineVariant: Stone.s200,
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainer: Stone.s100,
  surfaceContainerHigh: Stone.s100,
  surfaceContainerHighest: Stone.s200,
  inverseSurface: Stone.s800,
  onInverseSurface: Stone.s100,
  inversePrimary: Indigo.i300,
  surfaceTint: Color(0x00000000),
);

const darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Indigo.i400,
  onPrimary: Indigo.i950,
  primaryContainer: Color(0xFF272554),
  onPrimaryContainer: Indigo.i200,
  secondary: Stone.s400,
  onSecondary: Stone.s900,
  secondaryContainer: Stone.s700,
  onSecondaryContainer: Stone.s100,
  tertiary: Color(0xFFFBBF24), // amber-400
  onTertiary: Color(0xFF451A03),
  tertiaryContainer: Color(0xFF451A03), // amber-950
  onTertiaryContainer: Color(0xFFFDE68A), // amber-200
  error: Color(0xFFFCA5A5), // red-300
  onError: Color(0xFF450A0A),
  errorContainer: Color(0xFF450A0A),
  onErrorContainer: Color(0xFFFECACA), // red-200
  surface: Stone.s950,
  onSurface: Stone.s100,
  onSurfaceVariant: Stone.s400,
  outline: Stone.s500,
  outlineVariant: Stone.s800,
  surfaceContainerLowest: Color(0xFF000000),
  surfaceContainerLow: Stone.s900,
  surfaceContainer: Stone.s900,
  surfaceContainerHigh: Stone.s800,
  surfaceContainerHighest: Stone.s700,
  inverseSurface: Stone.s100,
  onInverseSurface: Stone.s900,
  inversePrimary: Indigo.i600,
  surfaceTint: Color(0x00000000),
);

/// Colours and shadows that Material has no role for: `context.sfl.card`.
@immutable
class SflColors extends ThemeExtension<SflColors> {
  /// Cards, an answer, text fields, unchosen options.
  final Color card;

  /// Bottom sheets and dialogs.
  final Color sheet;

  /// The overflow menu.
  final Color menu;

  /// Tally strokes that aren't drawn yet, and skeleton bars.
  final Color tallyIdle;

  /// The dot on the Library tab.
  final Color needsDot;

  /// The two halves of a segmented switch: its track, and the chosen pill.
  final Color track;
  final Color trackChosen;

  /// Ink for illustrations: the stone line, and what it is drawn on.
  final Color ink;

  /// Under sheets, menus, messages and the hero card. Rows never have one.
  final List<BoxShadow> shadow;

  /// A softer one, under small floating things.
  final List<BoxShadow> lift;

  const SflColors({
    required this.card,
    required this.sheet,
    required this.menu,
    required this.tallyIdle,
    required this.needsDot,
    required this.track,
    required this.trackChosen,
    required this.ink,
    required this.shadow,
    required this.lift,
  });

  static const light = SflColors(
    card: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    menu: Color(0xFFFFFFFF),
    tallyIdle: Stone.s300,
    needsDot: Color(0xFFD97706), // amber-600
    track: Stone.s200,
    trackChosen: Color(0xFFFFFFFF),
    ink: Stone.s800,
    shadow: [
      BoxShadow(offset: Offset(0, 1), blurRadius: 2, color: Color(0x0A1C1917)),
      BoxShadow(
          offset: Offset(0, 14),
          blurRadius: 36,
          spreadRadius: -6,
          color: Color(0x244F46E5)),
      BoxShadow(
          offset: Offset(0, 6),
          blurRadius: 16,
          spreadRadius: -4,
          color: Color(0x141C1917)),
    ],
    lift: [
      BoxShadow(offset: Offset(0, 1), blurRadius: 2, color: Color(0x0F1C1917)),
      BoxShadow(
          offset: Offset(0, 4),
          blurRadius: 12,
          spreadRadius: -2,
          color: Color(0x141C1917)),
    ],
  );

  static const dark = SflColors(
    card: Stone.s900,
    sheet: Stone.s900,
    menu: Stone.s800,
    tallyIdle: Stone.s700,
    needsDot: Color(0xFFFBBF24),
    track: Stone.s900,
    trackChosen: Stone.s700,
    ink: Stone.s300,
    shadow: [
      BoxShadow(
          offset: Offset(0, 14),
          blurRadius: 36,
          spreadRadius: -6,
          color: Color(0x99000000)),
    ],
    lift: [
      BoxShadow(
          offset: Offset(0, 4),
          blurRadius: 12,
          spreadRadius: -2,
          color: Color(0x80000000)),
    ],
  );

  @override
  SflColors copyWith({
    Color? card,
    Color? sheet,
    Color? menu,
    Color? tallyIdle,
    Color? needsDot,
    Color? track,
    Color? trackChosen,
    Color? ink,
    List<BoxShadow>? shadow,
    List<BoxShadow>? lift,
  }) =>
      SflColors(
        card: card ?? this.card,
        sheet: sheet ?? this.sheet,
        menu: menu ?? this.menu,
        tallyIdle: tallyIdle ?? this.tallyIdle,
        needsDot: needsDot ?? this.needsDot,
        track: track ?? this.track,
        trackChosen: trackChosen ?? this.trackChosen,
        ink: ink ?? this.ink,
        shadow: shadow ?? this.shadow,
        lift: lift ?? this.lift,
      );

  @override
  SflColors lerp(SflColors? other, double t) => other == null
      ? this
      : SflColors(
          card: Color.lerp(card, other.card, t)!,
          sheet: Color.lerp(sheet, other.sheet, t)!,
          menu: Color.lerp(menu, other.menu, t)!,
          tallyIdle: Color.lerp(tallyIdle, other.tallyIdle, t)!,
          needsDot: Color.lerp(needsDot, other.needsDot, t)!,
          track: Color.lerp(track, other.track, t)!,
          trackChosen: Color.lerp(trackChosen, other.trackChosen, t)!,
          ink: Color.lerp(ink, other.ink, t)!,
          shadow: BoxShadow.lerpList(shadow, other.shadow, t)!,
          lift: BoxShadow.lerpList(lift, other.lift, t)!,
        );
}

extension SflTheme on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  SflColors get sfl => Theme.of(this).extension<SflColors>()!;
}

/// One radius family: cards 24 (20 for small ones), buttons and fields 16,
/// chips and tags fully round.
abstract final class Corners {
  static const card = 24.0;
  static const small = 20.0;
  static const button = 16.0;
  static const tile = 14.0;
}

// Type. Both files are variable fonts bundled with the app; Flutter sets their
// weight from FontWeight. Sizes follow the phone's text size setting.
const _heading = 'Schibsted Grotesk';
const _body = 'Atkinson Hyperlegible Next';

TextStyle _style(String family, double size, double line, FontWeight weight,
        [double tracking = 0]) =>
    TextStyle(
      fontFamily: family,
      fontSize: size,
      height: line / size,
      fontWeight: weight,
      letterSpacing: tracking,
      leadingDistribution: TextLeadingDistribution.even,
    );

/// Figures that all take the same width, for times, counts and dates.
extension Tabular on TextStyle {
  TextStyle get tnum =>
      copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

/// Three styles that TextTheme has no slot for.
abstract final class SflText {
  /// The gist on an open card, and a note's own words: a lead paragraph.
  static final gist = _style(_body, 19, 30, FontWeight.w400);

  /// A written answer in Search.
  static final answer = _style(_body, 17, 27, FontWeight.w400);

  /// Labels on chips.
  static final chip = _style(_body, 14, 20, FontWeight.w600);
}

// Display with tight tracking and real size contrast; body at 16 with a
// relaxed line. Supporting text is set apart by colour, not by going smaller.
final _text = TextTheme(
  displaySmall: _style(_heading, 32, 36, FontWeight.w700, -1.0),
  headlineMedium: _style(_heading, 28, 32, FontWeight.w700, -0.8),
  headlineSmall: _style(_heading, 24, 29, FontWeight.w700, -0.6),
  titleLarge: _style(_heading, 20, 25, FontWeight.w700, -0.4),
  titleMedium: _style(_heading, 17, 22, FontWeight.w600, -0.25),
  titleSmall: _style(_heading, 14, 20, FontWeight.w600, -0.1),
  bodyLarge: _style(_body, 16, 25, FontWeight.w400),
  bodyMedium: _style(_body, 15, 22, FontWeight.w400),
  bodySmall: _style(_body, 13, 18, FontWeight.w400),
  labelLarge: _style(_body, 15, 20, FontWeight.w600),
  labelMedium: _style(_body, 13, 16, FontWeight.w600),
  labelSmall: _style(_body, 12, 16, FontWeight.w600),
);

/// The app's light and dark themes, shared by the main app and the share
/// overlay. Wallpaper colours are deliberately not used.
ThemeData appTheme(Brightness b) {
  final light = b == Brightness.light;
  final c = light ? lightScheme : darkScheme;
  final x = light ? SflColors.light : SflColors.dark;
  final text = _text.apply(bodyColor: c.onSurface, displayColor: c.onSurface);
  RoundedRectangleBorder round(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(Corners.button),
      borderSide: BorderSide(color: color, width: width));
  final pressed = c.primary.withValues(alpha: light ? 0.08 : 0.12);

  return ThemeData(
    useMaterial3: true,
    colorScheme: c,
    scaffoldBackgroundColor: c.surface,
    fontFamily: _body,
    textTheme: text,
    extensions: [x],
    splashFactory: InkSparkle.splashFactory,
    splashColor: pressed,
    highlightColor: Colors.transparent,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SflPageTransitions(),
    }),
    appBarTheme: AppBarTheme(
      toolbarHeight: 56,
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: (light
              ? SystemUiOverlayStyle.dark
              : SystemUiOverlayStyle.light)
          .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 68,
      elevation: 0,
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.primaryContainer,
      indicatorShape: const StadiumBorder(),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected)
              ? c.primary
              : c.onSurfaceVariant)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) =>
          text.labelMedium!.copyWith(
              color: s.contains(WidgetState.selected)
                  ? c.onSurface
                  : c.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: round(Corners.button),
        textStyle: text.labelLarge,
        iconSize: 20,
        disabledBackgroundColor: c.surfaceContainerHighest,
        disabledForegroundColor: c.onSurfaceVariant,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: round(Corners.button),
        foregroundColor: c.onSurface,
        side: BorderSide(color: light ? Stone.s300 : Stone.s700),
        textStyle: text.labelLarge,
        iconSize: 20,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: round(Corners.button),
        foregroundColor: c.primary,
        textStyle: text.labelLarge,
        iconSize: 20,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.onSurfaceVariant,
      ),
    ),
    chipTheme: ChipThemeData(
      showCheckmark: false,
      backgroundColor: light ? Stone.s100 : Stone.s900,
      selectedColor: c.primary,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: SflText.chip.copyWith(
          color: WidgetStateColor.resolveWith((s) =>
              s.contains(WidgetState.selected) ? c.onPrimary : c.onSurface)),
      iconTheme: IconThemeData(size: 18, color: c.onSurfaceVariant),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: x.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15.5),
      border: field(light ? Stone.s300 : Stone.s700, 1),
      enabledBorder: field(light ? Stone.s300 : Stone.s700, 1),
      focusedBorder: field(c.primary, 2),
      errorBorder: field(c.error, 2),
      focusedErrorBorder: field(c.error, 2),
      hintStyle: text.bodyLarge!.copyWith(color: c.outline),
      helperStyle: text.bodySmall!.copyWith(color: c.onSurfaceVariant),
      errorStyle: text.bodySmall!.copyWith(color: c.error),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.inverseSurface,
      contentTextStyle: text.bodyMedium!.copyWith(color: c.onInverseSurface),
      actionTextColor: c.inversePrimary,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      elevation: 0,
      shape: round(Corners.button),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: x.sheet,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: light ? const Color(0x661C1917) : const Color(0x99000000),
      showDragHandle: true,
      dragHandleColor: light ? Stone.s300 : Stone.s700,
      dragHandleSize: const Size(36, 4),
      constraints: const BoxConstraints(maxWidth: 600),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: x.sheet,
      surfaceTintColor: Colors.transparent,
      shape: round(28),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyLarge!.copyWith(color: c.onSurfaceVariant),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: x.menu,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shadowColor: const Color(0x331C1917),
      shape: round(Corners.small),
      textStyle: text.bodyLarge,
    ),
    dividerTheme:
        DividerThemeData(color: c.outlineVariant, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      circularTrackColor: c.outlineVariant,
      linearTrackColor: Colors.transparent,
      strokeWidth: 3,
      strokeCap: StrokeCap.round,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: round(6),
      side: BorderSide(color: c.outline, width: 1.5),
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? Icon(Icons.check, size: 16, color: c.primary)
              : null),
    ),
  );
}
