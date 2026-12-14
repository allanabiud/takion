import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/features/characters/providers/character_details_provider.dart";
import "package:takion/src/presentation/features/issues/paged_issues_screen.dart";
import "package:takion/src/presentation/providers/providers.dart";

@RoutePage()
class CharacterIssuesScreen extends ConsumerWidget {
  const CharacterIssuesScreen({
    super.key,
    @pathParam required this.characterId,
  });

  final int characterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PagedIssuesScreen(
    owner: IssueListOwner.character,
    id: characterId,
    name: ref.watch(characterDetailsProvider(characterId)).value?.name ?? "",
  );
}
