import 'time_entry_line.dart';

/// Budget vs time-entry totals for a single project.
class ProjectHoursSummary {
  const ProjectHoursSummary({
    required this.budgetedHours,
    required this.loggedHours,
  });

  final num budgetedHours;
  final num loggedHours;

  num get remainingHours => budgetedHours - loggedHours;

  bool get isOverBudget => budgetedHours > 0 && loggedHours > budgetedHours;

  double get budgetUsedFraction {
    if (budgetedHours == 0) return 0;
    return (loggedHours / budgetedHours).toDouble();
  }

  double get budgetUsedClamped => budgetUsedFraction.clamp(0, 1).toDouble();
}

/// Sum [TimeEntryLine.totalHours] for all lines on a project.
num sumLoggedHours(Iterable<TimeEntryLine> lines) {
  return lines.fold<num>(0, (sum, line) => sum + line.totalHours);
}

ProjectHoursSummary projectHoursSummary({
  required num budgetedHours,
  required Iterable<TimeEntryLine> lines,
}) {
  return ProjectHoursSummary(
    budgetedHours: budgetedHours,
    loggedHours: sumLoggedHours(lines),
  );
}

String formatProjectHours(num hours) {
  return hours == hours.roundToDouble()
      ? hours.toInt().toString()
      : hours.toStringAsFixed(1);
}
