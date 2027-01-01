import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/media_item.dart';
import '../services/rtl_detection_service.dart';
import '../services/statistics_service.dart';
import '../theme/app_theme.dart';
import '../widgets/fast_scroll_rail.dart';
import '../widgets/rtl_aware_text_field.dart';
import '../widgets/safe_cover_image.dart';
import '../widgets/statistics_charts.dart';

class StatisticsView extends StatefulWidget {
  final VibePalette palette;
  final List<MediaItem> mediaItems;
  final ValueChanged<MediaItem> onOpenMediaDetail;
  final VoidCallback? onNavigateToEntertainment;
  final ScrollController? scrollController;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final DateTime? referenceNow;
  final DateRangePreset initialPreset;
  final DateTimeRange? initialCustomRange;

  const StatisticsView({
    super.key,
    required this.palette,
    required this.mediaItems,
    required this.onOpenMediaDetail,
    this.onNavigateToEntertainment,
    this.scrollController,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
    this.referenceNow,
    this.initialPreset = DateRangePreset.allTime,
    this.initialCustomRange,
  });

  @override
  State<StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<StatisticsView>
    with AutomaticKeepAliveClientMixin {
  late ScrollController _internalScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? _internalScrollController;

  late DateRangePreset _preset;
  DateTimeRange? _customRange;
  MediaType? _typeFilter;

  HistorySortOption _historySort = HistorySortOption.newestFirst;
  HistoryRatingFilter _historyRatingFilter = HistoryRatingFilter.all;
  final TextEditingController _historySearchController = TextEditingController();
  String _historySearchQuery = '';

  late StatisticsSnapshot _snapshot;
  late List<MediaItem> _historyItems;

  final GlobalKey _overviewKey = GlobalKey();
  final GlobalKey _chartsKey = GlobalKey();
  final GlobalKey _insightsKey = GlobalKey();
  final GlobalKey _historyKey = GlobalKey();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _internalScrollController = ScrollController();
    _preset = widget.initialPreset;
    _customRange = widget.initialCustomRange;
    _recomputeAll();
  }

  @override
  void didUpdateWidget(covariant StatisticsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPreset != widget.initialPreset) {
      _preset = widget.initialPreset;
    }
    if (oldWidget.initialCustomRange != widget.initialCustomRange) {
      _customRange = widget.initialCustomRange;
    }
    // Always recompute so in-place media list mutations or updated filters stay live.
    _recomputeAll();
  }

  @override
  void dispose() {
    _internalScrollController.dispose();
    _historySearchController.dispose();
    super.dispose();
  }

  void _recomputeAll() {
    _snapshot = StatisticsService.compute(
      allMediaItems: widget.mediaItems,
      preset: _preset,
      customRange: _customRange,
      typeFilter: _typeFilter,
      now: widget.referenceNow,
    );
    _recomputeHistory();
  }

  void _recomputeHistory() {
    _historyItems = StatisticsService.filterAndSortHistory(
      items: _snapshot.filteredCompleted,
      searchQuery: _historySearchQuery,
      ratingFilter: _historyRatingFilter,
      sortOption: _historySort,
    );
  }

  void _selectPreset(DateRangePreset preset) {
    if (preset == DateRangePreset.custom) {
      _pickCustomDateRange();
      return;
    }
    setState(() {
      _preset = preset;
      _recomputeAll();
    });
  }

  void _selectTypeFilter(MediaType? type) {
    setState(() {
      _typeFilter = type;
      _recomputeAll();
    });
  }

  Future<void> _pickCustomDateRange() async {
    final now = (widget.referenceNow ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final rawDefaultStart =
        _customRange?.start ?? DateTime(today.year, today.month, today.day - 30);
    final rawDefaultEnd = _customRange?.end ?? today;
    final orderedStart =
        rawDefaultStart.isAfter(rawDefaultEnd) ? rawDefaultEnd : rawDefaultStart;
    final orderedEnd =
        rawDefaultStart.isAfter(rawDefaultEnd) ? rawDefaultStart : rawDefaultEnd;
    final firstDate = DateTime(2000, 1, 1);
    final lastDate = DateTime(now.year + 2, 12, 31);
    final clampedStart = orderedStart.isBefore(firstDate)
        ? firstDate
        : (orderedStart.isAfter(lastDate) ? lastDate : orderedStart);
    final clampedEnd = orderedEnd.isBefore(clampedStart)
        ? clampedStart
        : (orderedEnd.isAfter(lastDate) ? lastDate : orderedEnd);

    final palette = widget.palette;
    final onPrimary = MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      currentDate: today,
      initialDateRange: DateTimeRange(
        start: DateTime(clampedStart.year, clampedStart.month, clampedStart.day),
        end: DateTime(clampedEnd.year, clampedEnd.month, clampedEnd.day),
      ),
      helpText: 'Select Statistics Date Range',
      saveText: 'Apply',
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: ColorScheme.dark(
              primary: palette.accentPrimary,
              onPrimary: onPrimary,
              surface: palette.bgElevated,
              onSurface: palette.textMain,
              secondary: palette.accentPrimary,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: palette.bgElevated,
            ),
            scaffoldBackgroundColor: palette.bgCanvas,
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _customRange = picked;
        _preset = DateRangePreset.custom;
        _recomputeAll();
      });
    }
  }

  void _resetFilters() {
    setState(() {
      _preset = DateRangePreset.allTime;
      _typeFilter = null;
      _historySearchController.clear();
      _historySearchQuery = '';
      _historyRatingFilter = HistoryRatingFilter.all;
      _recomputeAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final palette = widget.palette;

    return Stack(
      children: [
        CustomScrollView(
          controller: _scrollController,
          slivers: [
            // Header & Filters
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 20, 12),
                child: _buildFilterHeader(palette),
              ),
            ),

            if (widget.isLoading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 20, 20),
                  child: _buildLoadingState(palette),
                ),
              )
            else if (widget.errorMessage != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 20, 20),
                  child: _buildErrorState(palette),
                ),
              )
            else if (_snapshot.totalLibraryCompletedCount == 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 20, 24),
                  child: _buildEmptyLibraryState(palette),
                ),
              )
            else ...[
              // Overview KPI Cards (always near the top)
              SliverToBoxAdapter(
                key: _overviewKey,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 20, 14),
                  child: _buildOverviewSection(palette),
                ),
              ),

              if (_snapshot.dateRangeTotalCompleted == 0)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 20, 24),
                    child: _buildEmptyRangeState(palette),
                  ),
                )
              else ...[
                // Charts Section (vertically stacked)
                SliverToBoxAdapter(
                  key: _chartsKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 20, 14),
                    child: _buildChartsSection(palette),
                  ),
                ),

                // Insights & Achievements
                SliverToBoxAdapter(
                  key: _insightsKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 20, 14),
                    child: _buildInsightsSection(palette),
                  ),
                ),

                // Completion History Header + Controls
                SliverToBoxAdapter(
                  key: _historyKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 20, 10),
                    child: _buildHistoryControls(palette),
                  ),
                ),

                // Completion History List / Empty Sub-filter State
                if (_historyItems.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 20, 24),
                      child: _buildEmptyHistoryState(palette),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 20, 24),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => _buildHistoryItemCard(
                          _historyItems[index],
                          palette,
                        ),
                        childCount: _historyItems.length,
                      ),
                    ),
                  ),
              ],
            ],
          ],
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          child: FastScrollRail(
            controller: _scrollController,
            palette: palette,
            sections: [
              FastScrollSection(
                id: 'overview',
                label: 'Overview',
                icon: Icons.dashboard_outlined,
                onTap: () {
                  _scrollController.animateTo(
                    0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                  );
                },
              ),
              FastScrollSection(
                id: 'charts',
                label: 'Charts',
                icon: Icons.bar_chart_rounded,
                isEnabled: _snapshot.dateRangeTotalCompleted > 0,
                onTap: () {
                  if (_chartsKey.currentContext != null) {
                    Scrollable.ensureVisible(
                      _chartsKey.currentContext!,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      alignment: 0.05,
                    );
                  }
                },
              ),
              FastScrollSection(
                id: 'history',
                label: 'History',
                icon: Icons.history_rounded,
                isEnabled: _snapshot.dateRangeTotalCompleted > 0,
                onTap: () {
                  if (_historyKey.currentContext != null) {
                    Scrollable.ensureVisible(
                      _historyKey.currentContext!,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      alignment: 0.05,
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterHeader(VibePalette palette) {
    final rangeText = _preset == DateRangePreset.allTime
        ? (_snapshot.totalLibraryCompletedCount > 0
            ? 'All Time (${_snapshot.activeWindow.formatCompactLabel()})'
            : 'All Time')
        : _snapshot.activeWindow.formatLabel();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Active Period Summary Bar
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Completion Statistics',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: palette.textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.date_range_rounded,
                            size: 13,
                            color: palette.accentPrimary,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              rangeText,
                              key: const ValueKey('stats_active_range_label'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_preset == DateRangePreset.custom)
                        InkWell(
                          onTap: _pickCustomDateRange,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: palette.bgElevated,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: palette.borderFocus),
                            ),
                            child: Text(
                              'Change Dates',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: palette.accentPrimary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (_typeFilter != null || _preset != DateRangePreset.allTime)
              TextButton.icon(
                onPressed: _resetFilters,
                style: TextButton.styleFrom(
                  foregroundColor: palette.accentPrimary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 14),
                label: const Text('Reset', style: TextStyle(fontSize: 11)),
              ),
          ],
        ),

        const SizedBox(height: 10),

        // Quick Date Range Filter Chips
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: DateRangePreset.values.map((preset) {
            final isSelected = _preset == preset;
            final label = StatisticsService.presetLabel(preset);
            final activeFg = MediaTypeTheme.contrastTextOn(
                palette.accentPrimary, palette);
            return Semantics(
              button: true,
              selected: isSelected,
              label: 'Filter date range: $label',
              child: InkWell(
                key: ValueKey('date_preset_${preset.name}'),
                onTap: () => _selectPreset(preset),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color:
                        isSelected ? palette.accentPrimary : palette.bgElevated,
                    border: Border.all(
                      color: isSelected
                          ? palette.accentPrimary
                          : palette.borderSubtle,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (preset == DateRangePreset.custom) ...[
                        Icon(
                          Icons.calendar_month_outlined,
                          size: 12,
                          color: isSelected ? activeFg : palette.textMuted,
                        ),
                        const SizedBox(width: 4),
                      ],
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
          }).toList(),
        ),

        const SizedBox(height: 8),

        // Media Type Filter Pills
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _buildMediaFilterPill(
              type: null,
              label: '✨ All',
              palette: palette,
            ),
            for (final type in MediaTypeTheme.displayOrder)
              _buildMediaFilterPill(
                type: type,
                label:
                    '${MediaTypeTheme.emojiFor(type)} ${MediaTypeTheme.labelFor(type)}',
                palette: palette,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildMediaFilterPill({
    required MediaType? type,
    required String label,
    required VibePalette palette,
  }) {
    final isSelected = _typeFilter == type;
    final activeColor =
        type != null ? MediaTypeTheme.colorFor(type) : palette.textMain;
    final activeFg = MediaTypeTheme.contrastTextOn(activeColor, palette);

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Filter media type: $label',
      child: InkWell(
        key: ValueKey('stats_type_filter_${type?.name ?? 'all'}'),
        onTap: () => _selectTypeFilter(
          isSelected && type != null ? null : type,
        ),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : palette.bgElevated,
            border: Border.all(
              color: isSelected ? activeColor : palette.borderSubtle,
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isSelected ? activeFg : palette.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverviewSection(VibePalette palette) {
    final snap = _snapshot;

    // Build delta subtitle for Total Completed when bounded period exists
    String totalSubtitle;
    if (snap.previousWindow != null) {
      final diff = snap.totalCompleted - snap.previousPeriodCount;
      final prefix = diff > 0 ? '+' : '';
      totalSubtitle =
          '$prefix$diff vs prior ${snap.previousWindow!.inclusiveDayCount}d (${snap.previousPeriodCount})';
    } else {
      totalSubtitle = '${snap.totalLibraryCount} total in library';
    }

    // Build Average Rating card strings
    final avgValue = snap.averageRating != null
        ? '${snap.averageRating!.toStringAsFixed(1)} / 10'
        : '—';
    final avgSubtitle = snap.ratedCount > 0
        ? 'Across ${snap.ratedCount} rated'
        : 'No rated items';

    // Build Highest-Rated card strings
    final bestItem = snap.highestRatedItem;
    final bestValue = bestItem != null
        ? bestItem.title
        : '—';
    final bestSubtitle = bestItem != null
        ? '${MediaTypeTheme.emojiFor(bestItem.type)} ⭐ ${bestItem.score!.toStringAsFixed(1)}${snap.highestRatedTieCount > 1 ? ' (+${snap.highestRatedTieCount - 1} tied)' : ''}'
        : 'No rated items';

    // Build Most Frequent Type card strings
    String topTypeValue;
    String topTypeSubtitle;
    if (snap.topMediaTypes.isEmpty) {
      topTypeValue = '—';
      topTypeSubtitle = 'No completions';
    } else if (snap.topMediaTypes.length == 1) {
      final top = snap.topMediaTypes.first;
      topTypeValue =
          '${MediaTypeTheme.emojiFor(top)} ${MediaTypeTheme.labelFor(top)}';
      topTypeSubtitle = '${snap.topMediaTypeCount} completed';
    } else {
      topTypeValue = snap.topMediaTypes
          .map((t) => MediaTypeTheme.labelFor(t))
          .join(' & ');
      topTypeSubtitle = 'Tied at ${snap.topMediaTypeCount} each';
    }

    final primaryCards = [
      _OverviewCardData(
        key: const ValueKey('kpi_total_completed'),
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF10B981),
        label: 'Total Completed',
        value: '${snap.totalCompleted}',
        subtitle: totalSubtitle,
      ),
      _OverviewCardData(
        key: const ValueKey('kpi_average_rating'),
        icon: Icons.star_rounded,
        iconColor: palette.accentPrimary,
        label: 'Average Rating',
        value: avgValue,
        subtitle: avgSubtitle,
      ),
      _OverviewCardData(
        key: const ValueKey('kpi_highest_rated'),
        icon: Icons.workspace_premium_rounded,
        iconColor: const Color(0xFFFBBF24),
        label: 'Highest Rated',
        value: bestValue,
        subtitle: bestSubtitle,
        onTap: bestItem != null ? () => widget.onOpenMediaDetail(bestItem) : null,
      ),
      _OverviewCardData(
        key: const ValueKey('kpi_most_frequent_type'),
        icon: Icons.local_fire_department_rounded,
        iconColor: snap.topMediaTypes.length == 1
            ? MediaTypeTheme.colorFor(snap.topMediaTypes.first)
            : palette.accentPrimary,
        label: 'Most Completed',
        value: topTypeValue,
        subtitle: topTypeSubtitle,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 640;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Primary KPI Cards (2-col on mobile, 4-col on desktop; IntrinsicHeight prevents overflow)
            if (isWide)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < primaryCards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _buildPrimaryKpiCard(primaryCards[i], palette),
                      ),
                    ],
                  ],
                ),
              )
            else ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                        child: _buildPrimaryKpiCard(primaryCards[0], palette)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildPrimaryKpiCard(primaryCards[1], palette)),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                        child: _buildPrimaryKpiCard(primaryCards[2], palette)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: _buildPrimaryKpiCard(primaryCards[3], palette)),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 8),

            // Per-Media-Type Count Breakdown Cards
            if (isWide)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0;
                        i < MediaTypeTheme.displayOrder.length;
                        i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _buildMediaCountCard(
                          MediaTypeTheme.displayOrder[i],
                          snap.countsByType[MediaTypeTheme.displayOrder[i]] ?? 0,
                          palette,
                        ),
                      ),
                    ],
                  ],
                ),
              )
            else ...[
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildMediaCountCard(
                        MediaType.movie,
                        snap.countsByType[MediaType.movie] ?? 0,
                        palette,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMediaCountCard(
                        MediaType.tvShow,
                        snap.countsByType[MediaType.tvShow] ?? 0,
                        palette,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildMediaCountCard(
                        MediaType.videoGame,
                        snap.countsByType[MediaType.videoGame] ?? 0,
                        palette,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMediaCountCard(
                        MediaType.book,
                        snap.countsByType[MediaType.book] ?? 0,
                        palette,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildPrimaryKpiCard(_OverviewCardData data, VibePalette palette) {
    final card = Container(
      key: data.key,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        border: Border.all(color: palette.borderSubtle),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 15, color: data.iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data.value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: palette.textMain,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            data.subtitle,
            style: TextStyle(
              fontSize: 10,
              color: palette.textMuted.withValues(alpha: 0.85),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    if (data.onTap == null) return card;
    return InkWell(
      onTap: data.onTap,
      borderRadius: BorderRadius.circular(14),
      child: card,
    );
  }

  Widget _buildMediaCountCard(
    MediaType type,
    int count,
    VibePalette palette,
  ) {
    final color = MediaTypeTheme.colorFor(type);
    final label = MediaTypeTheme.labelFor(type);
    final isSelected = _typeFilter == type;
    final isDimmed = _typeFilter != null && !isSelected;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label completed: $count. Tap to filter.',
      child: InkWell(
        key: ValueKey('kpi_count_${type.name}'),
        onTap: () => _selectTypeFilter(isSelected ? null : type),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: isDimmed ? 0.5 : 1.0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected
                  ? color.withValues(alpha: 0.14)
                  : palette.bgElevated,
              border: Border.all(
                color: isSelected ? color : palette.borderSubtle,
                width: isSelected ? 1.5 : 1.0,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    MediaTypeTheme.iconFor(type),
                    size: 16,
                    color: color,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: palette.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: palette.textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChartsSection(VibePalette palette) {
    final snap = _snapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Chart A: Completed Items by Media Type (Donut)
        _buildSectionCard(
          palette: palette,
          icon: Icons.donut_large_rounded,
          title: 'Completed by Media Type',
          subtitle: 'Tap a segment or category row to filter statistics',
          child: MediaTypeDonutChart(
            palette: palette,
            dateRangeCountsByType: snap.dateRangeCountsByType,
            dateRangeTotal: snap.dateRangeTotalCompleted,
            filteredTotal: snap.totalCompleted,
            selectedType: _typeFilter,
            onSelectType: _selectTypeFilter,
          ),
        ),

        const SizedBox(height: 12),

        // Chart B: Activity Over Time (Stacked Bar + Counts/Ratings Toggle)
        _buildSectionCard(
          palette: palette,
          icon: Icons.stacked_bar_chart_rounded,
          title: 'Activity Over Time',
          subtitle: 'Automatically adjusts granularity for your date range',
          child: ActivityOverTimeChart(
            palette: palette,
            buckets: snap.timeBuckets,
            granularity: snap.granularity,
            activeTypeFilter: _typeFilter,
          ),
        ),

        const SizedBox(height: 12),

        // Chart C: Rating Trends
        _buildSectionCard(
          palette: palette,
          icon: Icons.show_chart_rounded,
          title: 'Rating Trends',
          subtitle: 'Average user score per interval vs. overall period average',
          child: RatingTrendsChart(
            palette: palette,
            buckets: snap.timeBuckets,
            overallAverage: snap.averageRating,
            ratedCount: snap.ratedCount,
          ),
        ),
      ],
    );
  }

  Widget _buildInsightsSection(VibePalette palette) {
    final insights = _snapshot.insights;

    return _buildSectionCard(
      palette: palette,
      icon: Icons.auto_awesome_rounded,
      title: 'Insights & Achievements',
      subtitle: 'Patterns backed by your actual completion & rating data',
      child: insights.isEmpty
          ? Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.bgSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 18,
                    color: palette.accentPrimary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Complete and rate a few more items across multiple dates to unlock comparisons, trends, and personal records.',
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textMuted,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < insights.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _buildInsightTile(insights[i], palette),
                ],
              ],
            ),
    );
  }

  Widget _buildInsightTile(StatisticsInsight insight, VibePalette palette) {
    final Color toneColor;
    final IconData icon;
    switch (insight.tone) {
      case InsightTone.positive:
        toneColor = const Color(0xFF10B981);
        icon = insight.id == 'personal_record_month'
            ? Icons.emoji_events_rounded
            : Icons.trending_up_rounded;
        break;
      case InsightTone.warning:
        toneColor = const Color(0xFFF59E0B);
        icon = Icons.trending_down_rounded;
        break;
      case InsightTone.neutral:
        toneColor = const Color(0xFF38BDF8);
        icon = Icons.balance_rounded;
        break;
      case InsightTone.accent:
        toneColor = palette.accentPrimary;
        icon = insight.id.contains('month') || insight.id.contains('week')
            ? Icons.calendar_month_rounded
            : Icons.workspace_premium_rounded;
        break;
    }

    return Container(
      key: ValueKey('insight_${insight.id}'),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: palette.bgSurface,
        border: Border.all(color: palette.borderSubtle),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: toneColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 17, color: toneColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: palette.textMain,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  insight.description,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textMuted,
                    height: 1.35,
                  ),
                ),
                if (insight.periodNote != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    insight.periodNote!,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: toneColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryControls(VibePalette palette) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        border: Border.all(color: palette.borderSubtle),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded,
                      size: 17, color: palette.accentPrimary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Completion History',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: palette.textMain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.bgSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Text(
                      '${_historyItems.length}',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<HistorySortOption>(
                  key: const ValueKey('history_sort_dropdown'),
                  value: _historySort,
                  dropdownColor: palette.bgElevated,
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.textMain,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: HistorySortOption.newestFirst,
                      child: Text('Newest First'),
                    ),
                    DropdownMenuItem(
                      value: HistorySortOption.oldestFirst,
                      child: Text('Oldest First'),
                    ),
                    DropdownMenuItem(
                      value: HistorySortOption.highestRated,
                      child: Text('Highest Rated'),
                    ),
                    DropdownMenuItem(
                      value: HistorySortOption.lowestRated,
                      child: Text('Lowest Rated'),
                    ),
                    DropdownMenuItem(
                      value: HistorySortOption.titleAsc,
                      child: Text('Title (A-Z)'),
                    ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _historySort = val;
                        _recomputeHistory();
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          RtlAwareTextField(
            key: const ValueKey('history_search_field'),
            controller: _historySearchController,
            style: TextStyle(fontSize: 12, color: palette.textMain),
            decoration: InputDecoration(
              hintText: 'Search completed titles...',
              hintStyle: TextStyle(
                fontSize: 12,
                color: palette.textMuted.withValues(alpha: 0.6),
              ),
              prefixIcon:
                  Icon(Icons.search, size: 16, color: palette.textMuted),
              suffixIcon: _historySearchQuery.isNotEmpty
                  ? IconButton(
                      icon: Icon(Icons.close,
                          size: 16, color: palette.textMuted),
                      tooltip: 'Clear search',
                      onPressed: () {
                        _historySearchController.clear();
                        setState(() {
                          _historySearchQuery = '';
                          _recomputeHistory();
                        });
                      },
                    )
                  : null,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              filled: true,
              fillColor: palette.bgSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: palette.borderSubtle),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: palette.borderSubtle),
              ),
            ),
            onChanged: (val) {
              setState(() {
                _historySearchQuery = val;
                _recomputeHistory();
              });
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildRatingFilterChip(
                filter: HistoryRatingFilter.all,
                label: 'All Items',
                palette: palette,
              ),
              _buildRatingFilterChip(
                filter: HistoryRatingFilter.ratedOnly,
                label: '⭐ Rated Only',
                palette: palette,
              ),
              _buildRatingFilterChip(
                filter: HistoryRatingFilter.unratedOnly,
                label: 'Unrated',
                palette: palette,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRatingFilterChip({
    required HistoryRatingFilter filter,
    required String label,
    required VibePalette palette,
  }) {
    final isSelected = _historyRatingFilter == filter;
    final activeFg = MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette);
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Filter completion history: $label',
      child: InkWell(
        key: ValueKey('history_rating_filter_${filter.name}'),
        onTap: () {
          setState(() {
            _historyRatingFilter = filter;
            _recomputeHistory();
          });
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? palette.accentPrimary : palette.bgSurface,
            border: Border.all(
              color: isSelected ? palette.accentPrimary : palette.borderSubtle,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isSelected ? activeFg : palette.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryItemCard(MediaItem item, VibePalette palette) {
    final typeColor = MediaTypeTheme.colorFor(item.type);
    final dateStr = DateFormat('MMM d, yyyy').format(item.displayDate.toLocal());
    final titleDir = RtlDetectionService.resolveDirection(item.title);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label:
            '${item.title}, ${MediaTypeTheme.labelFor(item.type, plural: false)}, completed $dateStr${item.score != null ? ', rated ${item.score!.toStringAsFixed(1)} out of 10' : ', unrated'}',
        child: InkWell(
          key: ValueKey('history_item_${item.id}'),
          onTap: () => widget.onOpenMediaDetail(item),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: palette.bgElevated,
              border: Border.all(color: palette.borderSubtle),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                // Mini cover thumbnail
                Container(
                  width: 42,
                  height: 56,
                  decoration: BoxDecoration(
                    color: palette.bgSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: (item.coverUrl != null &&
                          item.coverUrl!.trim().isNotEmpty)
                      ? SafeCoverImage(
                          url: item.coverUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 120,
                          cacheHeight: 160,
                          errorBuilder: (_, _, _) => Center(
                            child: Text(
                              item.iconEmoji,
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                        )
                      : Center(
                          child: Text(
                            item.iconEmoji,
                            style: const TextStyle(fontSize: 20),
                          ),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        textDirection: titleDir,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: palette.textMain,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: typeColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: typeColor.withValues(alpha: 0.45)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  MediaTypeTheme.iconFor(item.type),
                                  size: 11,
                                  color: typeColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    MediaTypeTheme.labelFor(item.type,
                                        plural: false),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: typeColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.event_available_rounded,
                                  size: 12, color: palette.textMuted),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  dateStr,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (item.score != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: item.scoreGradient),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '⭐ ${item.score!.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: palette.bgSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: palette.borderSubtle),
                        ),
                        child: Text(
                          'Unrated',
                          style: TextStyle(
                            fontSize: 10,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: palette.textMuted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required VibePalette palette,
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        border: Border.all(color: palette.borderSubtle),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: palette.accentPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: palette.textMain,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: palette.textMuted.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildLoadingState(VibePalette palette) {
    return Container(
      key: const ValueKey('stats_loading_state'),
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          CircularProgressIndicator(color: palette.accentPrimary),
          const SizedBox(height: 14),
          Text(
            'Calculating completion statistics...',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(VibePalette palette) {
    return Container(
      key: const ValueKey('stats_error_state'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x66EF4444)),
      ),
      child: Column(
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 32, color: Color(0xFFEF4444)),
          const SizedBox(height: 10),
          Text(
            'Unable to Load Statistics',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: palette.textMain,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.errorMessage!,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: palette.textMuted),
          ),
          if (widget.onRetry != null) ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: widget.onRetry,
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accentPrimary,
                foregroundColor:
                    MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette),
              ),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyLibraryState(VibePalette palette) {
    return Container(
      key: const ValueKey('stats_empty_library_state'),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(Icons.insights_rounded, size: 40, color: palette.accentPrimary),
          const SizedBox(height: 12),
          Text(
            'No Completed Items Yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: palette.textMain,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Items in your Entertainment library count toward statistics once they reach 100% completion. Mark a movie, series, game, or book finished to see your charts and trends.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: palette.textMuted,
              height: 1.4,
            ),
          ),
          if (widget.onNavigateToEntertainment != null) ...[
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: widget.onNavigateToEntertainment,
              style: ElevatedButton.styleFrom(
                backgroundColor: palette.accentPrimary,
                foregroundColor:
                    MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette),
              ),
              icon: const Icon(Icons.movie_filter_rounded, size: 16),
              label: const Text(
                'Go to Entertainment',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyRangeState(VibePalette palette) {
    return Container(
      key: const ValueKey('stats_empty_range_state'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_rounded, size: 32, color: palette.textMuted),
          const SizedBox(height: 10),
          Text(
            'No Completions in This Period',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: palette.textMain,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'You have ${_snapshot.totalLibraryCompletedCount} completed item${_snapshot.totalLibraryCompletedCount == 1 ? '' : 's'} outside ${StatisticsService.presetLabel(_preset).toLowerCase()}.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: palette.textMuted),
          ),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _resetFilters,
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.accentPrimary,
              foregroundColor:
                  MediaTypeTheme.contrastTextOn(palette.accentPrimary, palette),
            ),
            child: const Text(
              'Show All Time',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyHistoryState(VibePalette palette) {
    final hasSubFilter = _historySearchQuery.isNotEmpty ||
        _historyRatingFilter != HistoryRatingFilter.all;
    final emptyMessage = (!hasSubFilter && _typeFilter != null)
        ? 'No ${MediaTypeTheme.labelFor(_typeFilter!).toLowerCase()} completed in this period.'
        : 'No matching items in Completion History.';

    return Container(
      key: const ValueKey('stats_empty_history_state'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.bgElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: [
          Text(
            emptyMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.textMuted,
            ),
          ),
          if (hasSubFilter || _typeFilter != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                if (hasSubFilter) {
                  _historySearchController.clear();
                  setState(() {
                    _historySearchQuery = '';
                    _historyRatingFilter = HistoryRatingFilter.all;
                    _recomputeHistory();
                  });
                } else {
                  _selectTypeFilter(null);
                }
              },
              child: Text(
                hasSubFilter ? 'Clear History Filters' : 'Show All Media Types',
                style: TextStyle(color: palette.accentPrimary),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverviewCardData {
  final Key key;
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String subtitle;
  final VoidCallback? onTap;

  const _OverviewCardData({
    required this.key,
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.subtitle,
    this.onTap,
  });
}
