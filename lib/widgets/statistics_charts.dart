import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../services/statistics_service.dart';
import '../theme/app_theme.dart';

/// Consistent visual identity for each MediaType across all charts, legends,
/// cards, and filters. Pairs distinct accessible colors with non-color icons.
class MediaTypeTheme {
  static const List<MediaType> displayOrder = [
    MediaType.movie,
    MediaType.tvShow,
    MediaType.videoGame,
    MediaType.book,
  ];

  static Color colorFor(MediaType type) {
    switch (type) {
      case MediaType.movie:
        return const Color(0xFFFB7185); // Coral Rose
      case MediaType.tvShow:
        return const Color(0xFF38BDF8); // Sky Cyan
      case MediaType.videoGame:
        return const Color(0xFFFBBF24); // Golden Amber
      case MediaType.book:
        return const Color(0xFF34D399); // Emerald Mint
    }
  }

  static IconData iconFor(MediaType type) {
    switch (type) {
      case MediaType.movie:
        return Icons.movie_rounded;
      case MediaType.tvShow:
        return Icons.tv_rounded;
      case MediaType.videoGame:
        return Icons.sports_esports_rounded;
      case MediaType.book:
        return Icons.menu_book_rounded;
    }
  }

  static String emojiFor(MediaType type) {
    switch (type) {
      case MediaType.movie:
        return '🎬';
      case MediaType.tvShow:
        return '📺';
      case MediaType.videoGame:
        return '🎮';
      case MediaType.book:
        return '📚';
    }
  }

  static String labelFor(MediaType type, {bool plural = true}) =>
      StatisticsService.mediaTypeLabel(type, plural: plural);

  static Color contrastTextOn(Color bg, VibePalette palette) =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
          ? Colors.white
          : palette.bgCanvas;
}

bool _sameWindowBuckets(
  List<TimeBucketStat> a,
  List<TimeBucketStat> b,
) {
  if (a.length != b.length) return false;
  if (a.isEmpty) return true;
  return a.first.bucketStart == b.first.bucketStart &&
      a.last.bucketEnd == b.last.bucketEnd;
}

class _DonutSegment {
  final MediaType type;
  final int count;
  final double startAngle;
  final double sweepAngle;

  const _DonutSegment({
    required this.type,
    required this.count,
    required this.startAngle,
    required this.sweepAngle,
  });
}

/// Interactive Donut Chart showing completed items by media type.
/// Supports tapping segments or legend items to toggle media-type filtering.
class MediaTypeDonutChart extends StatefulWidget {
  final VibePalette palette;
  final Map<MediaType, int> dateRangeCountsByType;
  final int dateRangeTotal;
  final int filteredTotal;
  final MediaType? selectedType;
  final ValueChanged<MediaType?> onSelectType;

  const MediaTypeDonutChart({
    super.key,
    required this.palette,
    required this.dateRangeCountsByType,
    required this.dateRangeTotal,
    required this.filteredTotal,
    required this.selectedType,
    required this.onSelectType,
  });

  @override
  State<MediaTypeDonutChart> createState() => _MediaTypeDonutChartState();
}

class _MediaTypeDonutChartState extends State<MediaTypeDonutChart> {
  MediaType? _hoveredType;

  List<_DonutSegment> _computeSegments() {
    final total = widget.dateRangeTotal;
    if (total <= 0) return const [];

    final nonZeroTypes = MediaTypeTheme.displayOrder
        .where((t) => (widget.dateRangeCountsByType[t] ?? 0) > 0)
        .toList();
    if (nonZeroTypes.isEmpty) return const [];

    final gapRadians = nonZeroTypes.length > 1 ? 0.045 : 0.0;
    final totalGap = gapRadians * nonZeroTypes.length;
    final usableSweep = (2 * math.pi) - totalGap;

    final segments = <_DonutSegment>[];
    double cursor = -math.pi / 2;
    for (final type in nonZeroTypes) {
      final count = widget.dateRangeCountsByType[type] ?? 0;
      final sweep = usableSweep * (count / total);
      segments.add(_DonutSegment(
        type: type,
        count: count,
        startAngle: cursor,
        sweepAngle: sweep,
      ));
      cursor += sweep + gapRadians;
    }
    return segments;
  }

  MediaType? _hitTestSegment(
    Offset localPosition,
    Size size,
    List<_DonutSegment> segments,
  ) {
    if (segments.isEmpty) return null;
    final center = Offset(size.width / 2, size.height / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;
    final distance = math.sqrt(dx * dx + dy * dy);
    final outerRadius = (math.min(size.width, size.height) / 2) - 10;
    final innerRadius = outerRadius - 28;

    if (distance < innerRadius - 10 || distance > outerRadius + 10) {
      return null;
    }

    var angle = math.atan2(dy, dx);
    // Normalize relative to -pi/2 start
    var relative = angle - (-math.pi / 2);
    while (relative < 0) {
      relative += 2 * math.pi;
    }
    while (relative >= 2 * math.pi) {
      relative -= 2 * math.pi;
    }

    for (final seg in segments) {
      var startRel = seg.startAngle - (-math.pi / 2);
      while (startRel < 0) {
        startRel += 2 * math.pi;
      }
      if (relative >= startRel && relative <= startRel + seg.sweepAngle) {
        return seg.type;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final segments = _computeSegments();
    final palette = widget.palette;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 500;
        final donutWidget = SizedBox(
          width: 184,
          height: 184,
          child: MouseRegion(
            cursor: segments.isNotEmpty
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onHover: (event) {
              final hit = _hitTestSegment(
                event.localPosition,
                const Size(184, 184),
                segments,
              );
              if (hit != _hoveredType) {
                setState(() => _hoveredType = hit);
              }
            },
            onExit: (_) {
              if (_hoveredType != null) {
                setState(() => _hoveredType = null);
              }
            },
            child: GestureDetector(
              key: const ValueKey('donut_chart_gesture'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final hit = _hitTestSegment(
                  details.localPosition,
                  const Size(184, 184),
                  segments,
                );
                if (hit != null) {
                  widget.onSelectType(
                    widget.selectedType == hit ? null : hit,
                  );
                } else if (widget.selectedType != null) {
                  // Tapping center clears active type filter
                  widget.onSelectType(null);
                }
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CustomPaint(
                    size: const Size(184, 184),
                    painter: _DonutPainter(
                      segments: segments,
                      selectedType: widget.selectedType,
                      hoveredType: _hoveredType,
                      trackColor: palette.borderSubtle,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${widget.filteredTotal}',
                        key: const ValueKey('donut_center_total'),
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: palette.textMain,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.selectedType == null
                            ? 'Completed'
                            : MediaTypeTheme.labelFor(widget.selectedType!),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: widget.selectedType == null
                              ? palette.textMuted
                              : MediaTypeTheme.colorFor(widget.selectedType!),
                        ),
                      ),
                      if (widget.selectedType != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Tap to reset',
                          style: TextStyle(
                            fontSize: 9,
                            color: palette.textMuted.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );

        final legendColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final type in MediaTypeTheme.displayOrder)
              _buildLegendRow(type, palette),
          ],
        );

        if (isWide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              donutWidget,
              const SizedBox(width: 20),
              Expanded(child: legendColumn),
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: donutWidget),
            const SizedBox(height: 14),
            legendColumn,
          ],
        );
      },
    );
  }

  Widget _buildLegendRow(MediaType type, VibePalette palette) {
    final count = widget.dateRangeCountsByType[type] ?? 0;
    final pct = widget.dateRangeTotal > 0
        ? ((count / widget.dateRangeTotal) * 100).round()
        : 0;
    final isSelected = widget.selectedType == type;
    final isDimmed = widget.selectedType != null && !isSelected;
    final color = MediaTypeTheme.colorFor(type);
    final label = MediaTypeTheme.labelFor(type);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: 'Filter by $label: $count completed ($pct%)',
        child: InkWell(
          key: ValueKey('donut_legend_${type.name}'),
          onTap: () => widget.onSelectType(isSelected ? null : type),
          borderRadius: BorderRadius.circular(10),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: isDimmed ? 0.52 : 1.0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.14)
                    : palette.bgSurface,
                border: Border.all(
                  color: isSelected ? color : palette.borderSubtle,
                  width: isSelected ? 1.5 : 1.0,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(MediaTypeTheme.iconFor(type), size: 15, color: color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w600,
                        color: palette.textMain,
                      ),
                    ),
                  ),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: palette.textMain,
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 36),
                    child: Text(
                      '$pct%',
                      maxLines: 1,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<_DonutSegment> segments;
  final MediaType? selectedType;
  final MediaType? hoveredType;
  final Color trackColor;

  const _DonutPainter({
    required this.segments,
    required this.selectedType,
    required this.hoveredType,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = (math.min(size.width, size.height) / 2) - 22;

    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, baseRadius, trackPaint);

    if (segments.isEmpty) return;

    for (final seg in segments) {
      final isSelected = selectedType == seg.type;
      final isHovered = hoveredType == seg.type;
      final isDimmed = selectedType != null && !isSelected;

      final color = MediaTypeTheme.colorFor(seg.type)
          .withValues(alpha: isDimmed ? 0.25 : 1.0);
      final strokeWidth = (isSelected || isHovered) ? 26.0 : 22.0;
      final radius = (isSelected || isHovered) ? baseRadius + 2.0 : baseRadius;

      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        seg.startAngle,
        seg.sweepAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) {
    return oldDelegate.segments != segments ||
        oldDelegate.selectedType != selectedType ||
        oldDelegate.hoveredType != hoveredType ||
        oldDelegate.trackColor != trackColor;
  }
}

enum ActivityMetricMode { counts, ratings }

/// Stacked bar chart for Activity Over Time with auto-granularity and
/// Counts / Ratings metric switching.
class ActivityOverTimeChart extends StatefulWidget {
  final VibePalette palette;
  final List<TimeBucketStat> buckets;
  final TimeGranularity granularity;
  final MediaType? activeTypeFilter;

  const ActivityOverTimeChart({
    super.key,
    required this.palette,
    required this.buckets,
    required this.granularity,
    this.activeTypeFilter,
  });

  @override
  State<ActivityOverTimeChart> createState() => _ActivityOverTimeChartState();
}

class _ActivityOverTimeChartState extends State<ActivityOverTimeChart> {
  ActivityMetricMode _metricMode = ActivityMetricMode.counts;
  int? _selectedBucketIndex;
  int? _hoveredBucketIndex;
  final ScrollController _horizontalController = ScrollController();

  @override
  void didUpdateWidget(covariant ActivityOverTimeChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameWindowBuckets(oldWidget.buckets, widget.buckets)) {
      _selectedBucketIndex = null;
      _hoveredBucketIndex = null;
    }
  }

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  int _computeNiceIntMax(int rawMax) {
    if (rawMax <= 2) return 2;
    if (rawMax <= 4) return 4;
    if (rawMax <= 6) return 6;
    if (rawMax <= 8) return 8;
    if (rawMax <= 10) return 10;
    final step = ((rawMax / 4).ceil());
    return step * 4;
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final buckets = widget.buckets;
    final activeIdx = _hoveredBucketIndex ?? _selectedBucketIndex;
    final activeBucket =
        (activeIdx != null && activeIdx >= 0 && activeIdx < buckets.length)
            ? buckets[activeIdx]
            : null;

    int rawMaxCount = 0;
    for (final b in buckets) {
      if (b.totalCount > rawMaxCount) rawMaxCount = b.totalCount;
    }
    final maxCountY = _computeNiceIntMax(rawMaxCount);
    final countTicks = _metricMode == ActivityMetricMode.counts
        ? (maxCountY <= 4
            ? List.generate(maxCountY + 1, (i) => i.toDouble())
            : [
                0.0,
                maxCountY * 0.25,
                maxCountY * 0.5,
                maxCountY * 0.75,
                maxCountY.toDouble(),
              ])
        : [0.0, 2.5, 5.0, 7.5, 10.0];

    const yAxisWidth = 34.0;
    const plotHeight = 164.0;
    const xAxisHeight = 28.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Metric switch + Granularity badge
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule, size: 12, color: palette.accentPrimary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Granularity: ${StatisticsService.granularityLabel(widget.granularity)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: palette.bgSurface,
                border: Border.all(color: palette.borderSubtle),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildModeToggleChip(
                    label: 'Counts',
                    icon: Icons.bar_chart_rounded,
                    isSelected: _metricMode == ActivityMetricMode.counts,
                    onTap: () => setState(
                        () => _metricMode = ActivityMetricMode.counts),
                  ),
                  _buildModeToggleChip(
                    label: 'Ratings',
                    icon: Icons.star_rounded,
                    isSelected: _metricMode == ActivityMetricMode.ratings,
                    onTap: () => setState(
                        () => _metricMode = ActivityMetricMode.ratings),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Interactive detail banner (prevents tooltip clipping!)
        _buildDetailBanner(activeBucket, palette),

        const SizedBox(height: 10),

        if (buckets.isEmpty)
          SizedBox(
            height: 120,
            child: Center(
              child: Text(
                'No timeline intervals in selected range.',
                style: TextStyle(fontSize: 12, color: palette.textMuted),
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final availablePlotWidth =
                  (constraints.maxWidth - yAxisWidth).clamp(120.0, 2000.0);
              final minSlotWidth = buckets.length > 10 ? 44.0 : 48.0;
              final neededWidth =
                  math.max(availablePlotWidth, buckets.length * minSlotWidth);
              final needsHorizontalScroll = neededWidth > availablePlotWidth + 1;
              final slotWidth = neededWidth / buckets.length;

              Widget plotCanvas = MouseRegion(
                onHover: (event) {
                  final idx = (event.localPosition.dx / slotWidth).floor();
                  if (idx >= 0 && idx < buckets.length && idx != _hoveredBucketIndex) {
                    setState(() => _hoveredBucketIndex = idx);
                  }
                },
                onExit: (_) {
                  if (_hoveredBucketIndex != null) {
                    setState(() => _hoveredBucketIndex = null);
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final idx = (details.localPosition.dx / slotWidth).floor();
                    if (idx >= 0 && idx < buckets.length) {
                      setState(() {
                        _selectedBucketIndex =
                            _selectedBucketIndex == idx ? null : idx;
                      });
                    }
                  },
                  child: CustomPaint(
                    size: Size(neededWidth, plotHeight + xAxisHeight),
                    painter: _ActivityBarChartPainter(
                      buckets: buckets,
                      metricMode: _metricMode,
                      maxY: _metricMode == ActivityMetricMode.counts
                          ? maxCountY.toDouble()
                          : 10.0,
                      yTicks: countTicks,
                      plotHeight: plotHeight,
                      xAxisHeight: xAxisHeight,
                      slotWidth: slotWidth,
                      selectedIndex: activeIdx,
                      palette: palette,
                    ),
                  ),
                ),
              );

              if (needsHorizontalScroll) {
                plotCanvas = Scrollbar(
                  controller: _horizontalController,
                  thumbVisibility: true,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _horizontalController,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: plotCanvas,
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Fixed left Y-axis
                      SizedBox(
                        width: yAxisWidth,
                        height: plotHeight + xAxisHeight,
                        child: CustomPaint(
                          painter: _YAxisPainter(
                            yTicks: countTicks,
                            maxY: _metricMode == ActivityMetricMode.counts
                                ? maxCountY.toDouble()
                                : 10.0,
                            plotHeight: plotHeight,
                            textColor: palette.textMuted,
                            showDecimals:
                                _metricMode == ActivityMetricMode.ratings,
                          ),
                        ),
                      ),
                      Expanded(child: plotCanvas),
                    ],
                  ),
                  if (needsHorizontalScroll) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(
                          Icons.swipe_rounded,
                          size: 13,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Swipe horizontally to explore timeline',
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),

        const SizedBox(height: 10),

        // Consistent legend row
        if (_metricMode == ActivityMetricMode.counts)
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final type in MediaTypeTheme.displayOrder)
                if (widget.activeTypeFilter == null ||
                    widget.activeTypeFilter == type)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: MediaTypeTheme.colorFor(type),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Icon(
                        MediaTypeTheme.iconFor(type),
                        size: 13,
                        color: MediaTypeTheme.colorFor(type),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        MediaTypeTheme.labelFor(type),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
            ],
          )
        else
          Row(
            children: [
              Icon(Icons.star_rounded, size: 14, color: palette.accentPrimary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'Your Avg Rating (1.0–10.0) per interval · Unrated items excluded',
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textMuted,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildModeToggleChip({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final palette = widget.palette;
    final activeFg = MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette);
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Show $label over time',
      child: InkWell(
        key: ValueKey('activity_mode_${label.toLowerCase()}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? palette.accentPrimary : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: isSelected ? activeFg : palette.textMuted,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? activeFg : palette.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailBanner(TimeBucketStat? bucket, VibePalette palette) {
    if (bucket == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: palette.bgSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Text(
          'Tap or hover any bar to view interval details',
          style: TextStyle(
            fontSize: 11,
            color: palette.textMuted.withValues(alpha: 0.8),
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.bgSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.borderFocus),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            bucket.fullLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: palette.textMain,
            ),
          ),
          if (_metricMode == ActivityMetricMode.counts) ...[
            Text(
              'Total: ${bucket.totalCount}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: palette.accentPrimary,
              ),
            ),
            for (final type in MediaTypeTheme.displayOrder)
              if ((bucket.countsByType[type] ?? 0) > 0)
                Text(
                  '${MediaTypeTheme.emojiFor(type)} ${bucket.countsByType[type]}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: MediaTypeTheme.colorFor(type),
                  ),
                ),
          ] else ...[
            Text(
              bucket.averageRating != null
                  ? 'Avg: ⭐ ${bucket.averageRating!.toStringAsFixed(1)} / 10 (${bucket.ratedCount} rated)'
                  : 'No rated items (${bucket.totalCount} completed)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: bucket.averageRating != null
                    ? palette.accentPrimary
                    : palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _YAxisPainter extends CustomPainter {
  final List<double> yTicks;
  final double maxY;
  final double plotHeight;
  final Color textColor;
  final bool showDecimals;

  const _YAxisPainter({
    required this.yTicks,
    required this.maxY,
    required this.plotHeight,
    required this.textColor,
    required this.showDecimals,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 8.0;
    final usableHeight = plotHeight - topPad;

    for (final tick in yTicks) {
      final frac = maxY <= 0 ? 0.0 : (tick / maxY).clamp(0.0, 1.0);
      final y = topPad + usableHeight * (1.0 - frac);

      final text = showDecimals && tick % 1 != 0
          ? tick.toStringAsFixed(1)
          : tick.round().toString();

      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 10,
            color: textColor.withValues(alpha: 0.85),
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      tp.paint(
        canvas,
        Offset(size.width - tp.width - 6, y - tp.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _YAxisPainter oldDelegate) {
    return oldDelegate.maxY != maxY ||
        oldDelegate.yTicks != yTicks ||
        oldDelegate.textColor != textColor ||
        oldDelegate.showDecimals != showDecimals;
  }
}

class _ActivityBarChartPainter extends CustomPainter {
  final List<TimeBucketStat> buckets;
  final ActivityMetricMode metricMode;
  final double maxY;
  final List<double> yTicks;
  final double plotHeight;
  final double xAxisHeight;
  final double slotWidth;
  final int? selectedIndex;
  final VibePalette palette;

  const _ActivityBarChartPainter({
    required this.buckets,
    required this.metricMode,
    required this.maxY,
    required this.yTicks,
    required this.plotHeight,
    required this.xAxisHeight,
    required this.slotWidth,
    required this.selectedIndex,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 8.0;
    final usableHeight = plotHeight - topPad;

    // Horizontal gridlines
    final gridPaint = Paint()
      ..color = palette.borderSubtle.withValues(alpha: 0.5)
      ..strokeWidth = 1.0;

    for (final tick in yTicks) {
      final frac = maxY <= 0 ? 0.0 : (tick / maxY).clamp(0.0, 1.0);
      final y = topPad + usableHeight * (1.0 - frac);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final barWidth = math.min(28.0, math.max(12.0, slotWidth * 0.56));

    for (int i = 0; i < buckets.length; i++) {
      final bucket = buckets[i];
      final centerX = i * slotWidth + slotWidth / 2;
      final isHighlighted = selectedIndex == i;

      if (isHighlighted) {
        final highlightPaint = Paint()
          ..color = palette.accentPrimary.withValues(alpha: 0.12);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              i * slotWidth + 2,
              topPad - 2,
              slotWidth - 4,
              usableHeight + 4,
            ),
            const Radius.circular(6),
          ),
          highlightPaint,
        );
      }

      if (metricMode == ActivityMetricMode.counts) {
        // Draw stacked segments bottom-to-top
        double currentBottom = plotHeight;
        final activeSegments = <({MediaType type, int count})>[];
        for (final type in MediaTypeTheme.displayOrder) {
          final c = bucket.countsByType[type] ?? 0;
          if (c > 0) {
            activeSegments.add((type: type, count: c));
          }
        }

        for (int sIdx = 0; sIdx < activeSegments.length; sIdx++) {
          final seg = activeSegments[sIdx];
          final segHeight =
              maxY <= 0 ? 0.0 : (seg.count / maxY) * usableHeight;
          final isTop = sIdx == activeSegments.length - 1;
          final gap = (sIdx > 0 && segHeight > 3.0) ? 1.0 : 0.0;
          final rectBottom = currentBottom - gap;
          final rectTop = (currentBottom - segHeight).clamp(topPad, plotHeight);
          final actualHeight = (rectBottom - rectTop).clamp(0.0, usableHeight);

          if (actualHeight > 0) {
            final paint = Paint()
              ..color = MediaTypeTheme.colorFor(seg.type)
              ..style = PaintingStyle.fill;
            final rrect = RRect.fromRectAndCorners(
              Rect.fromLTWH(
                centerX - barWidth / 2,
                rectTop,
                barWidth,
                actualHeight,
              ),
              topLeft: Radius.circular(isTop ? 5 : 1),
              topRight: Radius.circular(isTop ? 5 : 1),
            );
            canvas.drawRRect(rrect, paint);
          }
          currentBottom -= segHeight;
        }
      } else {
        // Ratings mode
        final avg = bucket.averageRating;
        if (avg != null) {
          final barHeight = ((avg / maxY) * usableHeight).clamp(2.0, usableHeight);
          final rectTop = plotHeight - barHeight;
          final paint = Paint()
            ..color = isHighlighted
                ? palette.accentPrimary
                : palette.accentPrimary.withValues(alpha: 0.82);
          canvas.drawRRect(
            RRect.fromRectAndCorners(
              Rect.fromLTWH(
                centerX - barWidth / 2,
                rectTop,
                barWidth,
                barHeight,
              ),
              topLeft: const Radius.circular(5),
              topRight: const Radius.circular(5),
            ),
            paint,
          );

          final valTp = TextPainter(
            text: TextSpan(
              text: avg.toStringAsFixed(1),
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: palette.textMain,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final labelY = (rectTop - valTp.height - 2).clamp(0.0, plotHeight);
          valTp.paint(canvas, Offset(centerX - valTp.width / 2, labelY));
        }
      }

      // X-axis label
      final tp = TextPainter(
        text: TextSpan(
          text: bucket.label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w500,
            color: isHighlighted ? palette.accentPrimary : palette.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: slotWidth - 2);
      tp.paint(
        canvas,
        Offset(centerX - tp.width / 2, plotHeight + 6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ActivityBarChartPainter oldDelegate) {
    return oldDelegate.buckets != buckets ||
        oldDelegate.metricMode != metricMode ||
        oldDelegate.maxY != maxY ||
        oldDelegate.slotWidth != slotWidth ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.palette != palette;
  }
}

/// Interactive line & point chart for Rating Trends over time.
/// Excludes unrated items and draws an overall period average reference line.
class RatingTrendsChart extends StatefulWidget {
  final VibePalette palette;
  final List<TimeBucketStat> buckets;
  final double? overallAverage;
  final int ratedCount;

  const RatingTrendsChart({
    super.key,
    required this.palette,
    required this.buckets,
    required this.overallAverage,
    required this.ratedCount,
  });

  @override
  State<RatingTrendsChart> createState() => _RatingTrendsChartState();
}

class _RatingTrendsChartState extends State<RatingTrendsChart> {
  int? _selectedBucketIndex;
  int? _hoveredBucketIndex;
  final ScrollController _horizontalController = ScrollController();

  @override
  void didUpdateWidget(covariant RatingTrendsChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameWindowBuckets(oldWidget.buckets, widget.buckets)) {
      _selectedBucketIndex = null;
      _hoveredBucketIndex = null;
    }
  }

  @override
  void dispose() {
    _horizontalController.dispose();
    super.dispose();
  }

  int? _findNearestRatedIndex(double dx, double slotWidth) {
    final buckets = widget.buckets;
    int? bestIdx;
    double bestDist = double.infinity;
    for (int i = 0; i < buckets.length; i++) {
      if (buckets[i].averageRating == null) continue;
      final cx = i * slotWidth + slotWidth / 2;
      final dist = (dx - cx).abs();
      if (dist < bestDist && dist <= slotWidth * 0.9) {
        bestDist = dist;
        bestIdx = i;
      }
    }
    return bestIdx;
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final buckets = widget.buckets;
    final activeIdx = _hoveredBucketIndex ?? _selectedBucketIndex;
    final activeBucket =
        (activeIdx != null && activeIdx >= 0 && activeIdx < buckets.length)
            ? buckets[activeIdx]
            : null;

    const yAxisWidth = 34.0;
    const plotHeight = 160.0;
    const xAxisHeight = 28.0;
    const ticks = [0.0, 2.5, 5.0, 7.5, 10.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Source distinction & overall period average badge
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: palette.accentPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Your Rating (1–10) · Unrated excluded',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: palette.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: widget.overallAverage != null
                      ? palette.borderFocus
                      : palette.borderSubtle,
                ),
              ),
              child: Text(
                widget.overallAverage != null
                    ? 'Period Avg: ⭐ ${widget.overallAverage!.toStringAsFixed(1)} (${widget.ratedCount} rated)'
                    : 'No rated items',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: widget.overallAverage != null
                      ? palette.accentPrimary
                      : palette.textMuted,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (widget.ratedCount == 0)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: palette.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Column(
              children: [
                Icon(Icons.star_border_rounded,
                    size: 28, color: palette.textMuted),
                const SizedBox(height: 6),
                Text(
                  'No rated completions in this period yet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Unrated items are excluded so your rating average stays accurate.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textMuted.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          )
        else ...[
          // Selected / hovered point detail strip
          _buildPointDetailBanner(activeBucket, palette),
          const SizedBox(height: 10),

          LayoutBuilder(
            builder: (context, constraints) {
              final availablePlotWidth =
                  (constraints.maxWidth - yAxisWidth).clamp(120.0, 2000.0);
              final minSlotWidth = buckets.length > 10 ? 44.0 : 48.0;
              final neededWidth =
                  math.max(availablePlotWidth, buckets.length * minSlotWidth);
              final needsHorizontalScroll = neededWidth > availablePlotWidth + 1;
              final slotWidth = neededWidth / buckets.length;

              Widget plotCanvas = MouseRegion(
                onHover: (event) {
                  final idx =
                      _findNearestRatedIndex(event.localPosition.dx, slotWidth);
                  if (idx != _hoveredBucketIndex) {
                    setState(() => _hoveredBucketIndex = idx);
                  }
                },
                onExit: (_) {
                  if (_hoveredBucketIndex != null) {
                    setState(() => _hoveredBucketIndex = null);
                  }
                },
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (details) {
                    final idx = _findNearestRatedIndex(
                        details.localPosition.dx, slotWidth);
                    if (idx != null) {
                      setState(() {
                        _selectedBucketIndex =
                            _selectedBucketIndex == idx ? null : idx;
                      });
                    }
                  },
                  child: CustomPaint(
                    size: Size(neededWidth, plotHeight + xAxisHeight),
                    painter: _RatingTrendPainter(
                      buckets: buckets,
                      overallAverage: widget.overallAverage,
                      yTicks: ticks,
                      plotHeight: plotHeight,
                      slotWidth: slotWidth,
                      selectedIndex: activeIdx,
                      palette: palette,
                    ),
                  ),
                ),
              );

              if (needsHorizontalScroll) {
                plotCanvas = Scrollbar(
                  controller: _horizontalController,
                  thumbVisibility: true,
                  interactive: true,
                  child: SingleChildScrollView(
                    controller: _horizontalController,
                    scrollDirection: Axis.horizontal,
                    physics: const ClampingScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: plotCanvas,
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: yAxisWidth,
                        height: plotHeight + xAxisHeight,
                        child: CustomPaint(
                          painter: _YAxisPainter(
                            yTicks: ticks,
                            maxY: 10.0,
                            plotHeight: plotHeight,
                            textColor: palette.textMuted,
                            showDecimals: true,
                          ),
                        ),
                      ),
                      Expanded(child: plotCanvas),
                    ],
                  ),
                  if (needsHorizontalScroll) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Icon(
                          Icons.swipe_rounded,
                          size: 13,
                          color: palette.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Swipe horizontally to explore timeline',
                            style: TextStyle(
                              fontSize: 10,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildPointDetailBanner(TimeBucketStat? bucket, VibePalette palette) {
    if (bucket == null || bucket.averageRating == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: palette.bgSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Text(
          'Tap or hover a point to view interval rating details',
          style: TextStyle(
            fontSize: 11,
            color: palette.textMuted.withValues(alpha: 0.8),
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    final ratedTitles = bucket.items
        .where((m) => m.score != null)
        .take(2)
        .map((m) => m.title)
        .join(', ');
    final extra = bucket.ratedCount > 2 ? ' +${bucket.ratedCount - 2} more' : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.bgSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.borderFocus),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                bucket.fullLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: palette.textMain,
                ),
              ),
              Text(
                '⭐ ${bucket.averageRating!.toStringAsFixed(1)} / 10',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: palette.accentPrimary,
                ),
              ),
              Text(
                '(${bucket.ratedCount} rated)',
                style: TextStyle(
                  fontSize: 11,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          if (ratedTitles.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              '$ratedTitles$extra',
              style: TextStyle(
                fontSize: 10,
                color: palette.textMuted.withValues(alpha: 0.85),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

class _RatingTrendPainter extends CustomPainter {
  final List<TimeBucketStat> buckets;
  final double? overallAverage;
  final List<double> yTicks;
  final double plotHeight;
  final double slotWidth;
  final int? selectedIndex;
  final VibePalette palette;

  const _RatingTrendPainter({
    required this.buckets,
    required this.overallAverage,
    required this.yTicks,
    required this.plotHeight,
    required this.slotWidth,
    required this.selectedIndex,
    required this.palette,
  });

  double _yForScore(double score, double topPad, double usableHeight) {
    final frac = (score / 10.0).clamp(0.0, 1.0);
    return topPad + usableHeight * (1.0 - frac);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const topPad = 8.0;
    final usableHeight = plotHeight - topPad;

    // Gridlines
    final gridPaint = Paint()
      ..color = palette.borderSubtle.withValues(alpha: 0.5)
      ..strokeWidth = 1.0;

    for (final tick in yTicks) {
      final y = _yForScore(tick, topPad, usableHeight);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Overall average dashed reference line
    if (overallAverage != null) {
      final avgY = _yForScore(overallAverage!, topPad, usableHeight);
      final dashPaint = Paint()
        ..color = palette.textMuted.withValues(alpha: 0.7)
        ..strokeWidth = 1.5;

      const dashWidth = 5.0;
      const dashGap = 4.0;
      double x = 0;
      while (x < size.width) {
        final nextX = math.min(x + dashWidth, size.width);
        canvas.drawLine(Offset(x, avgY), Offset(nextX, avgY), dashPaint);
        x += dashWidth + dashGap;
      }

      final avgTp = TextPainter(
        text: TextSpan(
          text: 'Avg ${overallAverage!.toStringAsFixed(1)}',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.bold,
            color: palette.textMuted,
            backgroundColor: palette.bgElevated.withValues(alpha: 0.85),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      avgTp.paint(
        canvas,
        Offset(4, (avgY - avgTp.height - 2).clamp(0.0, plotHeight - avgTp.height)),
      );
    }

    // Collect rated points
    final points = <({int index, Offset offset, double score})>[];
    for (int i = 0; i < buckets.length; i++) {
      final avg = buckets[i].averageRating;
      final cx = i * slotWidth + slotWidth / 2;
      if (avg != null) {
        points.add((
          index: i,
          offset: Offset(cx, _yForScore(avg, topPad, usableHeight)),
          score: avg,
        ));
      }

      // X-axis label
      final isHighlighted = selectedIndex == i;
      final tp = TextPainter(
        text: TextSpan(
          text: buckets[i].label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w500,
            color: isHighlighted ? palette.accentPrimary : palette.textMuted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: slotWidth - 2);
      tp.paint(canvas, Offset(cx - tp.width / 2, plotHeight + 6));
    }

    if (points.length >= 2) {
      // Subtle area fill under line
      final areaPath = Path()
        ..moveTo(points.first.offset.dx, plotHeight)
        ..lineTo(points.first.offset.dx, points.first.offset.dy);
      for (int i = 1; i < points.length; i++) {
        areaPath.lineTo(points[i].offset.dx, points[i].offset.dy);
      }
      areaPath.lineTo(points.last.offset.dx, plotHeight);
      areaPath.close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.accentPrimary.withValues(alpha: 0.28),
            palette.accentPrimary.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, topPad, size.width, usableHeight));
      canvas.drawPath(areaPath, areaPaint);

      // Trend line connecting rated intervals
      final linePaint = Paint()
        ..color = palette.accentPrimary
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final linePath = Path()
        ..moveTo(points.first.offset.dx, points.first.offset.dy);
      for (int i = 1; i < points.length; i++) {
        linePath.lineTo(points[i].offset.dx, points[i].offset.dy);
      }
      canvas.drawPath(linePath, linePaint);
    }

    // Draw nodes and interval score labels
    for (final pt in points) {
      final isSelected = selectedIndex == pt.index;
      if (isSelected) {
        canvas.drawCircle(
          pt.offset,
          9,
          Paint()..color = palette.accentPrimary.withValues(alpha: 0.25),
        );
      }
      canvas.drawCircle(
        pt.offset,
        isSelected ? 5.5 : 4.5,
        Paint()..color = palette.bgElevated,
      );
      canvas.drawCircle(
        pt.offset,
        isSelected ? 5.5 : 4.5,
        Paint()
          ..color = palette.accentPrimary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );

      if (points.length <= 12 || isSelected) {
        final scoreTp = TextPainter(
          text: TextSpan(
            text: pt.score.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.bold,
              color: isSelected ? palette.accentPrimary : palette.textMain,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final placeBelow = pt.offset.dy < topPad + scoreTp.height + 8;
        final labelY = placeBelow
            ? pt.offset.dy + 9
            : pt.offset.dy - scoreTp.height - 7;
        final labelX = (pt.offset.dx - scoreTp.width / 2)
            .clamp(2.0, size.width - scoreTp.width - 2);
        scoreTp.paint(canvas, Offset(labelX, labelY));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RatingTrendPainter oldDelegate) {
    return oldDelegate.buckets != buckets ||
        oldDelegate.overallAverage != overallAverage ||
        oldDelegate.slotWidth != slotWidth ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.palette != palette;
  }
}
