import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import '../services/rtl_detection_service.dart';
import '../dialogs/tasks/confirm_remove_task_dialog.dart';

class TaskCard extends StatefulWidget {
  final Task task;
  final VibePalette palette;
  final Function(TaskStatus) onStatusChange;
  final ValueChanged<ChecklistItem>? onToggleChecklistItem;
  final ChecklistDisplayMode checklistDisplayMode;
  final VoidCallback? onAssignToToday;
  final VoidCallback? onScheduleForDate;
  final String? scheduleLabel;
  final VoidCallback? onDemoteToBacklog;
  final VoidCallback? onPostponeOneDay;
  final VoidCallback? onPostponeToDate;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final int? dragIndex;

  const TaskCard({
    super.key,
    required this.task,
    required this.palette,
    required this.onStatusChange,
    this.onToggleChecklistItem,
    this.checklistDisplayMode = ChecklistDisplayMode.expanded,
    this.onAssignToToday,
    this.onScheduleForDate,
    this.scheduleLabel,
    this.onDemoteToBacklog,
    this.onPostponeOneDay,
    this.onPostponeToDate,
    this.onDelete,
    this.onEdit,
    this.dragIndex,
  });

  @override
  State<TaskCard> createState() => _TaskCardState();
}

class _TaskCardState extends State<TaskCard> {
  late bool _isChecklistExpanded;

  @override
  void initState() {
    super.initState();
    _isChecklistExpanded =
        widget.checklistDisplayMode == ChecklistDisplayMode.expanded;
  }

  @override
  void didUpdateWidget(covariant TaskCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.checklistDisplayMode != widget.checklistDisplayMode) {
      _isChecklistExpanded =
          widget.checklistDisplayMode == ChecklistDisplayMode.expanded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final palette = widget.palette;
    final isMini = task.notes.trim().isEmpty && task.checklist.isEmpty;
    Color cardBg = palette.bgElevated;
    Color cardBorder = palette.borderSubtle;
    double cardOpacity = 1.0;
    TextStyle titleStyle = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: palette.textMain,
    );

    if (task.status == TaskStatus.done) {
      cardBg = const Color(0x1010B981);
      cardBorder = const Color(0x4D10B981);
      cardOpacity = 0.65;
      titleStyle = titleStyle.copyWith(
        decoration: TextDecoration.lineThrough,
        color: palette.textMuted,
      );
    } else if (task.status == TaskStatus.postponed) {
      cardBg = const Color(0x14F59E0B);
      cardBorder = const Color(0x66F59E0B);
    } else if (task.status == TaskStatus.canceled) {
      cardBg = const Color(0x10EF4444);
      cardBorder = const Color(0x4DEF4444);
      cardOpacity = 0.55;
      titleStyle = titleStyle.copyWith(
        decoration: TextDecoration.lineThrough,
        color: const Color(0xFFEF4444),
      );
    }

    return GestureDetector(
      onLongPress: () {
        HapticFeedback.mediumImpact();
        widget.onEdit?.call();
      },
      child: Opacity(
        opacity: cardOpacity,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: EdgeInsets.symmetric(
            horizontal: 12,
            vertical: isMini ? 8 : 12,
          ),
          decoration: BoxDecoration(
            color: cardBg,
            border: Border.all(color: cardBorder),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Vertically Centered Left Reorder Handle
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: widget.dragIndex != null
                    ? ReorderableDragStartListener(
                        index: widget.dragIndex!,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: Icon(
                            Icons.drag_indicator,
                            size: 18,
                            color: palette.textDim,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.drag_indicator,
                        size: 18,
                        color: palette.textDim,
                      ),
              ),

              // Card Main Body
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Linked Media Goal Badge if attached
                    if (task.linkedMediaId != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: palette.accentPrimary.withValues(alpha: 0.15),
                          border: Border.all(color: palette.borderSubtle),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '🎯 Media Goal: ${task.mediaTitle ?? 'Linked Media'}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: palette.accentPrimary,
                              ),
                            ),
                            if (task.mediaUnitsToAdvance != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                '• +${task.mediaUnitsToAdvance!.toInt()}',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: palette.textMain,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    // Top Row: Title + Options Menu
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: widget.onEdit,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  task.title,
                                  textDirection: RtlDetectionService.resolveDirection(task.title),
                                  textAlign: RtlDetectionService.resolveAlignment(task.title),
                                  style: titleStyle,
                                ),
                                if (task.notes.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    task.notes,
                                    textDirection: RtlDetectionService.resolveDirection(task.notes),
                                    textAlign: RtlDetectionService.resolveAlignment(task.notes),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: palette.textMuted,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (widget.onDelete != null)
                          IconButton(
                            icon: Icon(Icons.close, size: 16, color: palette.textDim),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Remove Task',
                            onPressed: () => _confirmDelete(context),
                          ),
                      ],
                    ),

                    if (task.checklist.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _buildChecklistSection(task, palette),
                    ],

                    SizedBox(height: isMini ? 4 : 8),
                    Divider(color: const Color(0x0FFFFFFF), height: 1),
                    SizedBox(height: isMini ? 4 : 8),

                    // Bottom Actions Row: 3-State Controls + Context
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // 3-State Action Buttons
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: palette.bgSurface,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Done Button
                              _buildStateButton(
                                label: 'Done',
                                isActive: task.status == TaskStatus.done,
                                activeBg: const Color(0xFF10B981),
                                activeFg: Colors.black,
                                targetStatus: TaskStatus.done,
                              ),
                              const SizedBox(width: 3),

                              // Postpone Button (Daily items)
                              if (task.category == TaskCategory.daily) ...[
                                InkWell(
                                  onTap: () {
                                    if (widget.onPostponeOneDay != null) {
                                      widget.onPostponeOneDay!();
                                    } else if (task.status == TaskStatus.postponed) {
                                      widget.onStatusChange(TaskStatus.pending);
                                    } else {
                                      widget.onStatusChange(TaskStatus.postponed);
                                    }
                                  },
                                  onLongPress: widget.onPostponeToDate,
                                  borderRadius: BorderRadius.circular(6),
                                  child: Tooltip(
                                    triggerMode: TooltipTriggerMode.manual,
                                    message: 'Tap: Postpone (+1 day) • Hold: Pick Shamsi date',
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: task.status == TaskStatus.postponed
                                            ? const Color(0xFFF59E0B)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        task.postponedCount >= 2
                                            ? 'Postpone ${task.postponedCount}x'
                                            : 'Postpone',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: task.status == TaskStatus.postponed
                                              ? Colors.black
                                              : palette.textMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                              ],

                              // Cancel Button
                              _buildStateButton(
                                label: 'Cancel',
                                isActive: task.status == TaskStatus.canceled,
                                activeBg: const Color(0xFFEF4444),
                                activeFg: Colors.white,
                                targetStatus: TaskStatus.canceled,
                              ),
                            ],
                          ),
                        ),

                        // Right side: Schedule / Assign or Demote to Backlog or Badge
                        if (task.category == TaskCategory.general && (widget.onScheduleForDate != null || widget.onAssignToToday != null))
                          InkWell(
                            onTap: widget.onScheduleForDate ?? widget.onAssignToToday,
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
                                    Icons.bolt,
                                    size: 13,
                                    color: palette.accentPrimary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    widget.scheduleLabel ?? '⚡ Schedule',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accentPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (task.category == TaskCategory.daily && widget.onDemoteToBacklog != null)
                          InkWell(
                            onTap: widget.onDemoteToBacklog,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(color: palette.borderSubtle),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.move_to_inbox,
                                    size: 12,
                                    color: palette.textMuted,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    'To Backlog',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChecklistSection(Task task, VibePalette palette) {
    final total = task.checklist.length;
    final done = task.checklistDoneCount;
    final allDone = task.isChecklistAllDone;
    final progress = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final accent = allDone ? const Color(0xFF10B981) : palette.accentPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: ValueKey('checklist_toggle_${task.id}'),
          onTap: () => setState(() => _isChecklistExpanded = !_isChecklistExpanded),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: palette.bgSurface.withValues(alpha: 0.7),
              border: Border.all(
                color: allDone ? const Color(0x4D10B981) : palette.borderSubtle,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.checklist_rounded, size: 14, color: accent),
                const SizedBox(width: 6),
                Text(
                  '$done/$total',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: allDone ? const Color(0xFF10B981) : palette.textMuted,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 4,
                      backgroundColor: palette.bgElevated,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  _isChecklistExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                  color: palette.textDim,
                ),
              ],
            ),
          ),
        ),
        if (_isChecklistExpanded) ...[
          const SizedBox(height: 6),
          for (final item in task.checklist)
            InkWell(
              key: ValueKey('checklist_item_${item.id}'),
              onTap: widget.onToggleChecklistItem != null
                  ? () => widget.onToggleChecklistItem!(item)
                  : null,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Directionality(
                  textDirection: RtlDetectionService.resolveDirection(item.title),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 17,
                        height: 17,
                        decoration: BoxDecoration(
                          color: item.isDone
                              ? const Color(0xFF10B981)
                              : palette.bgSurface,
                          border: Border.all(
                            color: item.isDone
                                ? const Color(0xFF10B981)
                                : palette.borderFocus,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: item.isDone
                            ? const Icon(
                                Icons.check,
                                size: 12,
                                color: Colors.black,
                              )
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item.title,
                          textAlign: RtlDetectionService.resolveAlignment(item.title),
                          style: TextStyle(
                            fontSize: 12.5,
                            color: item.isDone ? palette.textDim : palette.textMain,
                            decoration:
                                item.isDone ? TextDecoration.lineThrough : null,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  void _confirmDelete(BuildContext context) {
    if (widget.onDelete == null) return;
    ConfirmRemoveTaskDialog.show(
      context: context,
      palette: widget.palette,
      task: widget.task,
      onConfirmed: widget.onDelete!,
    );
  }

  Widget _buildStateButton({
    required String label,
    required bool isActive,
    required Color activeBg,
    required Color activeFg,
    required TaskStatus targetStatus,
  }) {
    return InkWell(
      onTap: () {
        if (isActive) {
          widget.onStatusChange(TaskStatus.pending); // Toggle off back to pending
        } else {
          widget.onStatusChange(targetStatus);
        }
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: isActive ? activeFg : widget.palette.textMuted,
          ),
        ),
      ),
    );
  }
}
