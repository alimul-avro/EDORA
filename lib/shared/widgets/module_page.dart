import 'package:flutter/material.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/theme/edora_colors.dart';

/// Consistent page chrome for every module: title, subtitle, action row and an
/// optional toolbar (search / filters), then the module body.
class ModulePage extends StatelessWidget {
  const ModulePage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const <Widget>[],
    this.toolbar,
    required this.child,
    this.scrollable = false,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? toolbar;
  final Widget child;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final narrow = MediaQuery.sizeOf(context).width < 720;
    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: (narrow
                  ? Theme.of(context).textTheme.titleLarge
                  : Theme.of(context).textTheme.headlineSmall)
              ?.copyWith(color: tokens.headingText),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
            ),
          ),
      ],
    );

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (narrow) ...<Widget>[
          titleColumn,
          if (actions.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: titleColumn),
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(width: 12),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: actions),
              ],
            ],
          ),
        if (toolbar != null) ...<Widget>[
          const SizedBox(height: 14),
          toolbar!,
        ],
        const SizedBox(height: 14),
        Expanded(child: scrollable ? SingleChildScrollView(child: child) : child),
      ],
    );

    return Padding(
      padding: EdgeInsets.all(narrow ? 14 : 20),
      child: body,
    );
  }
}

/// Section card used inside dashboard/profile pages.
class PanelCard extends StatelessWidget {
  const PanelCard({
    super.key,
    required this.title,
    required this.child,
    this.actions = const <Widget>[],
    this.padding = const EdgeInsets.all(16),
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleSmall),
              ),
              ...actions,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Compact horizontal metric strip used at the top of dashboards.
class MetricStrip extends StatelessWidget {
  const MetricStrip({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 10, runSpacing: 10, children: children);
  }
}

/// `label: value` row inside detail panels.
class DetailRow extends StatelessWidget {
  const DetailRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: tokens.mutedText),
            ),
          ),
          Expanded(child: Text(value, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// Padded empty/error surface.
Widget panelLoading() => const Padding(
      padding: EdgeInsets.symmetric(vertical: 26),
      child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
    );

String greetingFor(BuildContext context, String name) {
  final hour = DateTime.now().hour;
  final key = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
  return context.l10n.isBangla ? 'স্বাগতম, $name' : '$key, $name';
}

class AccentIcon extends StatelessWidget {
  const AccentIcon({super.key, required this.icon, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? EdoraColors.secondary;
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
      child: Icon(icon, size: 15, color: accent),
    );
  }
}
