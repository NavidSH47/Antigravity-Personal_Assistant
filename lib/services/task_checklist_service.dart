import '../models/task.dart';

/// Pure state-transition helpers for task checklists and auto-completion.
class TaskChecklistService {
  /// Toggles a single checklist item by [itemId].
  ///
  /// - Unchecking an item on a [TaskStatus.done] task reverts it to [TaskStatus.pending].
  /// - Checking the last remaining item marks the parent task [TaskStatus.done].
  static Task toggleItem(Task task, String itemId) {
    bool? toggledValue;
    final updatedChecklist = task.checklist.map((item) {
      if (item.id == itemId) {
        toggledValue = !item.isDone;
        return item.copyWith(isDone: toggledValue);
      }
      return item;
    }).toList();

    if (toggledValue == null) return task;

    TaskStatus nextStatus = task.status;
    if (!toggledValue! && task.status == TaskStatus.done) {
      nextStatus = TaskStatus.pending;
    } else if (updatedChecklist.isNotEmpty &&
        updatedChecklist.every((item) => item.isDone)) {
      nextStatus = TaskStatus.done;
    }

    return task.copyWith(
      checklist: updatedChecklist,
      status: nextStatus,
    );
  }

  /// Applies a manual 3-state button transition from a task card.
  ///
  /// - Marking [TaskStatus.done] checks all checklist items so subtasks stay synced.
  /// - Toggling [TaskStatus.done] off to [TaskStatus.pending] preserves checklist
  ///   item states (only unchecking a specific item reverts completion later).
  static Task applyManualStatusChange(Task task, TaskStatus status) {
    int newPostponedCount = task.postponedCount;
    if (status == TaskStatus.postponed &&
        task.status != TaskStatus.postponed) {
      newPostponedCount++;
    }

    List<ChecklistItem> updatedChecklist = task.checklist;
    if (status == TaskStatus.done && task.checklist.isNotEmpty) {
      updatedChecklist = task.checklist
          .map((item) => item.isDone ? item : item.copyWith(isDone: true))
          .toList();
    }

    return task.copyWith(
      status: status,
      postponedCount: newPostponedCount,
      checklist: updatedChecklist,
    );
  }

  /// Reconciles task status after editing a task and its checklist.
  ///
  /// - If a [TaskStatus.done] task no longer has every checklist item checked,
  ///   reverts status to [TaskStatus.pending].
  /// - If a non-done task became fully checked during editing, marks it [TaskStatus.done].
  static Task applyChecklistEdit(Task original, Task edited) {
    if (edited.checklist.isEmpty) {
      return edited;
    }

    if (original.status == TaskStatus.done && !edited.isChecklistAllDone) {
      return edited.copyWith(status: TaskStatus.pending);
    }

    if (!original.isChecklistAllDone &&
        edited.isChecklistAllDone &&
        edited.status != TaskStatus.done) {
      return edited.copyWith(status: TaskStatus.done);
    }

    return edited;
  }
}
