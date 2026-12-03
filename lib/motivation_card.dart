import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'encouragement.dart';
import 'glucose_insights.dart';

class MotivationCard extends StatefulWidget {
  const MotivationCard({
    super.key,
    required this.date,
    required this.day,
    required this.streak,
    required this.best,
  });

  final DateTime date;
  final GlucoseDay day;
  final int streak;
  final int best;

  @override
  State<MotivationCard> createState() => _MotivationCardState();
}

class _MotivationCardState extends State<MotivationCard> {
  static const _milestones = [1, 3, 7, 14, 30];
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final ink = dark ? const Color(0xFFFFF1D8) : const Color(0xFF49263C);
    final accent = dark ? const Color(0xFFFFC46D) : const Color(0xFF8F3F69);
    final animationDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 850);
    final next = _milestones
        .where((target) => target > widget.best)
        .firstOrNull;
    final goal = next ?? _milestones.last;
    final message = encouragementForDay(widget.date);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: .24)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF4F2949), Color(0xFF4A3430)]
              : const [Color(0xFFFFE1EB), Color(0xFFFFF2CB)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TweenAnimationBuilder<double>(
              key: ValueKey((widget.date, widget.day.total, widget.best)),
              tween: Tween(begin: 0, end: 1),
              duration: animationDuration,
              curve: Curves.easeOutCubic,
              builder: (context, progress, child) => Row(
                children: [
                  ExcludeSemantics(
                    child: SizedBox(
                      width: 61,
                      height: 64,
                      child: CustomPaint(
                        painter: _SparklePainter(progress, dark),
                        child: Center(
                          child: Transform.scale(
                            scale:
                                .88 +
                                .12 * progress +
                                .16 * math.sin(progress * math.pi),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: dark
                                    ? const Color(0xFF734358)
                                    : const Color(0xFFFFCF78),
                                shape: BoxShape.circle,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  Icons.wb_sunny_rounded,
                                  color: ink,
                                  size: 25,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Opacity(
                      opacity: .60 + .40 * progress,
                      child: Transform.translate(
                        offset: Offset(0, 5 * (1 - progress)),
                        child: child,
                      ),
                    ),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Päivän vinkki',
                    style: theme.textTheme.labelLarge?.copyWith(color: ink),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: theme.textTheme.titleMedium?.copyWith(color: ink),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: ink,
                alignment: AlignmentDirectional.centerStart,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              ),
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Row(
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 19,
                    color: accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Mittausputki · ${widget.streak} pv',
                      style: theme.textTheme.labelLarge?.copyWith(color: ink),
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Text(
                      _expanded ? 'Piilota merkit' : 'Näytä merkit',
                      textAlign: TextAlign.end,
                    ),
                  ),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                child: DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.best > widget.streak)
                        Text('Pisin mittausputki · ${widget.best} pv'),
                      Text(
                        next == null
                            ? '30 päivän merkki saavutettu'
                            : 'Seuraava merkki: $next pv',
                      ),
                      const SizedBox(height: 7),
                      LinearProgressIndicator(
                        value: math.min(widget.best, goal) / goal,
                        color: accent,
                        backgroundColor: accent.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(9),
                        minHeight: 8,
                        semanticsLabel: 'Mittausputken eteneminen',
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final target in _milestones)
                            Semantics(
                              label:
                                  '$target päivän merkki, ${widget.best >= target ? 'saavutettu' : 'kesken'}',
                              excludeSemantics: true,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: accent.withValues(
                                    alpha: widget.best >= target ? .26 : .09,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        widget.best >= target
                                            ? Icons.military_tech
                                            : Icons.flag_outlined,
                                        size: 14,
                                        color: widget.best >= target
                                            ? accent
                                            : colors.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 3),
                                      Text('$target pv'),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(widget.day.tip),
                      if (widget.day.total > 0)
                        Text(
                          '${widget.day.inRange}/${widget.day.total} mittausta tavoitealueella (${widget.day.rangeLabel}).',
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.progress, this.dark);

  final double progress;
  final bool dark;
  static const _dots = [
    Offset(-24, -23),
    Offset(15, -27),
    Offset(25, -14),
    Offset(-27, 14),
    Offset(22, 21),
    Offset(1, 28),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final palette = dark
        ? const [Color(0xFFFFD072), Color(0xFFFF9DBB), Color(0xFF9FE1CE)]
        : const [Color(0xFFB36B15), Color(0xFFC44C80), Color(0xFF408C79)];
    for (final (index, direction) in _dots.indexed) {
      final point = center + direction * (.60 + .40 * progress);
      final paint = Paint()
        ..color = palette[index % palette.length]
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.6;
      if (index.isEven) {
        canvas.drawLine(
          point - const Offset(3, 0),
          point + const Offset(3, 0),
          paint,
        );
        canvas.drawLine(
          point - const Offset(0, 3),
          point + const Offset(0, 3),
          paint,
        );
      } else {
        canvas.drawCircle(point, 2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.dark != dark;
}
