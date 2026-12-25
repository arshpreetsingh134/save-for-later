import 'package:material_ui/material_ui.dart';

// Colours: ballpoint blue on cool paper. Blue is for things you can press and
// strokes you have earned. Yellow (tertiaryContainer) only ever means "look at
// this": May be incomplete, Needs screenshots. Red is for something that can't
// go on or can't be undone.

const lightScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2540C4),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFDEE3FF),
  onPrimaryContainer: Color(0xFF0B1B6B),
  secondary: Color(0xFF4A5268),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE1E5F3),
  onSecondaryContainer: Color(0xFF1B2236),
  tertiary: Color(0xFF6A5400),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFE27A),
  onTertiaryContainer: Color(0xFF2B2200),
  error: Color(0xFFB3261E),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFBE2DF),
  onErrorContainer: Color(0xFF5B120D),
  surface: Color(0xFFF5F6FA),
  onSurface: Color(0xFF161A26),
  onSurfaceVariant: Color(0xFF4D5468),
  outline: Color(0xFF747B91),
  outlineVariant: Color(0xFFD3D8E5),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFAFBFE),
  surfaceContainer: Color(0xFFECEEF6),
  surfaceContainerHigh: Color(0xFFE5E8F2),
  surfaceContainerHighest: Color(0xFFDDE1ED),
  inverseSurface: Color(0xFF242938),
  onInverseSurface: Color(0xFFF1F3FA),
  inversePrimary: Color(0xFFBAC4FF),
  surfaceTint: Color(0x00000000),
);

const darkScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFBAC4FF),
  onPrimary: Color(0xFF0C1C78),
  primaryContainer: Color(0xFF2A3D9E),
  onPrimaryContainer: Color(0xFFE1E5FF),
  secondary: Color(0xFFC1C7DB),
  onSecondary: Color(0xFF2A3042),
  secondaryContainer: Color(0xFF343B51),
  onSecondaryContainer: Color(0xFFE0E4F3),
  tertiary: Color(0xFFF0CE52),
  onTertiary: Color(0xFF382D00),
  tertiaryContainer: Color(0xFF4B3E08),
  onTertiaryContainer: Color(0xFFFFE79A),
  error: Color(0xFFFFB4AB),
  onError: Color(0xFF690005),
  errorContainer: Color(0xFF5C1813),
  onErrorContainer: Color(0xFFFFDAD5),
  surface: Color(0xFF10131C),
  onSurface: Color(0xFFE6E9F3),
  onSurfaceVariant: Color(0xFFB3B9CC),
  outline: Color(0xFF868DA3),
  outlineVariant: Color(0xFF333A4D),
  surfaceContainerLowest: Color(0xFF0B0E15),
  surfaceContainerLow: Color(0xFF181C28),
  surfaceContainer: Color(0xFF1C212E),
  surfaceContainerHigh: Color(0xFF252B3A),
  surfaceContainerHighest: Color(0xFF2F3647),
  inverseSurface: Color(0xFFE6E9F3),
  onInverseSurface: Color(0xFF242938),
  inversePrimary: Color(0xFF2540C4),
  surfaceTint: Color(0x00000000),
);

/// Colours and shadows that Material has no role for: `context.sfl.card`.
@immutable
class SflColors extends ThemeExtension<SflColors> {
  /// The next card on Today, an answer, text fields, unchosen options.
  final Color card;

  /// Bottom sheets and dialogs.
  final Color sheet;

  /// The overflow menu.
  final Color menu;

  /// Tally strokes that aren't drawn yet.
  final Color tallyIdle;

  /// The dot on the Library tab.
  final Color needsDot;

  /// The two halves of a segmented switch: its track, and the chosen pill.
  final Color track;
  final Color trackChosen;

  /// Under sheets, menus and messages. Cards never have a shadow.
  final List<BoxShadow> shadow;

  const SflColors({
    required this.card,
    required this.sheet,
    required this.menu,
    required this.tallyIdle,
    required this.needsDot,
    required this.track,
    required this.trackChosen,
    required this.shadow,
  });

  static const light = SflColors(
    card: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    menu: Color(0xFFFFFFFF),
    tallyIdle: Color(0xFFC5CBDC),
    needsDot: Color(0xFFD99E00),
    track: Color(0xFFE5E8F2),
    trackChosen: Color(0xFFFFFFFF),
    shadow: [
      BoxShadow(offset: Offset(0, 6), blurRadius: 24, color: Color(0x2E141A32)),
    ],
  );

  static const dark = SflColors(
    card: Color(0xFF181C28),
    sheet: Color(0xFF1C212E),
    menu: Color(0xFF252B3A),
    tallyIdle: Color(0xFF434B62),
    needsDot: Color(0xFFF0CE52),
    track: Color(0xFF1C212E),
    trackChosen: Color(0xFF343B51),
    shadow: [
      BoxShadow(offset: Offset(0, 6), blurRadius: 24, color: Color(0x80000000)),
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
    List<BoxShadow>? shadow,
  }) =>
      SflColors(
        card: card ?? this.card,
        sheet: sheet ?? this.sheet,
        menu: menu ?? this.menu,
        tallyIdle: tallyIdle ?? this.tallyIdle,
        needsDot: needsDot ?? this.needsDot,
        track: track ?? this.track,
        trackChosen: trackChosen ?? this.trackChosen,
        shadow: shadow ?? this.shadow,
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
          shadow: BoxShadow.lerpList(shadow, other.shadow, t)!,
        );
}

extension SflTheme on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  SflColors get sfl => Theme.of(this).extension<SflColors>()!;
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

/// Three styles that TextTheme has no slot for.
abstract final class SflText {
  /// The gist on an open card, and a note's own words.
  static final gist = _style(_body, 19, 28, FontWeight.w400);

  /// A written answer in Search.
  static final answer = _style(_body, 18, 29, FontWeight.w400);

  /// Labels on chips.
  static final chip = _style(_body, 14, 20, FontWeight.w600);
}

final _text = TextTheme(
  displaySmall: _style(_heading, 34, 40, FontWeight.w700, -0.6),
  headlineMedium: _style(_heading, 28, 34, FontWeight.w700, -0.4),
  headlineSmall: _style(_heading, 25, 31, FontWeight.w700, -0.3),
  titleLarge: _style(_heading, 21, 27, FontWeight.w700, -0.2),
  titleMedium: _style(_heading, 17, 22, FontWeight.w600, -0.1),
  titleSmall: _style(_heading, 15, 20, FontWeight.w700),
  bodyLarge: _style(_body, 17, 25, FontWeight.w400),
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
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width));

  return ThemeData(
    useMaterial3: true,
    colorScheme: c,
    scaffoldBackgroundColor: c.surface,
    fontFamily: _body,
    textTheme: text,
    extensions: [x],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      toolbarHeight: 56,
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 80,
      elevation: 0,
      backgroundColor: c.surfaceContainer,
      surfaceTintColor: Colors.transparent,
      indicatorColor: c.secondaryContainer,
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 24,
          color: s.contains(WidgetState.selected)
              ? c.onSecondaryContainer
              : c.onSurfaceVariant)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) =>
          text.labelMedium!.copyWith(
              color: s.contains(WidgetState.selected)
                  ? c.onSurface
                  : c.onSurfaceVariant)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: text.labelLarge,
        iconSize: 20,
        disabledBackgroundColor: c.surfaceContainerHighest,
        disabledForegroundColor: light ? const Color(0xFF565D71) : c.onSurfaceVariant,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        foregroundColor: c.onSurface,
        side: BorderSide(color: c.outline),
        textStyle: text.labelLarge,
        iconSize: 20,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 12),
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
      backgroundColor: Colors.transparent,
      selectedColor: c.primaryContainer,
      side: WidgetStateBorderSide.resolveWith((s) => BorderSide(
          color: s.contains(WidgetState.selected)
              ? Colors.transparent
              : c.outlineVariant)),
      shape: round(10),
      labelStyle: SflText.chip.copyWith(
          color: WidgetStateColor.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? c.onPrimaryContainer
                  : c.onSurface)),
      iconTheme: IconThemeData(size: 18, color: c.onSurface),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: x.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15.5),
      border: field(c.outline, 1),
      enabledBorder: field(c.outline, 1),
      focusedBorder: field(c.primary, 2),
      errorBorder: field(c.error, 2),
      focusedErrorBorder: field(c.error, 2),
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
      insetPadding: const EdgeInsets.all(12),
      shape: round(14),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: x.sheet,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: light ? const Color(0x730A0D18) : const Color(0x99000000),
      showDragHandle: true,
      dragHandleColor: c.outline,
      dragHandleSize: const Size(32, 4),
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
      shape: round(16),
      textStyle: text.bodyLarge,
    ),
    dividerTheme:
        DividerThemeData(color: c.outlineVariant, thickness: 1, space: 1),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.primary,
      circularTrackColor: c.outlineVariant,
      strokeWidth: 3,
      strokeCap: StrokeCap.round,
    ),
    switchTheme: SwitchThemeData(
      thumbIcon: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? Icon(Icons.check, size: 16, color: c.primary)
              : null),
    ),
  );
}
