import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../theme/app_theme.dart';
import '../services/media_sort_service.dart';
import '../widgets/media_card.dart';
import '../widgets/fast_scroll_rail.dart';

class EntertainmentView extends StatelessWidget {
  final VibePalette palette;
  final List<MediaItem> mediaList;
  final String mediaFilter;
  final String mediaSort;
  final bool? isSortAscending;
  final bool isMediaGrid;
  final ScrollController scrollController;
  final GlobalKey activeMediaKey;
  final GlobalKey onHoldMediaKey;
  final GlobalKey finishedMediaKey;

  final ValueChanged<String> onFilterChanged;
  final ValueChanged<String> onSortChanged;
  final VoidCallback? onToggleSortDirection;
  final ValueChanged<bool> onToggleViewMode;
  final VoidCallback onAddMedia;
  final Function(MediaItem, bool) onToggleOnHold;
  final ValueChanged<MediaItem> onUpdateProgress;
  final ValueChanged<MediaItem> onEditCover;
  final ValueChanged<MediaItem> onScheduleToday;
  final ValueChanged<MediaItem> onEditNotes;
  final ValueChanged<MediaItem> onEditLabels;
  final ValueChanged<MediaItem> onEditMedia;
  final ValueChanged<String> onDeleteMedia;

  const EntertainmentView({
    super.key,
    required this.palette,
    required this.mediaList,
    required this.mediaFilter,
    required this.mediaSort,
    this.isSortAscending,
    required this.isMediaGrid,
    required this.scrollController,
    required this.activeMediaKey,
    required this.onHoldMediaKey,
    required this.finishedMediaKey,
    required this.onFilterChanged,
    required this.onSortChanged,
    this.onToggleSortDirection,
    required this.onToggleViewMode,
    required this.onAddMedia,
    required this.onToggleOnHold,
    required this.onUpdateProgress,
    required this.onEditCover,
    required this.onScheduleToday,
    required this.onEditNotes,
    required this.onEditLabels,
    required this.onEditMedia,
    required this.onDeleteMedia,
  });

  Widget _buildMediaCard(MediaItem item, {required bool isGrid}) {
    return MediaCard(
      key: ValueKey(item.id),
      item: item,
      palette: palette,
      isGrid: isGrid,
      onToggleOnHold: (val) => onToggleOnHold(item, val),
      onUpdateProgress: () => onUpdateProgress(item),
      onEditCover: () => onEditCover(item),
      onScheduleToday: () => onScheduleToday(item),
      onEditNotes: () => onEditNotes(item),
      onEditLabels: () => onEditLabels(item),
      onEditMedia: () => onEditMedia(item),
      onDelete: () => onDeleteMedia(item.id),
    );
  }

  Widget _buildSliverMediaSection(List<MediaItem> items) {
    if (isMediaGrid) {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.65,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildMediaCard(items[index], isGrid: true),
            childCount: items.length,
          ),
        ),
      );
    } else {
      return SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 20, 0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _buildMediaCard(items[index], isGrid: false),
            childCount: items.length,
          ),
        ),
      );
    }
  }

  Widget _buildSectionDivider({
    Key? key,
    required String title,
    required IconData icon,
    required int count,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 14, 20, 14),
      child: Row(
        children: [
          Icon(icon, size: 14, color: palette.accentPrimary),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
              color: palette.accentPrimary,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(
              color: palette.bgElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: palette.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Divider(
              color: palette.borderSubtle,
              thickness: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPill(String filterKey, String label) {
    final isActive = mediaFilter == filterKey;
    return InkWell(
      onTap: () => onFilterChanged(filterKey),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? palette.textMain : palette.bgElevated,
          border: Border.all(
            color: isActive ? palette.textMain : palette.borderSubtle,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isActive ? palette.bgCanvas : palette.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildCategoryPill('all', '✨ All'),
          const SizedBox(width: 6),
          _buildCategoryPill('book', '📚 Books'),
          const SizedBox(width: 6),
          _buildCategoryPill('tvShow', '📺 Series'),
          const SizedBox(width: 6),
          _buildCategoryPill('movie', '🎬 Movies'),
          const SizedBox(width: 6),
          _buildCategoryPill('videoGame', '🎮 Games'),
        ],
      ),
    );
  }

  Widget _buildControlsRow() {
    final effectiveAscending =
        isSortAscending ?? MediaSortService.defaultAscendingFor(mediaSort);
    final sortLabel = MediaSortService.labelFor(mediaSort);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            'Tracking ${mediaList.length} Items',
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: palette.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: palette.bgElevated,
                border: Border.all(color: palette.borderSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => onToggleViewMode(false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: !isMediaGrid
                            ? palette.bgSurface
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.view_agenda_outlined,
                        size: 14,
                        color: !isMediaGrid
                            ? palette.textMain
                            : palette.textDim,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => onToggleViewMode(true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isMediaGrid
                            ? palette.bgSurface
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(
                        Icons.grid_view,
                        size: 14,
                        color: isMediaGrid
                            ? palette.textMain
                            : palette.textDim,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              decoration: BoxDecoration(
                color: palette.bgElevated,
                border: Border.all(color: palette.borderSubtle),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: effectiveAscending
                        ? 'Ascending (tap to switch to descending)'
                        : 'Descending (tap to switch to ascending)',
                    child: InkWell(
                      key: const ValueKey('sort_direction_toggle'),
                      onTap: onToggleSortDirection,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(7),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              effectiveAscending
                                  ? Icons.arrow_upward_rounded
                                  : Icons.arrow_downward_rounded,
                              size: 13,
                              color: palette.accentPrimary,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              sortLabel,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textMain,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 16,
                    color: palette.borderSubtle,
                  ),
                  PopupMenuButton<String>(
                    key: const ValueKey('sort_type_menu_button'),
                    tooltip: 'Change sort type',
                    color: palette.bgElevated,
                    initialValue: mediaSort,
                    onSelected: onSortChanged,
                    padding: EdgeInsets.zero,
                    itemBuilder: (context) => MediaSortService.sortOptions.map((opt) {
                      final isSelected = opt.key == mediaSort;
                      return PopupMenuItem<String>(
                        value: opt.key,
                        height: 36,
                        child: Row(
                          children: [
                            Icon(
                              isSelected ? Icons.check : Icons.circle_outlined,
                              size: 14,
                              color: isSelected
                                  ? palette.accentPrimary
                                  : Colors.transparent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 12,
                                color: isSelected
                                    ? palette.accentPrimary
                                    : palette.textMain,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 4,
                      ),
                      child: Icon(
                        Icons.arrow_drop_down,
                        size: 16,
                        color: palette.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: onAddMedia,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: palette.accentPrimary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  '+ Add',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Center(
        child: Text(
          'No media entries found in this category.',
          style: TextStyle(
            fontSize: 12,
            color: palette.textDim,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uncompletedItems =
        mediaList.where((m) => !m.isCompleted && !m.isOnHold).toList();
    final onHoldItems =
        mediaList.where((m) => !m.isCompleted && m.isOnHold).toList();
    final finishedItems = mediaList.where((m) => m.isCompleted).toList();

    return Stack(
      children: [
        CustomScrollView(
          controller: scrollController,
          slivers: [
            // Top Controls & Category Pills
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 20, 12),
                child: Column(
                  children: [
                    _buildCategoryPills(),
                    const SizedBox(height: 12),
                    _buildControlsRow(),
                  ],
                ),
              ),
            ),

            // Empty State (if mediaList is empty)
            if (mediaList.isEmpty)
              SliverToBoxAdapter(child: _buildEmptyState())
            else ...[
              // --- UNCOMPLETED / ACTIVE SECTION ---
              if (uncompletedItems.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionDivider(
                    key: activeMediaKey,
                    title: 'Active',
                    icon: Icons.play_circle_outline,
                    count: uncompletedItems.length,
                  ),
                ),
                _buildSliverMediaSection(uncompletedItems),
              ],

              // --- ON-HOLD SECTION ---
              if (onHoldItems.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionDivider(
                    key: onHoldMediaKey,
                    title: 'On-Hold',
                    icon: Icons.pause_circle_outline,
                    count: onHoldItems.length,
                  ),
                ),
                _buildSliverMediaSection(onHoldItems),
              ],

              // --- FINISHED SECTION ---
              if (finishedItems.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: _buildSectionDivider(
                    key: finishedMediaKey,
                    title: 'Finished',
                    icon: Icons.check_circle_outline,
                    count: finishedItems.length,
                  ),
                ),
                _buildSliverMediaSection(finishedItems),
              ],

              const SliverToBoxAdapter(
                child: SizedBox(height: 16),
              ),
            ],
          ],
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          child: FastScrollRail(
            controller: scrollController,
            palette: palette,
            sections: [
              FastScrollSection(
                id: 'active',
                label: 'Active',
                icon: Icons.play_arrow_rounded,
                isEnabled: uncompletedItems.isNotEmpty,
                onTap: () {
                  scrollController.animateTo(
                    0.0,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                  );
                },
              ),
              FastScrollSection(
                id: 'onHold',
                label: 'Hold',
                icon: Icons.pause_rounded,
                isEnabled: onHoldItems.isNotEmpty,
                onTap: () {
                  if (onHoldMediaKey.currentContext != null) {
                    Scrollable.ensureVisible(
                      onHoldMediaKey.currentContext!,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      alignment: 0.05,
                    );
                  }
                },
              ),
              FastScrollSection(
                id: 'finished',
                label: 'Done',
                icon: Icons.check_circle_outline_rounded,
                isEnabled: finishedItems.isNotEmpty,
                onTap: () {
                  if (finishedMediaKey.currentContext != null) {
                    Scrollable.ensureVisible(
                      finishedMediaKey.currentContext!,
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
}
