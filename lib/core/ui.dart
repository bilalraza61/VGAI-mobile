import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------- theme --

const _seed = Color(0xFF2F6BFF);

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness).copyWith(
    surface: brightness == Brightness.dark ? const Color(0xFF0E1320) : null,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

// ------------------------------------------------------ incident styling --

Color severityColor(String severity) => switch (severity.toLowerCase()) {
      'critical' => const Color(0xFFE5484D),
      'high' => const Color(0xFFF76B15),
      'medium' => const Color(0xFFFFB224),
      _ => const Color(0xFF3E9BFF),
    };

Color statusColor(String status) => switch (status) {
      'active' => const Color(0xFFE5484D),
      'acknowledged' => const Color(0xFFFFB224),
      'resolved' => const Color(0xFF30A46C),
      _ => Colors.grey,
    };

IconData eventIcon(String type) {
  final t = type.toLowerCase();
  if (t.contains('fire') || t.contains('smoke')) return Icons.local_fire_department;
  if (t.contains('fall')) return Icons.personal_injury;
  if (t.contains('weapon') || t.contains('gun') || t.contains('knife')) return Icons.gpp_bad;
  return Icons.warning_amber_rounded;
}

String eventLabel(String type) {
  final t = type.toLowerCase();
  if (t.contains('fire')) return 'Fire';
  if (t.contains('fall')) return 'Fall';
  if (t.contains('weapon')) return 'Weapon';
  return titleCase(type.replaceAll('_', ' '));
}

String titleCase(String s) => s
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
    .join(' ');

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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
        Text(label,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class SeverityPill extends StatelessWidget {
  const SeverityPill(this.severity, {super.key});
  final String severity;
  @override
  Widget build(BuildContext context) =>
      Pill(severity.toUpperCase(), color: severityColor(severity));
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) => Pill(titleCase(status), color: statusColor(status));
}

/// Full-area message for empty lists and errors, with an optional retry.
class MessageView extends StatelessWidget {
  const MessageView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.onRetry,
  });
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
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 48, color: theme.colorScheme.outline),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
                onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
          ],
        ]),
      ),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? scheme.error : null,
      behavior: SnackBarBehavior.floating,
    ));
}
