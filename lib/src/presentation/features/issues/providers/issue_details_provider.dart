import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/providers/keep_alive_for.dart";
import "package:takion/src/presentation/providers/providers.dart";

/// Full response, since normalized tables drop fields like variants and reprints.
final issueDetailsProvider = FutureProvider.autoDispose
    .family<IssueDetails, int>((ref, id) async {
      final issue = await ref
          .watch(catalogRepositoryProvider)
          .getIssueDetails(id, forceRefresh: false);
      // Opening it again shows the whole page at once. A failure is not kept,
      // so that it is tried again.
      if (ref.mounted) ref.keepAliveFor(const Duration(minutes: 5));
      return issue;
    });
