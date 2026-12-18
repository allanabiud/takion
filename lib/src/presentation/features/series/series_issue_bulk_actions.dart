import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/series/providers/all_series_issues_provider.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/core/constants/date_formatter.dart";
import "package:takion/src/presentation/features/issues/issue_bulk_edit.dart";
import "package:takion/src/presentation/features/issues/issue_details/read_date_sheets.dart";
import "package:takion/src/presentation/features/issues/providers/scrobble_issue_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

enum SeriesIssueBulkOperation {
  addToCollection,
  removeFromCollection,
  markAsRead,
  markAsUnread,
}

enum SeriesIssueSelectionMode { predefined, range }

enum SeriesIssueSubset { all, collected, uncollected, read, unread }

class SeriesIssueBulkCandidate {
  const SeriesIssueBulkCandidate({
    required this.issueId,
    required this.orderIndex,
    required this.issueNumber,
    this.imageUrl,
    this.storeDate,
  });

  final int issueId;
  final int orderIndex;
  final String issueNumber;
  final String? imageUrl;
  final DateTime? storeDate;
}

Future<List<SeriesIssueBulkCandidate>> allSeriesIssues(
  WidgetRef ref,
  int seriesId,
) async {
  final issues = await ref
      .read(catalogRepositoryProvider)
      .getAllSeriesIssues(seriesId);
  final known = [
    for (final issue in issues)
      if (issue.id != null) issue,
  ];
  return [
    for (final (index, issue) in known.indexed)
      SeriesIssueBulkCandidate(
        issueId: issue.id!,
        orderIndex: index + 1,
        issueNumber: issue.number,
        storeDate: issue.storeDate,
        imageUrl: issue.image,
      ),
  ];
}

bool matchesSubset({
  required SeriesIssueSubset subset,
  required bool isCollected,
  required bool isRead,
}) {
  switch (subset) {
    case SeriesIssueSubset.all:
      return true;
    case SeriesIssueSubset.collected:
      return isCollected;
    case SeriesIssueSubset.uncollected:
      return !isCollected;
    case SeriesIssueSubset.read:
      return isRead;
    case SeriesIssueSubset.unread:
      return !isRead;
  }
}

int countAffectedIssue({
  required SeriesIssueSelectionMode selectionMode,
  required List<SeriesIssueBulkCandidate> issues,
  required Map<int, LibraryItem> existingByIssueId,
  SeriesIssueSubset? subset,
  int? startOrderIndex,
  int? endOrderIndex,
}) {
  if (selectionMode == SeriesIssueSelectionMode.range) {
    if (startOrderIndex == null || endOrderIndex == null) return 0;
    final start = startOrderIndex.clamp(1, issues.length);
    final end = endOrderIndex.clamp(start, issues.length);
    return end - start + 1;
  }

  final activeSubset = subset;
  if (activeSubset == null) return 0;
  var count = 0;
  for (final issue in issues) {
    final existing = existingByIssueId[issue.issueId];
    final isCollected =
        existing?.ownershipStatus == LibraryOwnershipStatus.owned;
    final isRead = existing?.isRead ?? false;
    if (matchesSubset(
      subset: activeSubset,
      isCollected: isCollected,
      isRead: isRead,
    )) {
      count++;
    }
  }
  return count;
}

/// Marks comics as read on [readAt], or on an unknown date if that is null.
Future<void> applySeriesIssueBulkAction({
  required BuildContext context,
  required WidgetRef ref,
  required int seriesId,
  required String seriesName,
  required SeriesIssueBulkOperation operation,
  required SeriesIssueSelectionMode selectionMode,
  required List<SeriesIssueBulkCandidate> issues,
  SeriesIssueSubset? subset,
  int? startOrderIndex,
  int? endOrderIndex,
  DateTime? readAt,
}) async {
  try {
    final container = ProviderScope.containerOf(context, listen: false);
    final libraryRepository = ref.read(libraryRepositoryProvider);
    final existingItems = await libraryRepository.getItemsBySeriesId(seriesId);
    final existingByIssueId = {
      for (final e in existingItems) e.metronIssueId: e,
    };

    final affected = <SeriesIssueBulkCandidate>[];
    for (final issue in issues) {
      final existing = existingByIssueId[issue.issueId];
      final isCollected =
          existing?.ownershipStatus == LibraryOwnershipStatus.owned;
      final isRead = existing?.isRead ?? false;

      final matchesSelection = selectionMode == SeriesIssueSelectionMode.range
          ? (startOrderIndex != null &&
                endOrderIndex != null &&
                issue.orderIndex >= startOrderIndex &&
                issue.orderIndex <= endOrderIndex)
          : (subset != null &&
                matchesSubset(
                  subset: subset,
                  isCollected: isCollected,
                  isRead: isRead,
                ));
      final changes = switch (operation) {
        SeriesIssueBulkOperation.addToCollection => !isCollected,
        SeriesIssueBulkOperation.removeFromCollection => isCollected,
        SeriesIssueBulkOperation.markAsRead => !isRead,
        SeriesIssueBulkOperation.markAsUnread => isRead,
      };
      if (matchesSelection && changes) affected.add(issue);
    }

    Future<int> save() async {
      for (final issue in affected) {
        await editIssue(
          container,
          issue.issueId,
          ScrobbleIssueContext(
            seriesId: seriesId,
            seriesName: seriesName,
            issueNumber: issue.issueNumber,
            imageUrl: issue.imageUrl,
          ),
          (editor) => switch (operation) {
            SeriesIssueBulkOperation.addToCollection => editor.scrobble(
              addToCollection: true,
            ),
            SeriesIssueBulkOperation.removeFromCollection => editor.scrobble(
              addToCollection: false,
            ),
            SeriesIssueBulkOperation.markAsRead => editor.scrobble(
              markAsRead: true,
              dateRead: readAt,
              isUndated: readAt == null,
            ),
            SeriesIssueBulkOperation.markAsUnread => editor.scrobble(
              markAsRead: false,
            ),
          },
        );
      }
      if (operation == SeriesIssueBulkOperation.markAsUnread) {
        await libraryRepository.batchDeleteReadLogsByItemIds([
          for (final issue in affected) "lib-${issue.issueId}",
        ]);
      }
      return affected.length;
    }

    if (!context.mounted) return;
    final succeeded = await editIssuesWithUndo(
      context: context,
      container: container,
      issueIds: [for (final issue in affected) issue.issueId],
      edit: save,
      message: (count) {
        final comics = count == 1 ? "1 comic" : "$count comics";
        return switch (operation) {
          SeriesIssueBulkOperation.addToCollection =>
            "$comics added to your collection",
          SeriesIssueBulkOperation.removeFromCollection =>
            "$comics removed from your collection",
          SeriesIssueBulkOperation.markAsRead => "$comics marked as read",
          SeriesIssueBulkOperation.markAsUnread => "$comics marked as unread",
        };
      },
    );
    if (succeeded && context.mounted) Navigator.of(context).pop();
  } catch (error) {
    if (context.mounted) {
      TakionAlerts.safeError(
        context,
        error,
        userMessage: "Failed to apply series issue action",
      );
    }
  }
}

int? findClosestIssueIndex(
  List<SeriesIssueBulkCandidate> issues,
  String input, {
  int? startAfter,
}) {
  final query = input.trim();
  if (query.isEmpty) return null;

  final parsedQuery = int.tryParse(query);

  var startIndex = startAfter ?? 0;
  if (startIndex < 0) startIndex = 0;

  for (var i = startIndex; i < issues.length; i++) {
    final candidate = issues[i].issueNumber.trim();
    if (candidate == query) return i;

    if (parsedQuery != null) {
      final parsedCandidate = int.tryParse(candidate);
      if (parsedCandidate == parsedQuery) return i;
    }
  }

  return null;
}

Future<void> showSeriesIssueBulkActionsSheet({
  required BuildContext context,
  required WidgetRef ref,
  required int seriesId,
  required String seriesName,
  int? seriesYear,
}) async {
  var totalIssues = 0;
  var isLoading = true;
  var hasStarted = false;
  List<SeriesIssueBulkCandidate> issues = [];
  Map<int, LibraryItem> existingByIssueId = {};
  var selectedOperation = SeriesIssueBulkOperation.addToCollection;
  var selectedMode = SeriesIssueSelectionMode.predefined;
  var selectedSubset = SeriesIssueSubset.all;
  var rangeStart = 1;
  var rangeEnd = 1;
  var readWhen = ReadWhen.unknown;
  DateTime? pickedDate;
  var isApplying = false;

  TakionBottomSheet.show<void>(
    context: context,
    title: seriesYear != null
        ? "${seriesName.replaceAll(RegExp(r"\s*\(\d{4}\)\s*$"), "")} ($seriesYear)"
        : seriesName,
    child: StatefulBuilder(
      builder: (context, setModalState) {
        if (isLoading) {
          if (!hasStarted) {
            hasStarted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              try {
                final fetched = await allSeriesIssues(ref, seriesId);
                if (!context.mounted) return;
                if (fetched.isEmpty) {
                  Navigator.of(context).pop();
                  TakionAlerts.info(context, "No issues found");
                  return;
                }
                final existingItems = await ref
                    .read(libraryRepositoryProvider)
                    .getItemsBySeriesId(seriesId);
                if (!context.mounted) return;
                existingByIssueId = {
                  for (final e in existingItems) e.metronIssueId: e,
                };
                setModalState(() {
                  issues = fetched;
                  totalIssues = fetched.length;
                  rangeStart = 1;
                  rangeEnd = totalIssues;
                  isLoading = false;
                });
              } catch (error) {
                if (!context.mounted) return;
                Navigator.of(context).pop();
                TakionAlerts.safeError(
                  context,
                  error,
                  userMessage: "Failed to load series issues",
                );
              }
            });
          }
          return const SizedBox(
            height: 400,
            child: Center(child: StarLoader()),
          );
        }

        String operationLabel(SeriesIssueBulkOperation value) {
          switch (value) {
            case SeriesIssueBulkOperation.addToCollection:
              return "Add to collection";
            case SeriesIssueBulkOperation.removeFromCollection:
              return "Remove from collection";
            case SeriesIssueBulkOperation.markAsRead:
              return "Mark as read";
            case SeriesIssueBulkOperation.markAsUnread:
              return "Mark as unread";
          }
        }

        String selectionModeLabel(SeriesIssueSelectionMode value) {
          switch (value) {
            case SeriesIssueSelectionMode.predefined:
              return "Filters";
            case SeriesIssueSelectionMode.range:
              return "Issue range";
          }
        }

        String subsetLabel(SeriesIssueSubset value) {
          switch (value) {
            case SeriesIssueSubset.all:
              return "All issues";
            case SeriesIssueSubset.collected:
              return "Collected issues";
            case SeriesIssueSubset.uncollected:
              return "Uncollected issues";
            case SeriesIssueSubset.read:
              return "Read issues";
            case SeriesIssueSubset.unread:
              return "Unread issues";
          }
        }

        List<SeriesIssueSubset> applicableSubsets(
          SeriesIssueBulkOperation operation,
        ) {
          switch (operation) {
            case SeriesIssueBulkOperation.addToCollection:
              return const [
                SeriesIssueSubset.all,
                SeriesIssueSubset.uncollected,
                SeriesIssueSubset.read,
                SeriesIssueSubset.unread,
              ];
            case SeriesIssueBulkOperation.removeFromCollection:
              return const [SeriesIssueSubset.all, SeriesIssueSubset.collected];
            case SeriesIssueBulkOperation.markAsRead:
              return const [
                SeriesIssueSubset.all,
                SeriesIssueSubset.unread,
                SeriesIssueSubset.collected,
                SeriesIssueSubset.uncollected,
              ];
            case SeriesIssueBulkOperation.markAsUnread:
              return const [
                SeriesIssueSubset.all,
                SeriesIssueSubset.read,
                SeriesIssueSubset.collected,
                SeriesIssueSubset.uncollected,
              ];
          }
        }

        final availableSubsets = applicableSubsets(selectedOperation);
        if (!availableSubsets.contains(selectedSubset)) {
          selectedSubset = availableSubsets.first;
        }

        final selectedStart = rangeStart;
        final selectedEnd = rangeEnd;
        final startIssueNumber = issues[selectedStart - 1].issueNumber;
        final endIssueNumber = issues[selectedEnd - 1].issueNumber;
        final affectedCount = countAffectedIssue(
          selectionMode: selectedMode,
          issues: issues,
          existingByIssueId: existingByIssueId,
          subset: selectedMode == SeriesIssueSelectionMode.predefined
              ? selectedSubset
              : null,
          startOrderIndex: selectedMode == SeriesIssueSelectionMode.range
              ? selectedStart
              : null,
          endOrderIndex: selectedMode == SeriesIssueSelectionMode.range
              ? selectedEnd
              : null,
        );

        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Action",
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const VGap(8),
              ChoiceRows<SeriesIssueBulkOperation>(
                choices: [
                  for (final operation in SeriesIssueBulkOperation.values)
                    (
                      value: operation,
                      label: operationLabel(operation),
                      icon: null,
                    ),
                ],
                selected: {selectedOperation},
                onSelected: isApplying
                    ? null
                    : (value) => setModalState(() => selectedOperation = value),
              ),
              if (selectedOperation == SeriesIssueBulkOperation.markAsRead) ...[
                const VGap(16),
                Text(
                  "When did you read them?",
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const VGap(8),
                ChoiceRows<ReadWhen>(
                  choices: [
                    for (final when in ReadWhen.values)
                      (
                        value: when,
                        label: switch (pickedDate) {
                          final date? when when == ReadWhen.picked =>
                            DateFormatter.comicDate(date),
                          _ => when.label,
                        },
                        icon: when.icon,
                      ),
                  ],
                  selected: {readWhen},
                  onSelected: isApplying
                      ? null
                      : (when) async {
                          if (when == ReadWhen.picked) {
                            final date = await pickReadDate(
                              context,
                              initial: pickedDate,
                            );
                            if (date == null || !context.mounted) return;
                            pickedDate = date;
                          }
                          setModalState(() => readWhen = when);
                        },
                ),
              ],
              const VGap(16),
              Text(
                "Selection method",
                style: Theme.of(
                  context,
                ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
              const VGap(8),
              ConnectedButtonGroup<SeriesIssueSelectionMode>(
                buttons: [
                  for (final value in SeriesIssueSelectionMode.values)
                    ConnectedButton(
                      value: value,
                      label: selectionModeLabel(value),
                    ),
                ],
                selected: selectedMode,
                onSelected: isApplying
                    ? null
                    : (value) => setModalState(() => selectedMode = value),
              ),
              const VGap(12),
              if (selectedMode == SeriesIssueSelectionMode.predefined)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Apply to",
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const VGap(8),
                    ChoiceRows<SeriesIssueSubset>(
                      choices: [
                        for (final subset in availableSubsets)
                          (
                            value: subset,
                            label: subsetLabel(subset),
                            icon: null,
                          ),
                      ],
                      selected: {selectedSubset},
                      onSelected: isApplying
                          ? null
                          : (value) =>
                                setModalState(() => selectedSubset = value),
                    ),
                  ],
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Issue range",
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          "#$startIssueNumber – #$endIssueNumber",
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const VGap(12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            initialValue: startIssueNumber,
                            decoration: const InputDecoration(
                              labelText: "From issue #",
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            enabled: !isApplying,
                            onChanged: (v) {
                              if (v.isEmpty) return;
                              final idx = findClosestIssueIndex(
                                issues,
                                v,
                                startAfter: null,
                              );
                              if (idx != null && idx + 1 <= rangeEnd) {
                                setModalState(() {
                                  rangeStart = idx + 1;
                                });
                              }
                            },
                          ),
                        ),
                        const HGap(12),
                        Expanded(
                          child: TextFormField(
                            initialValue: endIssueNumber,
                            decoration: const InputDecoration(
                              labelText: "To issue #",
                              isDense: true,
                            ),
                            keyboardType: TextInputType.number,
                            enabled: !isApplying,
                            onChanged: (v) {
                              if (v.isEmpty) return;
                              final idx = findClosestIssueIndex(
                                issues,
                                v,
                                startAfter: rangeStart - 1,
                              );
                              if (idx != null && idx + 1 <= totalIssues) {
                                setModalState(() {
                                  rangeEnd = idx + 1;
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              const VGap(12),
              Container(
                width: double.infinity,
                padding: context.spaced(
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadius.cover),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      operationLabel(selectedOperation),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "$affectedCount ${affectedCount == 1 ? 'Issue' : 'Issues'}",
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const VGap(16),
              Row(
                children: [
                  TextButton(
                    onPressed: isApplying
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text("Cancel"),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: isApplying || affectedCount == 0
                        ? null
                        : () async {
                            setModalState(() {
                              isApplying = true;
                            });
                            try {
                              await applySeriesIssueBulkAction(
                                context: context,
                                ref: ref,
                                seriesId: seriesId,
                                seriesName: seriesName,
                                operation: selectedOperation,
                                readAt: switch (readWhen) {
                                  ReadWhen.today => DateTime.now().toUtc(),
                                  ReadWhen.picked => pickedDate?.toUtc(),
                                  ReadWhen.unknown => null,
                                },
                                selectionMode: selectedMode,
                                issues: issues,
                                subset:
                                    selectedMode ==
                                        SeriesIssueSelectionMode.predefined
                                    ? selectedSubset
                                    : null,
                                startOrderIndex:
                                    selectedMode ==
                                        SeriesIssueSelectionMode.range
                                    ? selectedStart
                                    : null,
                                endOrderIndex:
                                    selectedMode ==
                                        SeriesIssueSelectionMode.range
                                    ? selectedEnd
                                    : null,
                              );
                            } finally {
                              if (context.mounted) {
                                setModalState(() {
                                  isApplying = false;
                                });
                              }
                            }
                          },
                    child: isApplying
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: StarLoader(),
                          )
                        : const Text("Apply"),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}
