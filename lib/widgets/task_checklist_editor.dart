import 'package:flutter/material.dart';
import '../models/task.dart';
import '../services/sentence_case_service.dart';
import '../theme/app_theme.dart';
import 'rtl_aware_text_field.dart';

/// Shared checklist editor used by [AddTaskModal] and [EditTaskDialog].
class TaskChecklistEditor extends StatefulWidget {
  final VibePalette palette;
  final List<ChecklistItem> items;
  final TextEditingController draftController;
  final ValueChanged<List<ChecklistItem>> onChanged;
  final bool allowToggle;

  const TaskChecklistEditor({
    super.key,
    required this.palette,
    required this.items,
    required this.draftController,
    required this.onChanged,
    this.allowToggle = true,
  });

  static int _idCounter = 0;

  static String generateItemId() {
    _idCounter++;
    return 'chk_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  /// Cleans empty checklist entries and commits any unsubmitted [pendingDraft].
  static List<ChecklistItem> finalizeChecklist(
    List<ChecklistItem> items,
    String pendingDraft,
  ) {
    final result = <ChecklistItem>[];
    for (final item in items) {
      final trimmed = item.title.trim();
      if (trimmed.isNotEmpty) {
        result.add(item.copyWith(title: toSentenceCase(trimmed)));
      }
    }
    final draft = pendingDraft.trim();
    if (draft.isNotEmpty) {
      result.add(
        ChecklistItem(
          id: generateItemId(),
          title: toSentenceCase(draft),
        ),
      );
    }
    return result;
  }

  @override
  State<TaskChecklistEditor> createState() => _TaskChecklistEditorState();
}

class _TaskChecklistEditorState extends State<TaskChecklistEditor> {
  final FocusNode _draftFocusNode = FocusNode();

  @override
  void dispose() {
    _draftFocusNode.dispose();
    super.dispose();
  }

  void _addDraftItem() {
    final raw = widget.draftController.text.trim();
    if (raw.isEmpty) return;

    final updated = [
      ...widget.items,
      ChecklistItem(
        id: TaskChecklistEditor.generateItemId(),
        title: toSentenceCase(raw),
      ),
    ];
    widget.draftController.clear();
    widget.onChanged(updated);
    _draftFocusNode.requestFocus();
  }

  void _toggleItem(int index) {
    if (!widget.allowToggle) return;
    final updated = List<ChecklistItem>.from(widget.items);
    updated[index] = updated[index].copyWith(isDone: !updated[index].isDone);
    widget.onChanged(updated);
  }

  void _updateTitle(int index, String title) {
    final updated = List<ChecklistItem>.from(widget.items);
    updated[index] = updated[index].copyWith(title: title);
    widget.onChanged(updated);
  }

  void _removeItem(int index) {
    final updated = List<ChecklistItem>.from(widget.items)..removeAt(index);
    widget.onChanged(updated);
  }

  void _reorderItems(int oldIndex, int newIndex) {
    final updated = List<ChecklistItem>.from(widget.items);
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);
    widget.onChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final doneCount = widget.items.where((i) => i.isDone).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  Icons.checklist_rounded,
                  size: 15,
                  color: palette.accentPrimary,
                ),
                const SizedBox(width: 6),
                Text(
                  widget.items.isEmpty
                      ? 'Checklist (optional)'
                      : 'Checklist (${widget.items.length})',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: palette.textMuted,
                  ),
                ),
              ],
            ),
            if (widget.allowToggle && widget.items.isNotEmpty)
              Text(
                '$doneCount/${widget.items.length} done',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: doneCount == widget.items.length
                      ? const Color(0xFF10B981)
                      : palette.textDim,
                ),
              ),
          ],
        ),
        if (widget.items.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: palette.bgSurface,
              border: Border.all(color: palette.borderSubtle),
              borderRadius: BorderRadius.circular(10),
            ),
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: widget.items.length,
              onReorderItem: _reorderItems,
              itemBuilder: (context, index) {
                final item = widget.items[index];
                return _ChecklistStepRow(
                  key: ValueKey(item.id),
                  index: index,
                  item: item,
                  palette: palette,
                  allowToggle: widget.allowToggle,
                  onToggle: () => _toggleItem(index),
                  onTitleChanged: (val) => _updateTitle(index, val),
                  onRemove: () => _removeItem(index),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: RtlAwareTextField(
                controller: widget.draftController,
                focusNode: _draftFocusNode,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addDraftItem(),
                style: TextStyle(color: palette.textMain, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Add a checklist step...',
                  hintStyle: TextStyle(
                    color: palette.textDim.withValues(alpha: 0.55),
                    fontSize: 13,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  filled: true,
                  fillColor: palette.bgSurface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: palette.borderSubtle),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              key: const ValueKey('add_checklist_step_button'),
              onTap: _addDraftItem,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: palette.accentPrimary.withValues(alpha: 0.16),
                  border: Border.all(color: palette.accentPrimary),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.add,
                  size: 18,
                  color: palette.accentPrimary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChecklistStepRow extends StatefulWidget {
  final int index;
  final ChecklistItem item;
  final VibePalette palette;
  final bool allowToggle;
  final VoidCallback onToggle;
  final ValueChanged<String> onTitleChanged;
  final VoidCallback onRemove;

  const _ChecklistStepRow({
    super.key,
    required this.index,
    required this.item,
    required this.palette,
    required this.allowToggle,
    required this.onToggle,
    required this.onTitleChanged,
    required this.onRemove,
  });

  @override
  State<_ChecklistStepRow> createState() => _ChecklistStepRowState();
}

class _ChecklistStepRowState extends State<_ChecklistStepRow> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.title);
  }

  @override
  void didUpdateWidget(covariant _ChecklistStepRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.title != _controller.text) {
      _controller.text = widget.item.title;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final isDone = widget.item.isDone;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: palette.borderSubtle.withValues(alpha: 0.5),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: widget.index,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                Icons.drag_indicator,
                size: 16,
                color: palette.textDim,
              ),
            ),
          ),
          InkWell(
            onTap: widget.allowToggle ? widget.onToggle : null,
            borderRadius: BorderRadius.circular(5),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: isDone ? const Color(0xFF10B981) : Colors.transparent,
                  border: Border.all(
                    color: isDone
                        ? const Color(0xFF10B981)
                        : palette.borderFocus,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 12, color: Colors.black)
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: RtlAwareTextField(
              controller: _controller,
              onChanged: widget.onTitleChanged,
              style: TextStyle(
                fontSize: 13,
                color: isDone ? palette.textDim : palette.textMain,
                decoration: isDone ? TextDecoration.lineThrough : null,
              ),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 16, color: palette.textDim),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            onPressed: widget.onRemove,
          ),
        ],
      ),
    );
  }
}
