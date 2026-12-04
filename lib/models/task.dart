enum TaskCategory { daily, general }

enum TaskStatus { pending, done, postponed, canceled }

class ChecklistItem {
  final String id;
  final String title;
  final bool isDone;

  const ChecklistItem({
    required this.id,
    required this.title,
    this.isDone = false,
  });

  ChecklistItem copyWith({
    String? id,
    String? title,
    bool? isDone,
  }) {
    return ChecklistItem(
      id: id ?? this.id,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'isDone': isDone,
    };
  }

  factory ChecklistItem.fromJson(Map<String, dynamic> json) {
    return ChecklistItem(
      id: json['id'] as String,
      title: json['title'] as String,
      isDone: (json['isDone'] as bool?) ?? false,
    );
  }
}

class Task {
  final String id;
  final String title;
  final String notes;
  final TaskCategory category;
  final String? targetDateJalali; // e.g. "1403-08-23"
  final TaskStatus status;
  final int orderIndex;
  final int postponedCount;
  final String? linkedMediaId;
  final double? mediaUnitsToAdvance;
  final String? mediaTitle;
  final List<ChecklistItem> checklist;
  final DateTime createdAt;
  final DateTime updatedAt;

  Task({
    required this.id,
    required this.title,
    this.notes = '',
    this.category = TaskCategory.daily,
    this.targetDateJalali,
    this.status = TaskStatus.pending,
    this.orderIndex = 0,
    this.postponedCount = 0,
    this.linkedMediaId,
    this.mediaUnitsToAdvance,
    this.mediaTitle,
    List<ChecklistItem> checklist = const [],
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : checklist = List<ChecklistItem>.unmodifiable(checklist),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get hasChecklist => checklist.isNotEmpty;

  int get checklistDoneCount => checklist.where((item) => item.isDone).length;

  bool get isChecklistAllDone =>
      checklist.isNotEmpty && checklist.every((item) => item.isDone);

  Task copyWith({
    String? id,
    String? title,
    String? notes,
    TaskCategory? category,
    String? targetDateJalali,
    bool clearTargetDate = false,
    TaskStatus? status,
    int? orderIndex,
    int? postponedCount,
    String? linkedMediaId,
    bool clearLinkedMedia = false,
    double? mediaUnitsToAdvance,
    String? mediaTitle,
    List<ChecklistItem>? checklist,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      targetDateJalali: clearTargetDate
          ? null
          : (targetDateJalali ?? this.targetDateJalali),
      status: status ?? this.status,
      orderIndex: orderIndex ?? this.orderIndex,
      postponedCount: postponedCount ?? this.postponedCount,
      linkedMediaId: clearLinkedMedia
          ? null
          : (linkedMediaId ?? this.linkedMediaId),
      mediaUnitsToAdvance: clearLinkedMedia
          ? null
          : (mediaUnitsToAdvance ?? this.mediaUnitsToAdvance),
      mediaTitle: clearLinkedMedia ? null : (mediaTitle ?? this.mediaTitle),
      checklist: checklist ?? this.checklist,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'notes': notes,
      'category': category.name,
      'targetDateJalali': targetDateJalali,
      'status': status.name,
      'orderIndex': orderIndex,
      'postponedCount': postponedCount,
      'linkedMediaId': linkedMediaId,
      'mediaUnitsToAdvance': mediaUnitsToAdvance,
      'mediaTitle': mediaTitle,
      'checklist': checklist.map((item) => item.toJson()).toList(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'] as String,
      title: json['title'] as String,
      notes: (json['notes'] as String?) ?? '',
      category: TaskCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => TaskCategory.daily,
      ),
      targetDateJalali: json['targetDateJalali'] as String?,
      status: TaskStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => TaskStatus.pending,
      ),
      orderIndex: (json['orderIndex'] as int?) ?? 0,
      postponedCount: (json['postponedCount'] as int?) ?? 0,
      linkedMediaId: json['linkedMediaId'] as String?,
      mediaUnitsToAdvance: (json['mediaUnitsToAdvance'] as num?)?.toDouble(),
      mediaTitle: json['mediaTitle'] as String?,
      checklist: (json['checklist'] as List<dynamic>?)
              ?.map((e) => ChecklistItem.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  /// Down-listing comparator: completed (Done) tasks sink to the bottom.
  static int compareExecutionState(Task a, Task b) {
    final aDone = a.status == TaskStatus.done;
    final bDone = b.status == TaskStatus.done;
    if (aDone != bDone) return aDone ? 1 : -1;
    return a.orderIndex.compareTo(b.orderIndex);
  }
}

/// Down-listing comparator function matching SDD 3.2.4 specification.
int compareTaskExecutionState(Task a, Task b) => Task.compareExecutionState(a, b);

