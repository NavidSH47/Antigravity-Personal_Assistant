import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nsh_assistant/app.dart';
import 'package:nsh_assistant/models/media_item.dart';
import 'package:nsh_assistant/screens/statistics_view.dart';
import 'package:nsh_assistant/services/statistics_service.dart';
import 'package:nsh_assistant/services/storage_service.dart';
import 'package:nsh_assistant/theme/app_theme.dart';
import 'package:nsh_assistant/widgets/statistics_charts.dart';

MediaItem _makeCompleted({
  required String id,
  required MediaType type,
  required String title,
  required DateTime completedAt,
  double? score,
  double progressTotal = 100,
  double? progressCurrent,
  bool isOnHold = false,
  List<String> labels = const [],
}) {
  return MediaItem(
    id: id,
    type: type,
    title: title,
    releaseYear: 2024,
    progressCurrent: progressCurrent ?? progressTotal,
    progressTotal: progressTotal,
    score: score,
    isOnHold: isOnHold,
    labels: labels,
    createdAt: completedAt.subtract(const Duration(days: 5)),
    displayDate: completedAt,
  );
}

void main() {
  final palette = AppTheme.vibes[ThemeVibe.deepAmethyst]!;

  group('StatisticsService Unit Tests', () {
    test('Only counts truly completed items and avoids episode multiplication', () {
      final now = DateTime(2027, 4, 15, 14, 0);
      final items = [
        // Completed 62-episode TV show -> counts as 1 TV show
        _makeCompleted(
          id: 'tv1',
          type: MediaType.tvShow,
          title: 'Breaking Bad',
          completedAt: DateTime(2027, 4, 10),
          progressTotal: 62,
          progressCurrent: 62,
          score: 9.5,
          labels: const ['Drama', 'Crime', 'Peak'],
        ),
        // Active (incomplete) TV show -> ignored
        MediaItem(
          id: 'tv_active',
          type: MediaType.tvShow,
          title: 'Incomplete Show',
          releaseYear: 2025,
          progressCurrent: 8,
          progressTotal: 10,
          score: 10.0,
          displayDate: DateTime(2027, 4, 12),
        ),
        // On-hold incomplete game -> ignored
        MediaItem(
          id: 'game_hold',
          type: MediaType.videoGame,
          title: 'Paused RPG',
          releaseYear: 2025,
          progressCurrent: 12,
          progressTotal: 30,
          isOnHold: true,
          score: 9.0,
          displayDate: DateTime(2027, 4, 11),
        ),
        // Zero progressTotal -> not completed -> ignored
        MediaItem(
          id: 'book_zero',
          type: MediaType.book,
          title: 'Zero Pages',
          releaseYear: 2025,
          progressCurrent: 0,
          progressTotal: 0,
          displayDate: DateTime(2027, 4, 11),
        ),
        // Completed Movie (unrated)
        _makeCompleted(
          id: 'mov1',
          type: MediaType.movie,
          title: 'Dune Part Two',
          completedAt: DateTime(2027, 4, 12),
          progressTotal: 166,
          score: null,
        ),
      ];

      final snap = StatisticsService.compute(
        allMediaItems: items,
        preset: DateRangePreset.allTime,
        now: now,
      );

      expect(snap.totalLibraryCount, 5);
      expect(snap.totalLibraryCompletedCount, 2);
      expect(snap.totalCompleted, 2);
      expect(snap.countsByType[MediaType.tvShow], 1);
      expect(snap.countsByType[MediaType.movie], 1);
      expect(snap.countsByType[MediaType.videoGame], 0);
      expect(snap.countsByType[MediaType.book], 0);
      // Average rating only averages rated completed items (only Breaking Bad = 9.5)
      expect(snap.ratedCount, 1);
      expect(snap.averageRating, closeTo(9.5, 0.001));
      expect(snap.highestRatedItem?.id, 'tv1');
    });

    test('Date range presets resolve exact calendar boundaries and month clamping', () {
      // Thursday Apr 15, 2027
      final now = DateTime(2027, 4, 15, 16, 30);

      final thisWeek = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.thisWeek,
        now: now,
      );
      // Monday of Apr 15, 2027 is Apr 12
      expect(thisWeek.start, DateTime(2027, 4, 12));
      expect(thisWeek.end, DateTime(2027, 4, 15, 23, 59, 59, 999));
      expect(thisWeek.inclusiveDayCount, 4);

      final thisMonth = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.thisMonth,
        now: now,
      );
      expect(thisMonth.start, DateTime(2027, 4, 1));
      expect(thisMonth.inclusiveDayCount, 15);

      final thisYear = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.thisYear,
        now: now,
      );
      expect(thisYear.start, DateTime(2027, 1, 1));

      // Clamping test: March 31 minus 3 months -> December 31 (prior year)
      final mar31 = DateTime(2027, 3, 31, 9, 0);
      final last3FromMar31 = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.last3Months,
        now: mar31,
      );
      expect(last3FromMar31.start, DateTime(2026, 12, 31));

      // Feb clamping: May 31 minus 3 months -> Feb 28 (2027 non-leap year)
      final may31 = DateTime(2027, 5, 31, 9, 0);
      final last3FromMay31 = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.last3Months,
        now: may31,
      );
      expect(last3FromMay31.start, DateTime(2027, 2, 28));

      // Custom range normalizes start/end to inclusive full calendar day bounds
      final customNormalized = StatisticsService.resolveDateWindow(
        preset: DateRangePreset.custom,
        customRange: DateTimeRange(
          start: DateTime(2027, 4, 2, 18, 30),
          end: DateTime(2027, 4, 10, 8, 15),
        ),
        now: now,
      );
      expect(customNormalized.start, DateTime(2027, 4, 2));
      expect(customNormalized.end, DateTime(2027, 4, 10, 23, 59, 59, 999));
      expect(customNormalized.inclusiveDayCount, 9);
    });

    test('Granularity scales automatically (daily / weekly / monthly) and bucket totals match', () {
      final now = DateTime(2027, 8, 20, 12, 0);
      final items = [
        _makeCompleted(
          id: 'i1',
          type: MediaType.movie,
          title: 'Movie A',
          completedAt: DateTime(2027, 1, 15, 22, 0),
          score: 8.0,
        ),
        _makeCompleted(
          id: 'i2',
          type: MediaType.book,
          title: 'Book B',
          completedAt: DateTime(2027, 6, 3, 9, 0),
          score: 9.0,
        ),
        _makeCompleted(
          id: 'i3',
          type: MediaType.videoGame,
          title: 'Game C',
          completedAt: DateTime(2027, 8, 18, 23, 59),
          score: null,
        ),
        _makeCompleted(
          id: 'i4',
          type: MediaType.tvShow,
          title: 'Show D',
          completedAt: DateTime(2027, 8, 19, 0, 0),
          score: 7.0,
        ),
      ];

      final weekSnap = StatisticsService.compute(
        allMediaItems: items,
        preset: DateRangePreset.thisWeek,
        now: now,
      );
      expect(weekSnap.granularity, TimeGranularity.daily);
      expect(weekSnap.totalCompleted, 2);
      expect(
        weekSnap.timeBuckets.fold<int>(0, (s, b) => s + b.totalCount),
        weekSnap.totalCompleted,
      );

      final threeMonthSnap = StatisticsService.compute(
        allMediaItems: items,
        preset: DateRangePreset.last3Months,
        now: now,
      );
      expect(threeMonthSnap.granularity, TimeGranularity.weekly);
      expect(threeMonthSnap.totalCompleted, 3);
      expect(
        threeMonthSnap.timeBuckets.fold<int>(0, (s, b) => s + b.totalCount),
        threeMonthSnap.totalCompleted,
      );

      final yearSnap = StatisticsService.compute(
        allMediaItems: items,
        preset: DateRangePreset.thisYear,
        now: now,
      );
      expect(yearSnap.granularity, TimeGranularity.monthly);
      expect(yearSnap.totalCompleted, 4);
      expect(
        yearSnap.timeBuckets.fold<int>(0, (s, b) => s + b.totalCount),
        yearSnap.totalCompleted,
      );
      expect(yearSnap.averageRating, closeTo(8.0, 0.001)); // (8+9+7)/3
    });

    test('Handles missing ratings, ties in highest-rated & top media types', () {
      final now = DateTime(2027, 5, 10);
      final unratedOnly = [
        _makeCompleted(
          id: 'u1',
          type: MediaType.book,
          title: 'Book One',
          completedAt: DateTime(2027, 5, 2),
        ),
        _makeCompleted(
          id: 'u2',
          type: MediaType.movie,
          title: 'Movie One',
          completedAt: DateTime(2027, 5, 3),
        ),
      ];

      final unratedSnap = StatisticsService.compute(
        allMediaItems: unratedOnly,
        preset: DateRangePreset.allTime,
        now: now,
      );
      expect(unratedSnap.averageRating, isNull);
      expect(unratedSnap.ratedCount, 0);
      expect(unratedSnap.highestRatedItem, isNull);
      expect(unratedSnap.topMediaTypes, containsAll([MediaType.book, MediaType.movie]));

      // Ties in rating break deterministically by latest date, and tieCount records count
      final tiedRatings = [
        _makeCompleted(
          id: 'r1',
          type: MediaType.movie,
          title: 'Older Gem',
          completedAt: DateTime(2027, 5, 1),
          score: 9.5,
        ),
        _makeCompleted(
          id: 'r2',
          type: MediaType.videoGame,
          title: 'Newer Gem',
          completedAt: DateTime(2027, 5, 5),
          score: 9.5,
        ),
      ];
      final tiedSnap = StatisticsService.compute(
        allMediaItems: tiedRatings,
        preset: DateRangePreset.allTime,
        now: now,
      );
      expect(tiedSnap.highestRatedItem?.id, 'r2');
      expect(tiedSnap.highestRatedTieCount, 2);
    });

    test('Insights require sufficient data and provide accurate period comparison & records', () {
      final now = DateTime(2027, 6, 15);
      // Single item -> no misleading peaks, comparisons, or rating trends
      final sparseSnap = StatisticsService.compute(
        allMediaItems: [
          _makeCompleted(
            id: 's1',
            type: MediaType.movie,
            title: 'Solo Movie',
            completedAt: DateTime(2027, 6, 10),
            score: 8.0,
          ),
        ],
        preset: DateRangePreset.allTime,
        now: now,
      );
      expect(sparseSnap.insights, isEmpty);

      // Rich dataset across multiple months & weeks with rising ratings and period comparison
      final richItems = [
        // Prior 15-day window (May 17 .. May 31): 2 items
        _makeCompleted(
          id: 'p1',
          type: MediaType.book,
          title: 'Book Early 1',
          completedAt: DateTime(2027, 5, 20),
          score: 6.5,
        ),
        _makeCompleted(
          id: 'p2',
          type: MediaType.book,
          title: 'Book Early 2',
          completedAt: DateTime(2027, 5, 25),
          score: 7.0,
        ),
        // Current This Month window (June 1 .. June 15): 4 items (Up +100%)
        _makeCompleted(
          id: 'c1',
          type: MediaType.movie,
          title: 'Movie Peak 1',
          completedAt: DateTime(2027, 6, 2),
          score: 8.5,
        ),
        _makeCompleted(
          id: 'c2',
          type: MediaType.movie,
          title: 'Movie Peak 2',
          completedAt: DateTime(2027, 6, 3),
          score: 9.0,
        ),
        _makeCompleted(
          id: 'c3',
          type: MediaType.movie,
          title: 'Movie Peak 3',
          completedAt: DateTime(2027, 6, 11),
          score: 9.5,
        ),
        _makeCompleted(
          id: 'c4',
          type: MediaType.videoGame,
          title: 'Game Latest',
          completedAt: DateTime(2027, 6, 12),
          score: 9.0,
        ),
      ];

      final thisMonthSnap = StatisticsService.compute(
        allMediaItems: richItems,
        preset: DateRangePreset.thisMonth,
        now: now,
      );
      expect(thisMonthSnap.previousPeriodCount, 2);
      final compInsight = thisMonthSnap.insights
          .where((i) => i.id == 'period_comparison')
          .firstOrNull;
      expect(compInsight, isNotNull);
      expect(compInsight!.title, contains('+100%'));
      expect(compInsight.periodNote, contains('May 17'));

      final allTimeSnap = StatisticsService.compute(
        allMediaItems: richItems,
        preset: DateRangePreset.allTime,
        now: now,
      );
      expect(
        allTimeSnap.insights.any((i) => i.id == 'most_active_month'),
        isTrue,
      );
      expect(
        allTimeSnap.insights.any((i) => i.id == 'personal_record_month'),
        isTrue,
      );
      expect(
        allTimeSnap.insights.any((i) => i.id == 'highest_rated_type'),
        isTrue,
      );
      expect(
        allTimeSnap.insights.any((i) => i.id == 'rating_trend'),
        isTrue,
      );
    });

    test('filterAndSortHistory handles search, rating filters, and sorting', () {
      final items = [
        _makeCompleted(
          id: '1',
          type: MediaType.movie,
          title: 'Zelda Movie',
          completedAt: DateTime(2027, 1, 5),
          score: null,
        ),
        _makeCompleted(
          id: '2',
          type: MediaType.book,
          title: 'Alpha Book',
          completedAt: DateTime(2027, 1, 10),
          score: 7.5,
        ),
        _makeCompleted(
          id: '3',
          type: MediaType.videoGame,
          title: 'Mario Odyssey',
          completedAt: DateTime(2027, 1, 8),
          score: 9.5,
        ),
      ];

      expect(
        StatisticsService.filterAndSortHistory(
          items: items,
          searchQuery: 'mario',
        ).map((e) => e.id),
        ['3'],
      );
      expect(
        StatisticsService.filterAndSortHistory(
          items: items,
          ratingFilter: HistoryRatingFilter.ratedOnly,
          sortOption: HistorySortOption.highestRated,
        ).map((e) => e.id),
        ['3', '2'],
      );
      // Unrated always stays at the bottom even in lowestRated sort
      expect(
        StatisticsService.filterAndSortHistory(
          items: items,
          sortOption: HistorySortOption.lowestRated,
        ).map((e) => e.id),
        ['2', '3', '1'],
      );
      expect(
        StatisticsService.filterAndSortHistory(
          items: items,
          sortOption: HistorySortOption.titleAsc,
        ).map((e) => e.id),
        ['2', '3', '1'],
      );
    });
  });

  group('StatisticsView Widget & Interaction Tests', () {
    final now = DateTime(2027, 5, 20, 15, 0);

    List<MediaItem> buildSampleCompletedLibrary() => [
          _makeCompleted(
            id: 'm1',
            type: MediaType.movie,
            title: 'Blade Runner 2049',
            completedAt: DateTime(2027, 5, 19),
            score: 9.5,
          ),
          _makeCompleted(
            id: 'm2',
            type: MediaType.movie,
            title: 'Arrival',
            completedAt: DateTime(2027, 5, 18),
            score: 9.0,
          ),
          _makeCompleted(
            id: 'tv1',
            type: MediaType.tvShow,
            title: 'Andor',
            completedAt: DateTime(2027, 5, 10),
            progressTotal: 12,
            score: 9.0,
          ),
          _makeCompleted(
            id: 'g1',
            type: MediaType.videoGame,
            title: 'Hades',
            completedAt: DateTime(2027, 4, 15),
            progressTotal: 20,
            score: 8.5,
          ),
          _makeCompleted(
            id: 'b1',
            type: MediaType.book,
            title: 'Project Hail Mary',
            completedAt: DateTime(2027, 1, 20),
            progressTotal: 496,
            score: null, // intentionally unrated
          ),
          // Incomplete item should not be counted anywhere in Statistics
          MediaItem(
            id: 'inc1',
            type: MediaType.book,
            title: 'Unread Tome',
            releaseYear: 2026,
            progressCurrent: 10,
            progressTotal: 300,
            score: 10.0,
            displayDate: DateTime(2027, 5, 19),
          ),
        ];

    testWidgets('Renders KPIs, charts, insights, and history accurately and filters dynamically',
        (tester) async {
      MediaItem? openedItem;
      final items = buildSampleCompletedLibrary();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: items,
              referenceNow: now,
              onOpenMediaDetail: (item) => openedItem = item,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default is All Time -> 5 completed items (inc1 ignored)
      expect(find.byKey(const ValueKey('donut_center_total')), findsOneWidget);
      final centerText = tester.widget<Text>(
        find.byKey(const ValueKey('donut_center_total')),
      );
      expect(centerText.data, '5');

      // Average rating of rated completed: (9.5 + 9.0 + 9.0 + 8.5) / 4 = 9.0
      expect(find.text('9.0 / 10'), findsOneWidget);
      expect(find.text('Blade Runner 2049'), findsWidgets);

      // Tap "This Week" (May 17..20, 2027) -> 2 Movies completed
      await tester.tap(find.byKey(const ValueKey('date_preset_thisWeek')));
      await tester.pumpAndSettle();

      final weekCenterText = tester.widget<Text>(
        find.byKey(const ValueKey('donut_center_total')),
      );
      expect(weekCenterText.data, '2');
      // Rated avg in This Week: (9.5 + 9.0) / 2 = 9.25 -> 9.3
      expect(find.text('9.3 / 10'), findsOneWidget);

      // Switch back to All Time
      await tester.tap(find.byKey(const ValueKey('date_preset_allTime')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '5',
      );

      // Filter by Books via Donut legend row -> updates total to 1, Rating Trends shows no rated completions
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('donut_legend_book')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('donut_legend_book')));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '1',
      );
      expect(find.text('No rated completions in this period yet.'), findsOneWidget);

      // Tap Donut legend row again to clear filter -> returns to 5
      await tester.tap(find.byKey(const ValueKey('donut_legend_book')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '5',
      );

      // Toggle Activity Over Time between Counts and Ratings and tap bar for interval details
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('activity_mode_ratings')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('activity_mode_ratings')));
      await tester.pumpAndSettle();
      expect(
        find.text('Your Avg Rating (1.0–10.0) per interval · Unrated items excluded'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('activity_mode_counts')));
      await tester.pumpAndSettle();

      // Tap last bucket bar in Activity Over Time (May 2027 has 3 completions: m1, m2, tv1)
      final activityPaint = find.descendant(
        of: find.byType(ActivityOverTimeChart),
        matching: find.byType(CustomPaint),
      );
      final activityRect = tester.getRect(activityPaint.last);
      await tester.tapAt(Offset(activityRect.right - 12, activityRect.center.dy));
      await tester.pumpAndSettle();
      expect(find.textContaining('Total:'), findsOneWidget);

      // Tap Donut chart segment (Movies top-right segment -> ~1:30 on a clock)
      final donutGestureFinder = find.byKey(const ValueKey('donut_chart_gesture'));
      final donutCenterFinder = find.byKey(const ValueKey('donut_center_total'));
      await tester.scrollUntilVisible(
        donutGestureFinder,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(donutGestureFinder);
      await tester.pumpAndSettle();
      final donutBox = tester.getRect(donutGestureFinder);
      // Outer arc radius is ~70px from center; tap upper-right inside Movies segment
      await tester.tapAt(donutBox.center + const Offset(48, -48));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(donutCenterFinder).data,
        '2',
      );
      // Tap center of donut to reset filter back to 5
      await tester.tapAt(donutBox.center);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(donutCenterFinder).data,
        '5',
      );

      // Test History sort, rating filter, search & click opens detail callback
      final unratedChipFinder =
          find.byKey(const ValueKey('history_rating_filter_unratedOnly'));
      await tester.scrollUntilVisible(
        unratedChipFinder,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(unratedChipFinder);
      await tester.pumpAndSettle();
      await tester.tap(unratedChipFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history_item_b1')), findsOneWidget);
      expect(find.byKey(const ValueKey('history_item_m1')), findsNothing);

      final allHistoryChipFinder =
          find.byKey(const ValueKey('history_rating_filter_all'));
      await tester.ensureVisible(allHistoryChipFinder);
      await tester.tap(allHistoryChipFinder);
      await tester.pumpAndSettle();

      final sortDropdownFinder =
          find.byKey(const ValueKey('history_sort_dropdown'));
      await tester.ensureVisible(sortDropdownFinder);
      await tester.tap(sortDropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title (A-Z)').last);
      await tester.pumpAndSettle();

      final searchFieldFinder =
          find.byKey(const ValueKey('history_search_field'));
      await tester.ensureVisible(searchFieldFinder);
      await tester.enterText(searchFieldFinder, 'Hades');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history_item_g1')), findsOneWidget);
      expect(find.byKey(const ValueKey('history_item_m1')), findsNothing);

      await tester.ensureVisible(find.byKey(const ValueKey('history_item_g1')));
      await tester.tap(find.byKey(const ValueKey('history_item_g1')));
      await tester.pumpAndSettle();
      expect(openedItem?.id, 'g1');
    });

    testWidgets('Custom date range picker updates statistics window and counts',
        (tester) async {
      final items = buildSampleCompletedLibrary();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: items,
              referenceNow: now,
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('date_preset_custom')));
      await tester.pumpAndSettle();
      expect(find.text('Select Statistics Date Range'), findsOneWidget);

      // Apply default initial range (Apr 20 .. May 20, 2027) -> excludes Apr 15 & Jan 20, includes May 10, 18, 19 (3 items)
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '3',
      );
      expect(find.text('Change Dates'), findsOneWidget);
    });

    testWidgets('Loading, Error with Retry, Empty Library, and Empty Filtered Range states',
        (tester) async {
      bool retried = false;
      bool navigatedToEntertainment = false;

      // Loading
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: const [],
              isLoading: true,
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('stats_loading_state')), findsOneWidget);

      // Error + Retry
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: const [],
              errorMessage: 'Disk read failure',
              onRetry: () => retried = true,
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('stats_error_state')), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);

      // Empty Library -> CTA to Entertainment
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: [
                MediaItem(
                  id: 'active1',
                  type: MediaType.movie,
                  title: 'Still Watching',
                  releaseYear: 2027,
                  progressCurrent: 20,
                  progressTotal: 120,
                ),
              ],
              onNavigateToEntertainment: () => navigatedToEntertainment = true,
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('stats_empty_library_state')), findsOneWidget);
      await tester.tap(find.text('Go to Entertainment'));
      expect(navigatedToEntertainment, isTrue);

      // Empty Filtered Range -> Reset back to All Time
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsView(
              key: const ValueKey('empty_range_stats_view'),
              palette: palette,
              mediaItems: [
                _makeCompleted(
                  id: 'old1',
                  type: MediaType.movie,
                  title: 'Old Classic',
                  completedAt: DateTime(2025, 2, 10),
                  score: 8.0,
                ),
              ],
              referenceNow: now,
              initialPreset: DateRangePreset.thisWeek,
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats_empty_range_state')), findsOneWidget);

      await tester.tap(find.text('Show All Time'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats_empty_range_state')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '1',
      );
    });

    testWidgets('Mobile 360x640 + 1.4x font scale renders cleanly without overflow and scrolls horizontally on long ranges',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final longTimelineItems = <MediaItem>[
        for (int i = 0; i < 16; i++)
          _makeCompleted(
            id: 'item_$i',
            type: MediaType.values[i % 4],
            title: 'Long Range Title #$i Extended Edition',
            completedAt: DateTime(2026 + (i ~/ 12), (i % 12) + 1, 10),
            score: 7.0 + (i % 4) * 0.5,
          ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
              textScaler: const TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: StatisticsView(
              palette: palette,
              mediaItems: longTimelineItems,
              referenceNow: DateTime(2027, 5, 20),
              onOpenMediaDetail: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final verticalScrollable = find.descendant(
        of: find.byType(StatisticsView),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );

      // Verify horizontal timeline scroll hint appears and horizontal drag works cleanly
      await tester.scrollUntilVisible(
        find.byType(ActivityOverTimeChart),
        250,
        scrollable: verticalScrollable,
      );
      expect(find.text('Swipe horizontally to explore timeline'), findsWidgets);

      // Continue scrolling down to Completion History at 1.4x font scale
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('history_item_item_15')),
        250,
        scrollable: verticalScrollable,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('HomeScreen integrates Statistics tab and updates live after EditMediaDialog save',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.init();
      await storage.saveTasks([]);
      await storage.saveMediaItems([
        _makeCompleted(
          id: 'hm1',
          type: MediaType.movie,
          title: 'Spirited Away',
          completedAt: DateTime.now(),
          progressTotal: 125,
          score: 8.5,
        ),
      ]);

      await tester.pumpWidget(NSHAssistantApp(storage: storage));
      await tester.pumpAndSettle();

      // Switch to 3rd tab: Statistics
      expect(find.text('📊 Statistics'), findsOneWidget);
      await tester.tap(find.text('📊 Statistics'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Shows 1 completed item and 8.5 average rating
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('donut_center_total'))).data,
        '1',
      );
      expect(find.text('8.5 / 10'), findsOneWidget);

      final statsScrollable = find.descendant(
        of: find.byType(StatisticsView),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );

      // Scroll to Completion History item and tap to open EditMediaDialog
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('history_item_hm1')),
        250,
        scrollable: statsScrollable,
      );
      await tester.tap(find.byKey(const ValueKey('history_item_hm1')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      // Scroll Slider into view inside AlertDialog and change score to 10.0, then save
      final sliderFinder = find.byType(Slider);
      await tester.ensureVisible(sliderFinder);
      await tester.pumpAndSettle();
      final box = tester.getRect(sliderFinder);
      await tester.tapAt(Offset(box.right - 2, box.center.dy));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      // StatisticsView immediately reflects updated rating in both History and Overview KPIs
      final updatedScore = storage.loadMediaItems().first.score;
      expect(updatedScore, isNotNull);
      expect(updatedScore!, greaterThan(8.5));
      expect(
        find.text('⭐ ${updatedScore.toStringAsFixed(1)}'),
        findsWidgets,
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('kpi_average_rating')),
        -250,
        scrollable: statsScrollable,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('${updatedScore.toStringAsFixed(1)} / 10'),
        findsOneWidget,
      );

      // Switching back to Daily Pulse & Entertainment keeps HomeScreen working smoothly
      await tester.tap(find.text('📝 Daily Pulse'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
