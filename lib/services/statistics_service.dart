import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/media_item.dart';

enum DateRangePreset {
  thisWeek,
  thisMonth,
  last3Months,
  thisYear,
  allTime,
  custom,
}

enum TimeGranularity {
  daily,
  weekly,
  monthly,
}

enum HistorySortOption {
  newestFirst,
  oldestFirst,
  highestRated,
  lowestRated,
  titleAsc,
}

enum HistoryRatingFilter {
  all,
  ratedOnly,
  unratedOnly,
}

enum InsightTone {
  accent,
  positive,
  neutral,
  warning,
}

class DateRangeWindow {
  final DateTime start;
  final DateTime end;
  final bool isAllTime;

  const DateRangeWindow({
    required this.start,
    required this.end,
    this.isAllTime = false,
  });

  int get inclusiveDayCount {
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final endUtc = DateTime.utc(end.year, end.month, end.day);
    return endUtc.difference(startUtc).inDays + 1;
  }

  DateRangeWindow? get previousEquivalent {
    if (isAllTime) return null;
    final days = inclusiveDayCount;
    final prevStart = DateTime(start.year, start.month, start.day - days);
    final prevEnd = DateTime(start.year, start.month, start.day - 1, 23, 59, 59, 999);
    return DateRangeWindow(start: prevStart, end: prevEnd);
  }

  bool contains(DateTime dateTime) {
    final local = dateTime.toLocal();
    return !local.isBefore(start) && !local.isAfter(end);
  }

  String formatLabel() {
    final fmt = DateFormat('MMM d, yyyy');
    final startStr = fmt.format(start);
    final endStr = fmt.format(end);
    if (startStr == endStr) return startStr;
    return '$startStr – $endStr';
  }

  String formatCompactLabel() {
    final sameYear = start.year == end.year;
    final startFmt = sameYear ? DateFormat('MMM d') : DateFormat('MMM d, yyyy');
    final endFmt = DateFormat('MMM d, yyyy');
    final s = startFmt.format(start);
    final e = endFmt.format(end);
    if (start.year == end.year && start.month == end.month && start.day == end.day) {
      return e;
    }
    return '$s – $e';
  }
}

class TimeBucketStat {
  final DateTime bucketStart;
  final DateTime bucketEnd;
  final String label;
  final String fullLabel;
  final Map<MediaType, int> countsByType;
  final int totalCount;
  final double? averageRating;
  final int ratedCount;
  final List<MediaItem> items;

  const TimeBucketStat({
    required this.bucketStart,
    required this.bucketEnd,
    required this.label,
    required this.fullLabel,
    required this.countsByType,
    required this.totalCount,
    required this.averageRating,
    required this.ratedCount,
    required this.items,
  });
}

class StatisticsInsight {
  final String id;
  final String title;
  final String description;
  final String? periodNote;
  final InsightTone tone;

  const StatisticsInsight({
    required this.id,
    required this.title,
    required this.description,
    this.periodNote,
    this.tone = InsightTone.accent,
  });
}

class StatisticsSnapshot {
  final DateRangePreset preset;
  final DateRangeWindow activeWindow;
  final DateRangeWindow? previousWindow;
  final MediaType? typeFilter;
  final TimeGranularity granularity;
  final int totalLibraryCount;
  final int totalLibraryCompletedCount;
  final List<MediaItem> dateFilteredCompleted;
  final List<MediaItem> filteredCompleted;
  final int totalCompleted;
  final Map<MediaType, int> countsByType;
  final Map<MediaType, int> dateRangeCountsByType;
  final int dateRangeTotalCompleted;
  final double? averageRating;
  final int ratedCount;
  final MediaItem? highestRatedItem;
  final int highestRatedTieCount;
  final List<MediaType> topMediaTypes;
  final int topMediaTypeCount;
  final List<TimeBucketStat> timeBuckets;
  final int previousPeriodCount;
  final List<StatisticsInsight> insights;

  const StatisticsSnapshot({
    required this.preset,
    required this.activeWindow,
    required this.previousWindow,
    required this.typeFilter,
    required this.granularity,
    required this.totalLibraryCount,
    required this.totalLibraryCompletedCount,
    required this.dateFilteredCompleted,
    required this.filteredCompleted,
    required this.totalCompleted,
    required this.countsByType,
    required this.dateRangeCountsByType,
    required this.dateRangeTotalCompleted,
    required this.averageRating,
    required this.ratedCount,
    required this.highestRatedItem,
    required this.highestRatedTieCount,
    required this.topMediaTypes,
    required this.topMediaTypeCount,
    required this.timeBuckets,
    required this.previousPeriodCount,
    required this.insights,
  });
}

class StatisticsService {
  static String presetLabel(DateRangePreset preset) {
    switch (preset) {
      case DateRangePreset.thisWeek:
        return 'This Week';
      case DateRangePreset.thisMonth:
        return 'This Month';
      case DateRangePreset.last3Months:
        return 'Last 3 Months';
      case DateRangePreset.thisYear:
        return 'This Year';
      case DateRangePreset.allTime:
        return 'All Time';
      case DateRangePreset.custom:
        return 'Custom Range';
    }
  }

  static String mediaTypeLabel(MediaType type, {bool plural = true}) {
    switch (type) {
      case MediaType.movie:
        return plural ? 'Movies' : 'Movie';
      case MediaType.tvShow:
        return plural ? 'TV Shows' : 'TV Show';
      case MediaType.videoGame:
        return plural ? 'Games' : 'Game';
      case MediaType.book:
        return plural ? 'Books' : 'Book';
    }
  }

  static String granularityLabel(TimeGranularity granularity) {
    switch (granularity) {
      case TimeGranularity.daily:
        return 'Daily';
      case TimeGranularity.weekly:
        return 'Weekly';
      case TimeGranularity.monthly:
        return 'Monthly';
    }
  }

  static DateTime _startOfDay(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime _endOfDay(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day, 23, 59, 59, 999);
  }

  static DateTime _subtractMonths(DateTime date, int months) {
    var targetYear = date.year;
    var targetMonth = date.month - months;
    while (targetMonth <= 0) {
      targetMonth += 12;
      targetYear -= 1;
    }
    final maxDays = DateUtils.getDaysInMonth(targetYear, targetMonth);
    final clampedDay = date.day > maxDays ? maxDays : date.day;
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  /// Resolves the inclusive calendar-day window for the given preset.
  static DateRangeWindow resolveDateWindow({
    required DateRangePreset preset,
    DateTimeRange? customRange,
    List<MediaItem> allCompleted = const [],
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    final todayStart = _startOfDay(ref);
    final todayEnd = _endOfDay(ref);

    switch (preset) {
      case DateRangePreset.thisWeek:
        final weekStart = DateTime(
          todayStart.year,
          todayStart.month,
          todayStart.day - (todayStart.weekday - 1),
        );
        return DateRangeWindow(start: weekStart, end: todayEnd);

      case DateRangePreset.thisMonth:
        final monthStart = DateTime(todayStart.year, todayStart.month, 1);
        return DateRangeWindow(start: monthStart, end: todayEnd);

      case DateRangePreset.last3Months:
        final threeMonthsAgo = _subtractMonths(todayStart, 3);
        return DateRangeWindow(start: threeMonthsAgo, end: todayEnd);

      case DateRangePreset.thisYear:
        final yearStart = DateTime(todayStart.year, 1, 1);
        return DateRangeWindow(start: yearStart, end: todayEnd);

      case DateRangePreset.custom:
        if (customRange == null) {
          final monthStart = DateTime(todayStart.year, todayStart.month, 1);
          return DateRangeWindow(start: monthStart, end: todayEnd);
        }
        final rawStart = _startOfDay(customRange.start);
        final rawEnd = _startOfDay(customRange.end);
        final orderedStart = rawStart.isAfter(rawEnd) ? rawEnd : rawStart;
        final orderedEnd = rawStart.isAfter(rawEnd) ? rawStart : rawEnd;
        return DateRangeWindow(
          start: orderedStart,
          end: _endOfDay(orderedEnd),
        );

      case DateRangePreset.allTime:
        if (allCompleted.isEmpty) {
          return DateRangeWindow(
            start: todayStart,
            end: todayEnd,
            isAllTime: true,
          );
        }
        DateTime earliest = _startOfDay(allCompleted.first.displayDate);
        DateTime latest = _startOfDay(allCompleted.first.displayDate);
        for (final item in allCompleted.skip(1)) {
          final d = _startOfDay(item.displayDate);
          if (d.isBefore(earliest)) earliest = d;
          if (d.isAfter(latest)) latest = d;
        }
        final effectiveEnd = latest.isAfter(todayStart) ? _endOfDay(latest) : todayEnd;
        return DateRangeWindow(
          start: earliest,
          end: effectiveEnd,
          isAllTime: true,
        );
    }
  }

  /// Selects automatic time granularity from the active date window span.
  static TimeGranularity resolveGranularity(DateRangeWindow window) {
    final days = window.inclusiveDayCount;
    if (days <= 21) return TimeGranularity.daily;
    if (days <= 110) return TimeGranularity.weekly;
    return TimeGranularity.monthly;
  }

  /// Computes the complete, consistent statistics snapshot for the dashboard.
  ///
  /// Assumptions & Data Model Rules:
  /// - Only items with `item.isCompleted == true` are included.
  /// - `item.displayDate` is used as the completion date (maintained by
  ///   EditMediaDialog, UpdateProgressDialog, and MediaGoalSyncService).
  /// - Each TV Show `MediaItem` represents one series and counts once (never
  ///   multiplied by episode count or linked tasks).
  /// - Rating averages exclude items with `score == null`.
  static StatisticsSnapshot compute({
    required List<MediaItem> allMediaItems,
    required DateRangePreset preset,
    DateTimeRange? customRange,
    MediaType? typeFilter,
    DateTime? now,
  }) {
    final allCompleted = allMediaItems.where((m) => m.isCompleted).toList();

    final window = resolveDateWindow(
      preset: preset,
      customRange: customRange,
      allCompleted: allCompleted,
      now: now,
    );
    final previousWindow = window.previousEquivalent;

    // Date-filtered completed items (all media types)
    final dateFiltered = preset == DateRangePreset.allTime
        ? List<MediaItem>.from(allCompleted)
        : allCompleted.where((m) => window.contains(m.displayDate)).toList();

    final dateRangeCounts = _countByType(dateFiltered);

    // Further filter by selected media type (if any)
    final filtered = typeFilter == null
        ? dateFiltered
        : dateFiltered.where((m) => m.type == typeFilter).toList();

    final countsByType = _countByType(filtered);

    // Rating stats (exclude unrated items where score == null)
    final ratedItems = filtered.where((m) => m.score != null).toList();
    double? avgRating;
    if (ratedItems.isNotEmpty) {
      final sum = ratedItems.fold<double>(0.0, (acc, m) => acc + m.score!);
      avgRating = sum / ratedItems.length;
    }

    // Highest-rated item with deterministic tie-breaker (latest completion, then A-Z)
    MediaItem? highestRated;
    int highestTieCount = 0;
    if (ratedItems.isNotEmpty) {
      final sortedRated = List<MediaItem>.from(ratedItems)
        ..sort((a, b) {
          final scoreCmp = b.score!.compareTo(a.score!);
          if (scoreCmp != 0) return scoreCmp;
          final dateCmp = b.displayDate.compareTo(a.displayDate);
          if (dateCmp != 0) return dateCmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      highestRated = sortedRated.first;
      highestTieCount = ratedItems
          .where((m) => (m.score! - highestRated!.score!).abs() < 0.001)
          .length;
    }

    // Most frequently completed media type (handle ties transparently)
    int maxTypeCount = 0;
    for (final c in countsByType.values) {
      if (c > maxTypeCount) maxTypeCount = c;
    }
    final topTypes = maxTypeCount == 0
        ? <MediaType>[]
        : MediaType.values
            .where((t) => (countsByType[t] ?? 0) == maxTypeCount)
            .toList();

    // Granularity & Time Buckets
    final granularity = resolveGranularity(window);
    final buckets = _buildTimeBuckets(
      items: filtered,
      window: window,
      granularity: granularity,
    );

    // Previous equivalent period count (matching typeFilter)
    int prevCount = 0;
    if (previousWindow != null) {
      prevCount = allCompleted.where((m) {
        if (typeFilter != null && m.type != typeFilter) return false;
        return previousWindow.contains(m.displayDate);
      }).length;
    }

    // Insights & Achievements
    final insights = _buildInsights(
      allCompleted: allCompleted,
      filtered: filtered,
      dateFiltered: dateFiltered,
      window: window,
      previousWindow: previousWindow,
      previousPeriodCount: prevCount,
      typeFilter: typeFilter,
      buckets: buckets,
      avgRating: avgRating,
      ratedItems: ratedItems,
    );

    return StatisticsSnapshot(
      preset: preset,
      activeWindow: window,
      previousWindow: previousWindow,
      typeFilter: typeFilter,
      granularity: granularity,
      totalLibraryCount: allMediaItems.length,
      totalLibraryCompletedCount: allCompleted.length,
      dateFilteredCompleted: dateFiltered,
      filteredCompleted: filtered,
      totalCompleted: filtered.length,
      countsByType: countsByType,
      dateRangeCountsByType: dateRangeCounts,
      dateRangeTotalCompleted: dateFiltered.length,
      averageRating: avgRating,
      ratedCount: ratedItems.length,
      highestRatedItem: highestRated,
      highestRatedTieCount: highestTieCount,
      topMediaTypes: topTypes,
      topMediaTypeCount: maxTypeCount,
      timeBuckets: buckets,
      previousPeriodCount: prevCount,
      insights: insights,
    );
  }

  static Map<MediaType, int> _countByType(List<MediaItem> items) {
    final map = <MediaType, int>{
      MediaType.movie: 0,
      MediaType.tvShow: 0,
      MediaType.videoGame: 0,
      MediaType.book: 0,
    };
    for (final item in items) {
      map[item.type] = (map[item.type] ?? 0) + 1;
    }
    return map;
  }

  static List<TimeBucketStat> _buildTimeBuckets({
    required List<MediaItem> items,
    required DateRangeWindow window,
    required TimeGranularity granularity,
  }) {
    final spansMultipleYears = window.start.year != window.end.year;
    final buckets = <TimeBucketStat>[];

    TimeBucketStat finalizeBucket(
      DateTime start,
      DateTime end,
      String label,
      String fullLabel,
      List<MediaItem> bucketItems,
    ) {
      final counts = _countByType(bucketItems);
      final rated = bucketItems.where((m) => m.score != null).toList();
      final avg = rated.isEmpty
          ? null
          : rated.fold<double>(0.0, (a, b) => a + b.score!) / rated.length;
      return TimeBucketStat(
        bucketStart: start,
        bucketEnd: end,
        label: label,
        fullLabel: fullLabel,
        countsByType: counts,
        totalCount: bucketItems.length,
        averageRating: avg,
        ratedCount: rated.length,
        items: bucketItems,
      );
    }

    switch (granularity) {
      case TimeGranularity.daily:
        var cursor = _startOfDay(window.start);
        final lastDay = _startOfDay(window.end);
        final axisFmt = DateFormat('MMM d');
        final fullFmt = DateFormat('EEE, MMM d, yyyy');
        while (!cursor.isAfter(lastDay)) {
          final bEnd = _endOfDay(cursor);
          final matching = items.where((m) {
            final d = m.displayDate.toLocal();
            return d.year == cursor.year &&
                d.month == cursor.month &&
                d.day == cursor.day;
          }).toList();
          buckets.add(finalizeBucket(
            cursor,
            bEnd,
            axisFmt.format(cursor),
            fullFmt.format(cursor),
            matching,
          ));
          cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
        }
        break;

      case TimeGranularity.weekly:
        final startDay = _startOfDay(window.start);
        final endDay = _startOfDay(window.end);
        var weekStart = DateTime(
          startDay.year,
          startDay.month,
          startDay.day - (startDay.weekday - 1),
        );
        final axisFmt = DateFormat('MMM d');
        final fullFmt = DateFormat('MMM d, yyyy');
        while (!weekStart.isAfter(endDay)) {
          final weekEndDay = DateTime(
            weekStart.year,
            weekStart.month,
            weekStart.day + 6,
          );
          final weekEnd = _endOfDay(weekEndDay);
          final matching = items.where((m) {
            final d = m.displayDate.toLocal();
            return !d.isBefore(weekStart) && !d.isAfter(weekEnd);
          }).toList();
          final clippedStart = weekStart.isBefore(startDay) ? startDay : weekStart;
          final clippedEnd = weekEndDay.isAfter(endDay) ? endDay : weekEndDay;
          final rangeLabel =
              '${axisFmt.format(clippedStart)} – ${fullFmt.format(clippedEnd)}';
          buckets.add(finalizeBucket(
            weekStart,
            weekEnd,
            axisFmt.format(clippedStart),
            rangeLabel,
            matching,
          ));
          weekStart = DateTime(
            weekStart.year,
            weekStart.month,
            weekStart.day + 7,
          );
        }
        break;

      case TimeGranularity.monthly:
        var monthStart = DateTime(window.start.year, window.start.month, 1);
        final endMonth = DateTime(window.end.year, window.end.month, 1);
        final axisFmt = spansMultipleYears ? DateFormat("MMM ''yy") : DateFormat('MMM');
        final fullFmt = DateFormat('MMMM yyyy');
        while (!monthStart.isAfter(endMonth)) {
          final daysInMonth =
              DateUtils.getDaysInMonth(monthStart.year, monthStart.month);
          final monthEnd = DateTime(
            monthStart.year,
            monthStart.month,
            daysInMonth,
            23,
            59,
            59,
            999,
          );
          final matching = items.where((m) {
            final d = m.displayDate.toLocal();
            return d.year == monthStart.year && d.month == monthStart.month;
          }).toList();
          buckets.add(finalizeBucket(
            monthStart,
            monthEnd,
            axisFmt.format(monthStart),
            fullFmt.format(monthStart),
            matching,
          ));
          monthStart = DateTime(monthStart.year, monthStart.month + 1, 1);
        }
        break;
    }

    return buckets;
  }

  static List<StatisticsInsight> _buildInsights({
    required List<MediaItem> allCompleted,
    required List<MediaItem> filtered,
    required List<MediaItem> dateFiltered,
    required DateRangeWindow window,
    required DateRangeWindow? previousWindow,
    required int previousPeriodCount,
    required MediaType? typeFilter,
    required List<TimeBucketStat> buckets,
    required double? avgRating,
    required List<MediaItem> ratedItems,
  }) {
    final insights = <StatisticsInsight>[];

    // 1. Period-over-period comparison (for bounded date ranges with activity)
    if (previousWindow != null &&
        (filtered.isNotEmpty || previousPeriodCount > 0)) {
      final curr = filtered.length;
      final prev = previousPeriodCount;
      final typeSuffix =
          typeFilter == null ? 'items' : mediaTypeLabel(typeFilter).toLowerCase();
      final compRange = previousWindow.formatCompactLabel();

      if (prev == 0 && curr > 0) {
        insights.add(StatisticsInsight(
          id: 'period_comparison',
          title: 'New Momentum',
          description:
              'Completed $curr $typeSuffix in this period compared to 0 in the prior window.',
          periodNote: 'Compared to $compRange',
          tone: InsightTone.positive,
        ));
      } else if (prev > 0) {
        final diff = curr - prev;
        final pct = ((diff / prev) * 100).round();
        if (diff > 0) {
          insights.add(StatisticsInsight(
            id: 'period_comparison',
            title: 'Activity Up +$pct%',
            description:
                'Completed $curr $typeSuffix vs $prev in the previous equivalent period.',
            periodNote: 'Compared to $compRange',
            tone: InsightTone.positive,
          ));
        } else if (diff < 0) {
          insights.add(StatisticsInsight(
            id: 'period_comparison',
            title: 'Activity Down ${pct.abs()}%',
            description:
                'Completed $curr $typeSuffix vs $prev in the previous equivalent period.',
            periodNote: 'Compared to $compRange',
            tone: InsightTone.warning,
          ));
        } else {
          insights.add(StatisticsInsight(
            id: 'period_comparison',
            title: 'Consistent Pace',
            description:
                'Completed $curr $typeSuffix — matching your exact pace from the prior period.',
            periodNote: 'Compared to $compRange',
            tone: InsightTone.neutral,
          ));
        }
      }
    }

    // 2. Most Active Month (in selected range, requires >= 2 distinct months and max >= 2)
    final monthCounts = <DateTime, int>{};
    for (final item in filtered) {
      final d = item.displayDate.toLocal();
      final key = DateTime(d.year, d.month, 1);
      monthCounts[key] = (monthCounts[key] ?? 0) + 1;
    }
    if (monthCounts.length >= 2) {
      final maxMonthVal =
          monthCounts.values.reduce((a, b) => a > b ? a : b);
      if (maxMonthVal >= 2) {
        final topMonths = monthCounts.entries
            .where((e) => e.value == maxMonthVal)
            .map((e) => e.key)
            .toList()
          ..sort();
        final fmt = DateFormat('MMMM yyyy');
        if (topMonths.length == 1) {
          insights.add(StatisticsInsight(
            id: 'most_active_month',
            title: 'Most Active Month',
            description:
                '${fmt.format(topMonths.first)} led the selected period with $maxMonthVal completed items.',
            periodNote: 'Within ${window.formatCompactLabel()}',
            tone: InsightTone.accent,
          ));
        } else if (topMonths.length <= 3) {
          final names = topMonths.map(fmt.format).join(' & ');
          insights.add(StatisticsInsight(
            id: 'most_active_month',
            title: 'Peak Activity Months',
            description:
                '$names tied with $maxMonthVal completions each.',
            periodNote: 'Within ${window.formatCompactLabel()}',
            tone: InsightTone.accent,
          ));
        }
      }
    }

    // 3. Most Productive Week (in selected range, requires >= 2 weeks with activity and max >= 2)
    final weekCounts = <DateTime, int>{};
    for (final item in filtered) {
      final d = _startOfDay(item.displayDate);
      final weekStart = DateTime(d.year, d.month, d.day - (d.weekday - 1));
      weekCounts[weekStart] = (weekCounts[weekStart] ?? 0) + 1;
    }
    if (weekCounts.length >= 2) {
      final maxWeekVal = weekCounts.values.reduce((a, b) => a > b ? a : b);
      if (maxWeekVal >= 2) {
        final topWeeks = weekCounts.entries
            .where((e) => e.value == maxWeekVal)
            .map((e) => e.key)
            .toList()
          ..sort();
        if (topWeeks.length == 1) {
          final ws = topWeeks.first;
          final we = DateTime(ws.year, ws.month, ws.day + 6);
          final fmt = DateFormat('MMM d');
          insights.add(StatisticsInsight(
            id: 'most_productive_week',
            title: 'Most Productive Week',
            description:
                'Completed $maxWeekVal items during ${fmt.format(ws)} – ${fmt.format(we)}, ${we.year}.',
            periodNote: 'Within ${window.formatCompactLabel()}',
            tone: InsightTone.accent,
          ));
        }
      }
    }

    // 4. All-time Monthly Personal Record (requires >= 2 items in a month across library)
    final libraryScope = typeFilter == null
        ? allCompleted
        : allCompleted.where((m) => m.type == typeFilter).toList();
    final allTimeMonthCounts = <DateTime, int>{};
    for (final item in libraryScope) {
      final d = item.displayDate.toLocal();
      final key = DateTime(d.year, d.month, 1);
      allTimeMonthCounts[key] = (allTimeMonthCounts[key] ?? 0) + 1;
    }
    if (allTimeMonthCounts.isNotEmpty) {
      final bestCount =
          allTimeMonthCounts.values.reduce((a, b) => a > b ? a : b);
      if (bestCount >= 2) {
        final bestMonths = allTimeMonthCounts.entries
            .where((e) => e.value == bestCount)
            .map((e) => e.key)
            .toList()
          ..sort((a, b) => b.compareTo(a));
        final bestLabel = DateFormat('MMM yyyy').format(bestMonths.first);
        final scopeLabel = typeFilter == null
            ? 'All-time library record'
            : 'All-time ${mediaTypeLabel(typeFilter).toLowerCase()} record';
        insights.add(StatisticsInsight(
          id: 'personal_record_month',
          title: 'Personal Monthly Record',
          description:
              '$bestCount completions in $bestLabel${bestMonths.length > 1 ? ' (tied with ${bestMonths.length - 1} other month${bestMonths.length > 2 ? 's' : ''})' : ''}.',
          periodNote: scopeLabel,
          tone: InsightTone.positive,
        ));
      }
    }

    // 5. Highest-Rated Media Type (use dateFiltered when typeFilter == null; require >= 2 types with >= 2 rated items each)
    if (typeFilter == null) {
      final ratedByType = <MediaType, List<double>>{};
      for (final item in dateFiltered) {
        if (item.score != null) {
          ratedByType.putIfAbsent(item.type, () => []).add(item.score!);
        }
      }
      final qualifiedTypes = ratedByType.entries
          .where((e) => e.value.length >= 2)
          .map((e) {
            final avg = e.value.reduce((a, b) => a + b) / e.value.length;
            return (type: e.key, avg: avg, count: e.value.length);
          })
          .toList()
        ..sort((a, b) => b.avg.compareTo(a.avg));

      if (qualifiedTypes.length >= 2) {
        final top = qualifiedTypes.first;
        final second = qualifiedTypes[1];
        if ((top.avg - second.avg).abs() >= 0.15) {
          insights.add(StatisticsInsight(
            id: 'highest_rated_type',
            title: 'Highest-Rated Media Type',
            description:
                '${mediaTypeLabel(top.type)} lead with a ${top.avg.toStringAsFixed(1)} / 10 average across ${top.count} rated items.',
            periodNote: 'Based on categories with ≥2 rated items',
            tone: InsightTone.accent,
          ));
        }
      }
    }

    // 6. Rating Trend over time (requires >= 4 rated items across >= 2 rated buckets)
    final ratedBuckets =
        buckets.where((b) => b.averageRating != null).toList();
    if (ratedItems.length >= 4 && ratedBuckets.length >= 2 && avgRating != null) {
      final sortedRated = List<MediaItem>.from(ratedItems)
        ..sort((a, b) => a.displayDate.compareTo(b.displayDate));
      final split = sortedRated.length ~/ 2;
      final earlier = sortedRated.sublist(0, split);
      final recent = sortedRated.sublist(split);
      final earlierAvg =
          earlier.fold<double>(0.0, (a, b) => a + b.score!) / earlier.length;
      final recentAvg =
          recent.fold<double>(0.0, (a, b) => a + b.score!) / recent.length;
      final delta = recentAvg - earlierAvg;

      if (delta >= 0.3) {
        insights.add(StatisticsInsight(
          id: 'rating_trend',
          title: 'Ratings Trending Upward',
          description:
              'Your average rating climbed from ${earlierAvg.toStringAsFixed(1)} to ${recentAvg.toStringAsFixed(1)} (+${delta.toStringAsFixed(1)}) in the latter half of this period.',
          periodNote: 'Across ${ratedItems.length} rated items',
          tone: InsightTone.positive,
        ));
      } else if (delta <= -0.3) {
        insights.add(StatisticsInsight(
          id: 'rating_trend',
          title: 'Ratings Trending Lower',
          description:
              'Your average rating shifted from ${earlierAvg.toStringAsFixed(1)} to ${recentAvg.toStringAsFixed(1)} (${delta.toStringAsFixed(1)}) in the latter half of this period.',
          periodNote: 'Across ${ratedItems.length} rated items',
          tone: InsightTone.warning,
        ));
      } else {
        insights.add(StatisticsInsight(
          id: 'rating_trend',
          title: 'Steady Rating Standards',
          description:
              'Your ratings stayed consistent around ${avgRating.toStringAsFixed(1)} / 10 (${earlierAvg.toStringAsFixed(1)} → ${recentAvg.toStringAsFixed(1)}).',
          periodNote: 'Across ${ratedItems.length} rated items',
          tone: InsightTone.neutral,
        ));
      }
    }

    return insights;
  }

  /// Filters and sorts completed items for the Completion History section.
  static List<MediaItem> filterAndSortHistory({
    required List<MediaItem> items,
    String searchQuery = '',
    HistoryRatingFilter ratingFilter = HistoryRatingFilter.all,
    HistorySortOption sortOption = HistorySortOption.newestFirst,
  }) {
    final trimmedQuery = searchQuery.trim().toLowerCase();
    final filtered = items.where((item) {
      if (trimmedQuery.isNotEmpty &&
          !item.title.toLowerCase().contains(trimmedQuery)) {
        return false;
      }
      switch (ratingFilter) {
        case HistoryRatingFilter.all:
          return true;
        case HistoryRatingFilter.ratedOnly:
          return item.score != null;
        case HistoryRatingFilter.unratedOnly:
          return item.score == null;
      }
    }).toList();

    filtered.sort((a, b) {
      switch (sortOption) {
        case HistorySortOption.newestFirst:
          final cmp = b.displayDate.compareTo(a.displayDate);
          if (cmp != 0) return cmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case HistorySortOption.oldestFirst:
          final cmp = a.displayDate.compareTo(b.displayDate);
          if (cmp != 0) return cmp;
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case HistorySortOption.highestRated:
          final aScore = a.score;
          final bScore = b.score;
          if (aScore == null && bScore == null) {
            return b.displayDate.compareTo(a.displayDate);
          }
          if (aScore == null) return 1; // Unrated at bottom
          if (bScore == null) return -1;
          final cmp = bScore.compareTo(aScore);
          if (cmp != 0) return cmp;
          return b.displayDate.compareTo(a.displayDate);
        case HistorySortOption.lowestRated:
          final aScore = a.score;
          final bScore = b.score;
          if (aScore == null && bScore == null) {
            return b.displayDate.compareTo(a.displayDate);
          }
          if (aScore == null) return 1; // Unrated at bottom
          if (bScore == null) return -1;
          final cmp = aScore.compareTo(bScore);
          if (cmp != 0) return cmp;
          return b.displayDate.compareTo(a.displayDate);
        case HistorySortOption.titleAsc:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      }
    });

    return filtered;
  }
}
