import 'package:flutter/material.dart';
import 'app_theme.dart';

const narrowBreakpoint = 600.0;

bool isNarrow(BuildContext context) =>
    MediaQuery.sizeOf(context).width < narrowBreakpoint;

EdgeInsets pagePadding(BuildContext context) =>
    EdgeInsets.all(isNarrow(context) ? 16 : 24);

class DinerStyle extends InheritedWidget {
  final bool enabled;

  const DinerStyle({super.key, required this.enabled, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DinerStyle>()?.enabled ?? false;

  @override
  bool updateShouldNotify(DinerStyle oldWidget) => oldWidget.enabled != enabled;
}

class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? action;

  const PageHeader({super.key, required this.title, required this.subtitle, this.action});

  @override
  Widget build(BuildContext context) {
    final shades = AppShades.of(context);
    final narrow = isNarrow(context);
    final diner = DinerStyle.of(context);
    final accent = Theme.of(context).colorScheme.primary;

    final heading = diner
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: DinerColors.fontFamily,
                  fontSize: narrow ? 30 : 38,
                  height: 1.15,
                  color: accent,
                  shadows: [
                    Shadow(
                      color: shades.ink.withValues(alpha: 0.25),
                      offset: const Offset(2, 2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle.toUpperCase(),
                style: TextStyle(
                  color: shades.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                ),
              ),
            ],
          )
        : Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: (narrow
                  ? Theme.of(context).textTheme.headlineSmall
                  : Theme.of(context).textTheme.headlineMedium)
              ?.copyWith(
            color: shades.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: TextStyle(color: shades.muted)),
      ],
    );

    if (narrow) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading,
          if (action != null) ...[
            const SizedBox(height: 12),
            action!,
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: heading),
        ?action,
      ],
    );
  }
}