import 'maintenance_task.dart';

class SeasonalWalkthroughSession {
  const SeasonalWalkthroughSession({
    required this.season,
    required this.taskIds,
    required this.currentIndex,
    required this.completedTaskIds,
    required this.skippedTaskIds,
    required this.sessionTotalCostEuro,
    required this.startedAt,
  });

  static const int staleAfterDays = 45;

  final SeasonalBundle season;
  final List<String> taskIds;
  final int currentIndex;
  final List<String> completedTaskIds;
  final List<String> skippedTaskIds;
  final double sessionTotalCostEuro;
  final DateTime startedAt;

  int get totalTasks => taskIds.length;
  int get completedCount => completedTaskIds.length;
  int get skippedCount => skippedTaskIds.length;

  /// Number of unique session tasks that have been completed or skipped.
  int get processedCount {
    final handled = <String>{...completedTaskIds, ...skippedTaskIds};
    return taskIds.where(handled.contains).length;
  }

  /// Fraction of session tasks processed so far (0.0 to 1.0).
  double get progress {
    if (taskIds.isEmpty) return 1.0;
    return (processedCount / taskIds.length).clamp(0.0, 1.0);
  }

  bool get isFinished => taskIds.isEmpty || currentIndex >= taskIds.length;

  String? get currentTaskId =>
      (currentIndex >= 0 && currentIndex < taskIds.length)
      ? taskIds[currentIndex]
      : null;

  int get displayStepNumber {
    if (taskIds.isEmpty) return 0;
    return (currentIndex + 1).clamp(1, taskIds.length);
  }

  /// Sessions older than 45 days expire so abandoned rounds do not linger.
  bool isStale([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    return now.difference(startedAt).inDays > staleAfterDays;
  }

  SeasonalWalkthroughSession copyWith({
    SeasonalBundle? season,
    List<String>? taskIds,
    int? currentIndex,
    List<String>? completedTaskIds,
    List<String>? skippedTaskIds,
    double? sessionTotalCostEuro,
    DateTime? startedAt,
  }) {
    return SeasonalWalkthroughSession(
      season: season ?? this.season,
      taskIds: taskIds ?? this.taskIds,
      currentIndex: currentIndex ?? this.currentIndex,
      completedTaskIds: completedTaskIds ?? this.completedTaskIds,
      skippedTaskIds: skippedTaskIds ?? this.skippedTaskIds,
      sessionTotalCostEuro: sessionTotalCostEuro ?? this.sessionTotalCostEuro,
      startedAt: startedAt ?? this.startedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'season': season.name,
    'taskIds': taskIds,
    'currentIndex': currentIndex,
    'completedTaskIds': completedTaskIds,
    'skippedTaskIds': skippedTaskIds,
    'sessionTotalCostEuro': sessionTotalCostEuro,
    'startedAt': startedAt.toIso8601String(),
  };

  factory SeasonalWalkthroughSession.fromJson(Map<String, dynamic> json) {
    final rawTaskIds =
        (json['taskIds'] as List<dynamic>?)
            ?.map((e) => e as String)
            .toList() ??
        const <String>[];
    final rawIndex = json['currentIndex'] as int? ?? 0;
    final clampedIndex = rawTaskIds.isEmpty
        ? 0
        : rawIndex.clamp(0, rawTaskIds.length);

    return SeasonalWalkthroughSession(
      season: SeasonalBundle.values.firstWhere(
        (e) => e.name == json['season'],
        orElse: () => SeasonalBundle.spring,
      ),
      taskIds: rawTaskIds,
      currentIndex: clampedIndex,
      completedTaskIds:
          (json['completedTaskIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      skippedTaskIds:
          (json['skippedTaskIds'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          const <String>[],
      sessionTotalCostEuro:
          (json['sessionTotalCostEuro'] as num?)?.toDouble() ?? 0.0,
      startedAt:
          DateTime.tryParse(json['startedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
