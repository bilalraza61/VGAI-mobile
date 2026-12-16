import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------- theme --

/// "Modern dark security" palette: near-black surfaces so camera footage and
/// alert colours carry the screen, as in professional surveillance apps.
abstract final class VG {
  static const background = Color(0xFF0A0C0F); // app canvas
  static const sidebar = Color(0xFF0E1014); // nav bar, headers
  static const card = Color(0xFF14171C); // cards, tiles
  static const popover = Color(0xFF1A1E24); // sheets, dialogs, menus
  static const muted = Color(0xFF20242B); // inputs, tracks, placeholders
  static const secondary = Color(0xFF272C34); // borders, dividers
  static const accent = Color(0xFF323843); // pressed / selected surfaces
  static const foreground = Color(0xFFF2F4F7);
  static const mutedForeground = Color(0xFF8A929F);
  static const sidebarForeground = Color(0xFFAEB5C0);
  static const primary = Color(0xFF2EA8F5); // brand cyan, used sparingly
  static const red = Color(0xFFFF4D4F); // critical, active, offline
  static const amber = Color(0xFFFFAA2C); // high, acknowledged
  static const green = Color(0xFF2CD478); // low, resolved, online
  static const purple = Color(0xFFB57BEE);
  static const blue = Color(0xFF6BB2FF);

  static const radius = 14.0;
}

ThemeData buildTheme(Brightness _) {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: VG.primary,
    onPrimary: VG.background,
    primaryContainer: Color(0xFF0D3450),
    onPrimaryContainer: VG.foreground,
    secondary: VG.sidebarForeground,
    onSecondary: VG.background,
    secondaryContainer: VG.accent,
    onSecondaryContainer: VG.foreground,
    tertiary: VG.purple,
    onTertiary: VG.foreground,
    error: VG.red,
    onError: VG.foreground,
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
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, fontFamily: 'Inter');

  return base.copyWith(
    scaffoldBackgroundColor: VG.background,
    textTheme: base.textTheme.apply(bodyColor: VG.foreground, displayColor: VG.foreground),
    appBarTheme: AppBarTheme(
      backgroundColor: VG.background,
      foregroundColor: VG.foreground,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: VG.foreground,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: VG.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        side: const BorderSide(color: VG.secondary),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: VG.sidebar,
      surfaceTintColor: Colors.transparent,
      indicatorColor: VG.accent,
      height: 66,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? VG.foreground : VG.mutedForeground),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? VG.foreground : VG.mutedForeground,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: VG.muted,
      hintStyle: const TextStyle(color: VG.mutedForeground),
      labelStyle: const TextStyle(color: VG.mutedForeground),
      prefixIconColor: VG.mutedForeground,
      suffixIconColor: VG.mutedForeground,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        borderSide: const BorderSide(color: VG.secondary),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        borderSide: const BorderSide(color: VG.secondary),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        borderSide: const BorderSide(color: VG.primary, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
        shape: rounded,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: VG.secondary),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
        shape: rounded,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: VG.primary,
        textStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: VG.card,
      selectedColor: VG.primary.withValues(alpha: 0.16),
      side: const BorderSide(color: VG.secondary),
      labelStyle: const TextStyle(fontFamily: 'Inter', fontWeight: FontWeight.w500),
      checkmarkColor: VG.primary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? VG.foreground : VG.mutedForeground,
      ),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? VG.primary : VG.muted),
      trackOutlineColor: const WidgetStatePropertyAll(VG.secondary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: VG.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: VG.secondary),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: VG.popover,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: VG.secondary,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: VG.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        side: const BorderSide(color: VG.secondary),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: VG.popover,
      contentTextStyle: const TextStyle(fontFamily: 'Inter', color: VG.foreground),
      actionTextColor: VG.primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VG.radius),
        side: const BorderSide(color: VG.secondary),
      ),
    ),
    dividerTheme: const DividerThemeData(color: VG.secondary, space: 1, thickness: 1),
    listTileTheme: const ListTileThemeData(iconColor: VG.mutedForeground),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: VG.primary, linearTrackColor: VG.muted),
    badgeTheme: const BadgeThemeData(backgroundColor: VG.red, textColor: VG.foreground),
  );
}

// ------------------------------------------------------ incident styling --

/// Same mapping as the dashboard's severity colours.
Color severityColor(String severity) => switch (severity.toLowerCase()) {
  'critical' => VG.red,
  'high' => VG.amber,
  'medium' => VG.primary,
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

// --------------------------------------------------------------- widgets --

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    // Matches the dashboard's badges: tinted fill, faint border, small bold text.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 10, color: color), const SizedBox(width: 4)],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.3),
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
  Widget build(BuildContext context) => Pill(severity.toUpperCase(), color: severityColor(severity));
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) => Pill(titleCase(status), color: statusColor(status), icon: Icons.circle);
}

/// Full-area message for empty lists and errors, with an optional retry.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.message, this.onRetry});
  final IconData icon;
  final String title;
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: VG.mutedForeground.withValues(alpha: 0.6)),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
            ],
          ],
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
  final navBar = MediaQuery.viewPaddingOf(context).bottom;
  return keyboard > navBar ? keyboard : navBar;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? scheme.error : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
}
