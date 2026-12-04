import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/media_item.dart';
import '../services/wikipedia_service.dart';
import '../theme/app_theme.dart';
import 'safe_cover_image.dart';

class MediaCard extends StatefulWidget {
  final MediaItem item;
  final VibePalette palette;
  final bool isGrid;
  final Function(bool) onToggleOnHold;
  final VoidCallback onUpdateProgress;
  final VoidCallback onEditCover;
  final VoidCallback onScheduleToday;
  final VoidCallback onEditNotes;
  final VoidCallback onEditLabels;
  final VoidCallback? onEditMedia;
  final VoidCallback? onDelete;
  final Future<WikipediaLookupResult?> Function(MediaItem item)? wikipediaResolver;
  final Future<bool> Function(Uri uri)? urlLauncher;

  const MediaCard({
    super.key,
    required this.item,
    required this.palette,
    this.isGrid = false,
    required this.onToggleOnHold,
    required this.onUpdateProgress,
    required this.onEditCover,
    required this.onScheduleToday,
    required this.onEditNotes,
    required this.onEditLabels,
    this.onEditMedia,
    this.onDelete,
    this.wikipediaResolver,
    this.urlLauncher,
  });

  @override
  State<MediaCard> createState() => _MediaCardState();
}

class _MediaCardState extends State<MediaCard> {
  bool _isNotesExpanded = false;
  bool _isOpeningWikipedia = false;

  MediaItem get item => widget.item;
  VibePalette get palette => widget.palette;
  bool get isGrid => widget.isGrid;
  Function(bool) get onToggleOnHold => widget.onToggleOnHold;
  VoidCallback get onUpdateProgress => widget.onUpdateProgress;
  VoidCallback get onEditCover => widget.onEditCover;
  VoidCallback get onScheduleToday => widget.onScheduleToday;
  VoidCallback get onEditNotes => widget.onEditNotes;
  VoidCallback get onEditLabels => widget.onEditLabels;
  VoidCallback? get onEditMedia => widget.onEditMedia;
  VoidCallback? get onDelete => widget.onDelete;

  @override
  void didUpdateWidget(covariant MediaCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _isNotesExpanded = false;
      _isOpeningWikipedia = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isGrid) {
      return _buildGridCard(context);
    }
    return _buildListCard(context);
  }

  // --- LIST VIEW CARD (Separated Top & Bottom Layout) ---
  Widget _buildListCard(BuildContext context) {
    final isDone = item.isCompleted;
    final Color borderColor;
    final double borderWidth;
    if (isDone) {
      borderColor = const Color(0x8010B981);
      borderWidth = 1.5;
    } else if (item.isOnHold) {
      borderColor = const Color(0x66F59E0B);
      borderWidth = 1.5;
    } else {
      borderColor = palette.borderSubtle;
      borderWidth = 1.0;
    }

    final Color cardBg = isDone
        ? Color.alphaBlend(const Color(0x0F10B981), palette.bgElevated)
        : palette.bgElevated;

    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        onEditMedia?.call();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: cardBg,
          border: Border.all(
            color: borderColor,
            width: borderWidth,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          // TOP SECTION: Cover on left, Title & Year & Delete & Labels on right
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover Box (4:3 aspect ratio: 75x100 = 3:4 portrait poster, cropped not stretched)
              _buildCoverBox(context: context, width: 75, height: 100),
              const SizedBox(width: 12),

              // Title, Year, Delete, and Labels
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title & Year & Delete
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildTitleLink(
                            context,
                            fontSize: 14,
                            maxLines: 2,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${item.iconEmoji} ${item.releaseYear}',
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.textDim,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatDisplayDate(item.displayDate),
                              style: TextStyle(
                                fontSize: 9,
                                color: palette.textDim,
                              ),
                            ),
                          ],
                        ),
                        if (onDelete != null) ...[
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 18),
                            color: palette.textDim,
                            hoverColor: const Color(0x33EF4444),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Remove Media',
                            onPressed: () => _confirmDelete(context),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 6),

                    // Labels
                    InkWell(
                      onTap: onEditLabels,
                      borderRadius: BorderRadius.circular(4),
                      child: item.labels.isNotEmpty
                          ? Wrap(
                              spacing: 4,
                              runSpacing: 3,
                              children: [
                                ...item.labels.map((l) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.06),
                                      border: Border.all(color: palette.borderSubtle),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      l,
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                  );
                                }),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: palette.borderSubtle),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '🏷️ Edit',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: palette.accentPrimary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(
                                '🏷️ + Add labels...',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: palette.textDim.withValues(alpha: 0.45),
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // UNDER COVER: Description Box (Personal Notes)
          _buildDescriptionBox(context),

          const SizedBox(height: 8),

          // UNDER COVER: Score Badge & Progress Section
          Row(
            children: [
              _buildScoreBadge(),
              const SizedBox(width: 10),
              Expanded(child: _buildProgressSection()),
            ],
          ),

          const SizedBox(height: 8),

          // UNDER COVER: Foot Action Buttons Box (Schedule + Hold)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (item.isCompleted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x1A10B981),
                    border: Border.all(color: const Color(0x6610B981)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle,
                        size: 11,
                        color: Color(0xFF10B981),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Finished',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                )
              else
                InkWell(
                  onTap: onScheduleToday,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.borderSubtle),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today,
                          size: 11,
                          color: palette.accentPrimary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Schedule Today',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: palette.accentPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (!item.isCompleted)
                InkWell(
                  onTap: () => onToggleOnHold(!item.isOnHold),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: Checkbox(
                          value: item.isOnHold,
                          onChanged: (val) =>
                              onToggleOnHold(val ?? false),
                          activeColor: const Color(0xFFF59E0B),
                          side: BorderSide(
                            color: palette.textDim,
                            width: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Hold',
                        style: TextStyle(
                          fontSize: 11,
                          color: item.isOnHold
                              ? const Color(0xFFFBBF24)
                              : palette.textDim,
                          fontWeight: item.isOnHold
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ],
      ),
    ),
  );
  }

  // --- GRID VIEW CARD (2-Column Poster-first) ---
  Widget _buildGridCard(BuildContext context) {
    final isDone = item.isCompleted;
    final Color borderColor;
    final double borderWidth;
    if (isDone) {
      borderColor = const Color(0x8010B981);
      borderWidth = 1.5;
    } else if (item.isOnHold) {
      borderColor = const Color(0x66F59E0B);
      borderWidth = 1.5;
    } else {
      borderColor = palette.borderSubtle;
      borderWidth = 1.0;
    }

    final Color cardBg = isDone
        ? Color.alphaBlend(const Color(0x0F10B981), palette.bgElevated)
        : palette.bgElevated;

    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        onEditMedia?.call();
      },
      child: Container(
        decoration: BoxDecoration(
          color: cardBg,
          border: Border.all(
            color: borderColor,
            width: borderWidth,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Poster Cover Box on top
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: _buildCoverBox(
                    context: context,
                    width: double.infinity,
                    height: double.infinity,
                  ),
                ),
                if (onDelete != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: InkWell(
                      onTap: () => _confirmDelete(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.delete_outline,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Title & Year & Date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _buildTitleLink(
                  context,
                  fontSize: 12,
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 4),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.iconEmoji} ${item.releaseYear}',
                    style: TextStyle(fontSize: 10, color: palette.textDim),
                  ),
                  Text(
                    _formatDisplayDate(item.displayDate),
                    style: TextStyle(fontSize: 9, color: palette.textDim),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 4),

          // Score Badge
          _buildScoreBadge(),

          const SizedBox(height: 6),

          // Progress
          _buildProgressSection(),

          const SizedBox(height: 6),

          // Action row 1: Schedule + Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (item.isCompleted)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0x1A10B981),
                    border: Border.all(color: const Color(0x6610B981)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, size: 9, color: Color(0xFF10B981)),
                      SizedBox(width: 3),
                      Text(
                        'Finished',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                )
              else
                InkWell(
                  onTap: onScheduleToday,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      border: Border.all(color: palette.borderSubtle),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.calendar_today, size: 9, color: palette.accentPrimary),
                        const SizedBox(width: 3),
                        Text(
                          'Schedule',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: palette.accentPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              InkWell(
                onTap: onEditLabels,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.bgSurface,
                    border: Border.all(color: palette.borderSubtle),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🏷️', style: TextStyle(fontSize: 8)),
                      const SizedBox(width: 2),
                      Text(
                        item.labels.isEmpty ? 'Labels' : '${item.labels.length}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          if (!item.isCompleted) ...[
            const SizedBox(height: 5),
            // Action row 2: Hold
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                onTap: () => onToggleOnHold(!item.isOnHold),
                child: Text(
                  item.isOnHold ? '⏸ On-hold' : '▶ Active',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: item.isOnHold
                        ? const Color(0xFFFBBF24)
                        : palette.accentPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
  }

  void _showFullScreenCover(BuildContext context) {
    if (item.coverUrl == null || item.coverUrl!.trim().isEmpty) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Tap outside to dismiss
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(ctx),
              child: const SizedBox.expand(),
            ),
            // Full size InteractiveViewer with zoom and pan
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: SafeCoverImage(
                  url: item.coverUrl!,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            // Top Bar: Title & Close Button
            Positioned(
              top: MediaQuery.of(ctx).padding.top + 8,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(
                            color: Colors.black87,
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(ctx),
                      tooltip: 'Close',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverBox({
    required BuildContext context,
    required double width,
    required double height,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            palette.bgSurface,
            palette.bgElevated,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          GestureDetector(
            key: const ValueKey('media_cover_click'),
            behavior: HitTestBehavior.opaque,
            onTap: (item.coverUrl != null && item.coverUrl!.isNotEmpty)
                ? () => _showFullScreenCover(context)
                : null,
            child: (item.coverUrl != null && item.coverUrl!.isNotEmpty)
                ? SafeCoverImage(
                    url: item.coverUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: 300,
                    cacheHeight: 450,
                    errorBuilder: (context, error, stackTrace) =>
                        _buildPlaceholderEmoji(),
                  )
                : _buildPlaceholderEmoji(),
          ),

          // Hover / Tap "Edit Cover" Overlay
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: InkWell(
              onTap: onEditCover,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 3),
                color: const Color(0xA6000000),
                child: const Text(
                  'Edit Cover',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 8,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),

          // 100% Completed "Done" Badge on Cover
          if (item.isCompleted)
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xD9059669),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check, size: 9, color: Colors.white),
                    SizedBox(width: 2),
                    Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (item.isOnHold)
            Positioned(
              top: 4,
              left: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xD9D97706),
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.pause, size: 9, color: Colors.white),
                    SizedBox(width: 2),
                    Text(
                      'On-Hold',
                      style: TextStyle(
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderEmoji() {
    return Center(
      child: Text(
        item.iconEmoji,
        style: const TextStyle(fontSize: 28),
      ),
    );
  }

  Widget _buildDescriptionBox(BuildContext context) {
    final hasNotes = item.personalNotes != null &&
        item.personalNotes!.trim().isNotEmpty;

    if (!hasNotes) {
      return InkWell(
        onTap: onEditNotes,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.2),
            border: Border(
              left: BorderSide(
                color: palette.accentPrimary,
                width: 3,
              ),
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '📝 + Add personal description/notes...',
            style: TextStyle(
              fontSize: 11,
              fontStyle: FontStyle.italic,
              color: palette.textDim.withValues(alpha: 0.45),
            ),
          ),
        ),
      );
    }

    final rawText = item.personalNotes!.trim();
    final displayText = '📝 $rawText';
    final notesStyle = TextStyle(
      fontSize: 11,
      fontStyle: FontStyle.italic,
      color: palette.textMuted,
      height: 1.35,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Measure whether text exceeds 3 lines on the current layout
        final tp = TextPainter(
          text: TextSpan(text: displayText, style: notesStyle),
          textDirection: Directionality.of(context),
          maxLines: 3,
        )..layout(maxWidth: constraints.maxWidth > 40 ? constraints.maxWidth - 36 : constraints.maxWidth);

        final exceedsThreeLines = tp.didExceedMaxLines;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.2),
            border: Border(
              left: BorderSide(
                color: palette.accentPrimary,
                width: 3,
              ),
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: exceedsThreeLines
                          ? () => setState(() => _isNotesExpanded = !_isNotesExpanded)
                          : onEditNotes,
                      borderRadius: BorderRadius.circular(4),
                      child: Text(
                        displayText,
                        style: notesStyle,
                        maxLines: _isNotesExpanded ? null : 3,
                        overflow: _isNotesExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    key: const ValueKey('edit_notes_icon_btn'),
                    onTap: onEditNotes,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Tooltip(
                        message: 'Edit notes',
                        child: Icon(
                          Icons.edit_outlined,
                          size: 14,
                          color: palette.textDim,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (exceedsThreeLines) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: InkWell(
                    key: const ValueKey('notes_read_more_btn'),
                    onTap: () => setState(() => _isNotesExpanded = !_isNotesExpanded),
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isNotesExpanded ? Icons.expand_less : Icons.expand_more,
                            size: 14,
                            color: palette.accentPrimary,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _isNotesExpanded ? 'Read less' : 'Read more',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: palette.accentPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildScoreBadge() {
    final colors = item.scoreGradient;
    final scoreText = item.score != null
        ? '⭐ ${item.score!.toStringAsFixed(1)} / 10'
        : '⭐ No Rating';

    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: 'Tap to update score or progress',
        child: InkWell(
          onTap: onUpdateProgress,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: colors),
              borderRadius: BorderRadius.circular(6),
              boxShadow: [
                BoxShadow(
                  color: colors.first.withValues(alpha: 0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              scoreText,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgressSection() {
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: 'Tap to update score or progress',
        child: InkWell(
          onTap: onUpdateProgress,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      item.metricDisplay,
                      style: TextStyle(fontSize: 10, color: palette.textMuted),
                    ),
                    Text(
                      '${item.progressPercent}%',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: item.isCompleted ? const Color(0xFF10B981) : palette.textMain,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: item.progressRatio,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: item.isCompleted
                            ? const LinearGradient(
                                colors: [Color(0xFF10B981), Color(0xFF34D399)],
                              )
                            : palette.accentGradient,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    if (onDelete == null) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.bgElevated,
        title: Text(
          'Remove Media Item',
          style: TextStyle(
            color: palette.textMain,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to remove "${item.title}" from your library? Any ongoing daily goals linked to this item will remain as standalone tasks.',
          style: TextStyle(color: palette.textMuted, fontSize: 13, height: 1.4),
        ),
        actions: [
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: palette.borderSubtle),
              foregroundColor: palette.textMuted,
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              onDelete!();
            },
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  String _formatDisplayDate(DateTime date) {
    return DateFormat('MMM d, yyyy').format(date);
  }

  Widget _buildTitleLink(
    BuildContext context, {
    required double fontSize,
    required int maxLines,
  }) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Material(
        color: Colors.transparent,
        child: Semantics(
          link: true,
          label: 'Open Wikipedia page for ${item.title}',
          child: InkWell(
            key: const ValueKey('media_title_wiki_link'),
            onTap: _isOpeningWikipedia ? null : () => _openWikipediaPage(context),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      item.title,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.bold,
                        color: palette.textMain,
                      ),
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_isOpeningWikipedia) ...[
                    const SizedBox(width: 4),
                    SizedBox(
                      width: fontSize - 2,
                      height: fontSize - 2,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: palette.accentPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openWikipediaPage(BuildContext context) async {
    if (_isOpeningWikipedia) return;
    final trimmedTitle = item.title.trim();
    if (trimmedTitle.isEmpty) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _isOpeningWikipedia = true);

    WikipediaLookupResult? result;
    try {
      result = await (widget.wikipediaResolver != null
          ? widget.wikipediaResolver!(item)
          : WikipediaService.findArticle(
              title: trimmedTitle,
              type: item.type,
              releaseYear: item.releaseYear,
            ));
    } catch (_) {
      result = null;
    }

    if (!mounted) return;
    setState(() => _isOpeningWikipedia = false);

    if (result == null) {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('No Wikipedia page found for "$trimmedTitle".'),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    final uri = Uri.tryParse(result.url);
    if (uri == null || !uri.hasScheme) {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('No Wikipedia page found for "$trimmedTitle".'),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    final launched = await _launchExternalUri(uri);
    if (!launched && mounted) {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text('Wikipedia page found: ${result.title}'),
          action: SnackBarAction(
            label: 'Open',
            onPressed: () {
              _launchExternalUri(uri);
            },
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  Future<bool> _launchExternalUri(Uri uri) async {
    if (widget.urlLauncher != null) {
      try {
        return await widget.urlLauncher!(uri);
      } catch (_) {
        return false;
      }
    }
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {}
    try {
      return await launchUrl(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }
}
