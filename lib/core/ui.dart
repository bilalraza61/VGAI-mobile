import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------- theme --

/// The colours of one appearance. [VG] serves whichever one is active.
@immutable
class VGPalette {
  const VGPalette({
    required this.brightness,
    required this.background,
    required this.sidebar,
    required this.card,
    required this.popover,
    required this.muted,
    required this.secondary,
    required this.accent,
    required this.foreground,
    required this.mutedForeground,
    required this.sidebarForeground,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.red,
    required this.onRed,
    required this.amber,
    required this.yellow,
    required this.green,
    required this.purple,
    required this.alarmInk,
    required this.glow,
    required this.barBorder,
    required this.inputFill,
    required this.chip,
    required this.chipLabel,
    this.controlBorder,
  });

  final Brightness brightness;

  // Cool, calm world.
  final Color background; // app canvas
  final Color sidebar; // nav bar, sticky headers
  final Color card; // panels, rows
  final Color popover; // sheets, dialogs, menus
  final Color muted; // tracks, placeholders
  final Color secondary; // borders, dividers
  final Color accent; // pressed / selected surfaces
  final Color foreground; // main text
  final Color mutedForeground; // secondary text
  final Color sidebarForeground;
  final Color primary; // signal blue: links, focus, calm state
  final Color onPrimary; // text and icons on primary fills
  final Color primaryContainer;

  // Warm alarms and the all-clear.
  final Color red; // critical, active, offline
  final Color onRed; // text on red fills, such as error snack bars
  final Color amber; // high, acknowledged
  final Color yellow; // medium
  final Color green; // low, resolved, online
  final Color purple; // fall boxes

  // One-off surfaces.
  final Color alarmInk; // Home headline over the red alarm glow
  final Color glow; // sign-in backdrop
  final Color barBorder; // top edge of the bottom bars
  final Color inputFill;
  final Color chip; // unselected filter chips
  final Color chipLabel;
  final Color? controlBorder; // outline of inputs and chips, if any

  /// "Night watch", the main look. Everything calm is cool midnight blue;
  /// everything that needs a person is warm (red, orange). The temperature
  /// of a screen tells you its state before you read a word.
  static const dark = VGPalette(
    brightness: Brightness.dark,
    background: Color(0xFF0C1625), // midnight
    sidebar: Color(0xFF0F1B2D),
    card: Color(0xFF13223A), // deck
    popover: Color(0xFF1A2B47),
    muted: Color(0xFF1C2E4A),
    secondary: Color(0xFF243957), // rails
    accent: Color(0xFF2C4468),
    foreground: Color(0xFFE9EFF7), // frost
    mutedForeground: Color(0xFF8DA2BE), // haze
    sidebarForeground: Color(0xFFB4C3D8),
    primary: Color(0xFF7DB9FF),
    onPrimary: Color(0xFF0C1625),
    primaryContainer: Color(0xFF1D3A63),
    red: Color(0xFFFF5D5D),
    onRed: Color(0xFFE9EFF7),
    amber: Color(0xFFFF9F45),
    yellow: Color(0xFFF2C94C),
    green: Color(0xFF3DD68C),
    purple: Color(0xFFB69CFF),
    alarmInk: Color(0xFFFFE3E0),
    glow: Color(0xFF163256), // like a lit monitor in a dark room
    barBorder: Color(0xFF13223A),
    inputFill: Color(0xFF1C2E4A),
    chip: Color(0xFF1C2E4A),
    chipLabel: Colors.white,
  );

  /// "Day shift": the same layout on cool paper white, for daylight and
  /// bright rooms. Alarm colours are deeper so text on white, and on their
  /// own tinted pills, keeps at least 4.5:1 contrast.
  static const light = VGPalette(
    brightness: Brightness.light,
    background: Color(0xFFEEF2F7),
    sidebar: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    popover: Color(0xFFFFFFFF),
    muted: Color(0xFFE6ECF3),
    secondary: Color(0xFFD5DEE9),
    accent: Color(0xFFC9D6E6),
    foreground: Color(0xFF0E1A2B),
    mutedForeground: Color(0xFF56677F),
    sidebarForeground: Color(0xFF34445A),
    primary: Color(0xFF1763CA),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFDCE7F8),
    red: Color(0xFFC41220),
    onRed: Color(0xFFFFFFFF),
    amber: Color(0xFFAB4800),
    yellow: Color(0xFF8B5C00),
    green: Color(0xFF05743F),
    purple: Color(0xFF6E4AD6),
    alarmInk: Color(0xFF9B1C1C),
    glow: Color(0xFFD6E4F7),
    barBorder: Color(0xFFD5DEE9),
    inputFill: Color(0xFFFFFFFF),
    chip: Color(0xFFFFFFFF),
    chipLabel: Color(0xFF0E1A2B),
    controlBorder: Color(0xFFD5DEE9),
  );
}

/// Colours of the active appearance, plus radii and fonts.
///
/// Colours change when the user switches appearance in Settings, and the app
/// then rebuilds every widget (see `VisionGuardApp`). Read them while
/// building or painting; don't keep them in fields or constants.
abstract final class VG {
  static VGPalette _palette = VGPalette.dark;
  static VGPalette get palette => _palette;
  static bool get isLight => _palette.brightness == Brightness.light;
  static void usePalette(VGPalette palette) => _palette = palette;

  static Color get background => _palette.background;
  static Color get sidebar => _palette.sidebar;
  static Color get card => _palette.card;
  static Color get popover => _palette.popover;
  static Color get muted => _palette.muted;
  static Color get secondary => _palette.secondary;
  static Color get accent => _palette.accent;
  static Color get foreground => _palette.foreground;
  static Color get mutedForeground => _palette.mutedForeground;
  static Color get sidebarForeground => _palette.sidebarForeground;
  static Color get primary => _palette.primary;
  static Color get onPrimary => _palette.onPrimary;

  static Color get red => _palette.red;
  static Color get onRed => _palette.onRed;
  static Color get amber => _palette.amber;
  static Color get yellow => _palette.yellow;
  static Color get green => _palette.green;
  static Color get purple => _palette.purple;
  static Color get blue => _palette.primary;

  static Color get alarmInk => _palette.alarmInk;
  static Color get glow => _palette.glow;
  static Color get barBorder => _palette.barBorder;

  /// Camera frames stay dark in both appearances, like a monitor, so text
  /// and boxes drawn over footage keep the dark palette.
  static const monitor = VGPalette.dark;

  /// Radius by hierarchy: the big status panel, grouped panels, camera
  /// frames and controls. Pills are fully round.
  static const radiusHero = 26.0;
  static const radius = 16.0;
  static const radiusFrame = 10.0;

  static const display = 'BarlowSemiCondensed';
  static const body = 'Barlow';
}

/// Type scale (roughly 1.25 steps from 15 px body). Headlines and figures use
/// the semi-condensed cut, so big numbers stay compact; tabular figures keep
/// times and counts from jittering as they change.
abstract final class VGText {
  static const _tab = [FontFeature.tabularFigures()];
  static TextStyle get hero => TextStyle(
    fontFamily: VG.display,
    fontSize: 40,
    height: 1.02,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    color: VG.foreground,
    fontFeatures: _tab,
  );
  static TextStyle get title => TextStyle(
    fontFamily: VG.display,
    fontSize: 26,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: VG.foreground,
  );
  static TextStyle get section =>
      TextStyle(fontFamily: VG.display, fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, color: VG.foreground);
  static TextStyle get figure => TextStyle(
    fontFamily: VG.display,
    fontSize: 30,
    height: 1,
    fontWeight: FontWeight.w600,
    color: VG.foreground,
    fontFeatures: _tab,
  );
  static TextStyle get rowTitle => TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: VG.foreground);
  static TextStyle get meta => TextStyle(fontSize: 13, color: VG.mutedForeground, fontFeatures: _tab);
  static TextStyle get small => TextStyle(fontSize: 12, color: VG.mutedForeground, fontFeatures: _tab);

  /// On-screen-display text burnt over footage, as on a CCTV monitor.
  static const osd = TextStyle(
    fontFamily: VG.display,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    fontFeatures: _tab,
    shadows: [Shadow(color: Color(0xCC000000), blurRadius: 4)],
  );
}

/// Fill of a selected filter chip or segment in both looks: solid deep blue
/// with white text, so the choice is obvious at a glance.
const _selectedFill = Color(0xFF2F6BC4);

/// The Material theme for the active palette ([VG.palette]).
ThemeData buildTheme() {
  final p = VG.palette;
  final controlSide = p.controlBorder == null ? BorderSide.none : BorderSide(color: p.controlBorder!);
  final scheme = ColorScheme(
    brightness: p.brightness,
    primary: VG.primary,
    onPrimary: p.onPrimary,
    primaryContainer: p.primaryContainer,
    onPrimaryContainer: VG.foreground,
    secondary: VG.sidebarForeground,
    onSecondary: VG.background,
    secondaryContainer: VG.accent,
    onSecondaryContainer: VG.foreground,
    tertiary: VG.purple,
    onTertiary: VG.background,
    error: VG.red,
    onError: VG.background,
    surface: VG.background,
    onSurface: VG.foreground,
    onSurfaceVariant: VG.mutedForeground,
    surfaceContainerLowest: VG.sidebar,
    surfaceContainerLow: VG.card,
    surfaceContainer: VG.card,
    surfaceContainerHigh: VG.popover,
    surfaceContainerHighest: VG.muted,
    outline: VG.secondary,
    outlineVariant: VG.secondary,
    inverseSurface: VG.foreground,
    onInverseSurface: VG.background,
    shadow: Colors.black,
    scrim: Colors.black,
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(VG.radius));
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: VG.body);
  const buttonText = TextStyle(fontFamily: VG.body, fontSize: 15.5, fontWeight: FontWeight.w600);

  return base.copyWith(
    scaffoldBackgroundColor: VG.background,
    textTheme: base.textTheme
        .apply(bodyColor: VG.foreground, displayColor: VG.foreground)
        .copyWith(
          headlineSmall: VGText.title,
          titleLarge: VGText.title.copyWith(fontSize: 22),
          titleMedium: VGText.section.copyWith(fontSize: 17),
          bodyMedium: TextStyle(fontSize: 15, height: 1.4, color: VG.foreground),
          bodySmall: TextStyle(fontSize: 13, height: 1.4, color: VG.mutedForeground),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: VG.background,
      foregroundColor: VG.foreground,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: VGText.title,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: VG.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VG.radius)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: VG.sidebar,
      surfaceTintColor: Colors.transparent,
      indicatorColor: VG.primary.withValues(alpha: 0.16),
      indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      height: 68,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? VG.primary : VG.mutedForeground),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: VG.body,
          fontSize: 12.5,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? VG.foreground : VG.mutedForeground,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.inputFill,
      hintStyle: TextStyle(color: VG.mutedForeground),
      labelStyle: TextStyle(color: VG.mutedForeground),
      floatingLabelStyle: TextStyle(color: VG.primary),
      prefixIconColor: VG.mutedForeground,
      suffixIconColor: VG.mutedForeground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(VG.radiusFrame + 2), borderSide: controlSide),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radiusFrame + 2),
        borderSide: controlSide,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radiusFrame + 2),
        borderSide: BorderSide(color: VG.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radiusFrame + 2),
        borderSide: BorderSide(color: VG.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radiusFrame + 2),
        borderSide: BorderSide(color: VG.red, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        backgroundColor: VG.primary,
        foregroundColor: p.onPrimary,
        textStyle: buttonText,
        shape: rounded,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        foregroundColor: VG.foreground,
        side: BorderSide(color: VG.secondary),
        textStyle: buttonText,
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: VG.primary,
        textStyle: const TextStyle(fontFamily: VG.body, fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: VG.sidebarForeground)),
    chipTheme: ChipThemeData(
      backgroundColor: p.chip,
      selectedColor: _selectedFill,
      side: WidgetStateBorderSide.resolveWith((s) => s.contains(WidgetState.selected) ? BorderSide.none : controlSide),
      labelStyle: TextStyle(fontFamily: VG.body, fontSize: 14.5, fontWeight: FontWeight.w500, color: p.chipLabel),
      secondaryLabelStyle: const TextStyle(
        fontFamily: VG.body,
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        color: Colors.white,
      ),
      iconTheme: IconThemeData(color: VG.mutedForeground, size: 16),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        foregroundColor: VG.sidebarForeground,
        selectedForegroundColor: Colors.white,
        selectedBackgroundColor: _selectedFill,
        side: BorderSide(color: VG.secondary),
        minimumSize: const Size(0, 46),
        textStyle: const TextStyle(fontFamily: VG.body, fontSize: 14.5, fontWeight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? p.onPrimary : VG.mutedForeground,
      ),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? VG.primary : VG.muted),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? VG.primary : VG.mutedForeground,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: VG.popover,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: VGText.section.copyWith(fontSize: 21),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VG.radiusHero - 4)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: VG.popover,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: VG.accent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(VG.radiusHero))),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: VG.popover,
      surfaceTintColor: Colors.transparent,
      textStyle: TextStyle(fontFamily: VG.body, fontSize: 15, color: VG.foreground),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VG.radius)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: VG.popover,
      contentTextStyle: TextStyle(fontFamily: VG.body, fontSize: 14.5, color: VG.foreground),
      actionTextColor: VG.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VG.radius)),
    ),
    dividerTheme: DividerThemeData(color: VG.secondary, space: 1, thickness: 1),
    listTileTheme: ListTileThemeData(
      iconColor: VG.mutedForeground,
      titleTextStyle: TextStyle(fontFamily: VG.body, fontSize: 15.5, fontWeight: FontWeight.w500, color: VG.foreground),
      subtitleTextStyle: TextStyle(fontFamily: VG.body, fontSize: 13, color: VG.mutedForeground),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: VG.primary, linearTrackColor: VG.muted),
    badgeTheme: BadgeThemeData(backgroundColor: VG.red, textColor: Colors.white),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: VG.popover, borderRadius: BorderRadius.circular(8)),
      textStyle: TextStyle(fontFamily: VG.body, color: VG.foreground, fontSize: 13),
    ),
  );
}

// ------------------------------------------------------ incident styling --

/// Same mapping as the dashboard's severity colours.
Color severityColor(String severity) => switch (severity.toLowerCase()) {
  'critical' => VG.red,
  'high' => VG.amber,
  'medium' => VG.yellow,
  _ => VG.green,
};

Color statusColor(String status) => switch (status) {
  'active' => VG.red,
  'acknowledged' => VG.amber,
  'resolved' => VG.green,
  _ => VG.mutedForeground,
};

/// Recognisable symbol for each alert type: a gun, a falling person, a flame.
FaIconData eventIconData(String type) {
  final t = type.toLowerCase();
  if (t.contains('fire') || t.contains('smoke')) return FontAwesomeIcons.fire;
  if (t.contains('fall')) return FontAwesomeIcons.personFalling;
  if (t.contains('weapon') || t.contains('gun') || t.contains('knife')) return FontAwesomeIcons.gun;
  return FontAwesomeIcons.triangleExclamation;
}

/// The alert-type symbol, sized to sit alongside Material icons of [size].
class EventIcon extends StatelessWidget {
  const EventIcon(this.type, {super.key, this.size = 24, this.color});
  final String type;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => FaIcon(eventIconData(type), size: size * 0.86, color: color);
}

String eventLabel(String type) {
  final t = type.toLowerCase();
  if (t.contains('fire')) return 'Fire';
  if (t.contains('fall')) return 'Fall';
  if (t.contains('weapon')) return 'Weapon';
  return titleCase(type.replaceAll('_', ' '));
}

String titleCase(String s) =>
    s.split(' ').where((w) => w.isNotEmpty).map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase()).join(' ');

// ------------------------------------------------------------ formatting --

String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 45) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} min ago';
  if (d.inHours < 24) return '${d.inHours} h ago';
  if (d.inDays < 7) return '${d.inDays} d ago';
  return DateFormat('d MMM yyyy').format(t);
}

String fullTime(DateTime t) => DateFormat('d MMM yyyy, HH:mm:ss').format(t);

String percent(double v) => '${(v * 100).round()}%';

String uptime(double seconds) {
  final d = Duration(seconds: seconds.round());
  if (d.inDays > 0) return '${d.inDays}d ${d.inHours % 24}h';
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m';
}

/// "Today", "Yesterday" or a date: the headings of the incident log.
String dayLabel(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final day = DateTime(t.year, t.month, t.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return DateFormat('EEEE').format(t);
  return DateFormat(t.year == n.year ? 'd MMMM' : 'd MMMM yyyy').format(t);
}

/// Wall-clock time for log rows.
String clockTime(DateTime t) => DateFormat('HH:mm').format(t);

// --------------------------------------------------------------- widgets --

/// A small state label: tinted fill, sentence case, optional leading dot.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 8, color: color), const SizedBox(width: 5)],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.2),
          ),
        ],
      ),
    );
  }
}

class SeverityPill extends StatelessWidget {
  const SeverityPill(this.severity, {super.key});
  final String severity;
  @override
  Widget build(BuildContext context) => Pill(titleCase(severity), color: severityColor(severity));
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) => Pill(titleCase(status), color: statusColor(status), icon: Icons.circle);
}

/// A section heading in a scrolling page, with an optional count and link.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.leading, this.trailing, this.action, this.onAction});
  final String title;
  final Widget? leading;
  final String? trailing;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 0, onAction == null ? 4 : 0, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 8)],
          Text(title, style: VGText.section),
          if (trailing != null) ...[const SizedBox(width: 10), Text(trailing!, style: VGText.meta)],
          const Spacer(),
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(action ?? 'See all'),
            ),
        ],
      ),
    );
  }
}

/// A rounded panel that groups rows, separated by hairlines, the way a
/// settings list or a log groups its entries.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.padding = EdgeInsets.zero, this.dividerIndent = 16});
  final List<Widget> children;
  final EdgeInsets padding;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VG.card,
      borderRadius: BorderRadius.circular(VG.radius),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, c) in children.indexed) ...[if (i > 0) Divider(height: 1, indent: dividerIndent), c],
          ],
        ),
      ),
    );
  }
}

/// Viewfinder corner marks, as on a camera monitor, drawn over footage.
class Viewfinder extends StatelessWidget {
  const Viewfinder({super.key, this.color = const Color(0xB3FFFFFF), this.inset = 8, this.arm = 12});
  final Color color;
  final double inset;
  final double arm;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(painter: _ViewfinderPainter(color, inset, arm), size: Size.infinite),
  );
}

class _ViewfinderPainter extends CustomPainter {
  _ViewfinderPainter(this.color, this.inset, this.arm);
  final Color color;
  final double inset;
  final double arm;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final l = inset, t = inset, r = size.width - inset, b = size.height - inset;
    final path = Path()
      ..moveTo(l, t + arm)
      ..lineTo(l, t)
      ..lineTo(l + arm, t)
      ..moveTo(r - arm, t)
      ..lineTo(r, t)
      ..lineTo(r, t + arm)
      ..moveTo(r, b - arm)
      ..lineTo(r, b)
      ..lineTo(r - arm, b)
      ..moveTo(l + arm, b)
      ..lineTo(l, b)
      ..lineTo(l, b - arm);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_ViewfinderPainter old) => old.color != color || old.inset != inset || old.arm != arm;
}

/// The recording lamp from a camera's on-screen display.
class RecDot extends StatelessWidget {
  const RecDot({super.key, this.color, this.size = 8});

  /// Defaults to [VG.red].
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? VG.red;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: size)],
      ),
    );
  }
}

/// Full-area message for empty lists and errors: what happened, and what to do.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.message, this.onRetry});
  final IconData icon;
  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: VG.card, shape: BoxShape.circle),
                child: Icon(icon, size: 28, color: VG.mutedForeground),
              ),
              const SizedBox(height: 16),
              Text(title, style: VGText.section, textAlign: TextAlign.center),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: VG.mutedForeground, fontSize: 14, height: 1.45),
                ),
              ],
              if (onRetry != null) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Space a bottom sheet needs below its content: the keyboard when it is open,
/// otherwise the system navigation bar (the app draws edge to edge, so sheets
/// would otherwise sit behind the 3-button bar).
double sheetBottomInset(BuildContext context) {
  final keyboard = MediaQuery.viewInsetsOf(context).bottom;
  // Read the system bar height from the window itself: inside a modal sheet
  // the MediaQuery padding has already been removed, which left sheet buttons
  // sitting under Android's back / home buttons.
  final navBar = MediaQueryData.fromView(View.of(context)).viewPadding.bottom;
  return keyboard > navBar ? keyboard : navBar;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message, style: error ? TextStyle(color: VG.onRed) : null),
        backgroundColor: error ? scheme.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
}
