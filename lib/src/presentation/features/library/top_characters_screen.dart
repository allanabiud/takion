import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/presentation/features/library/providers/library_stats_models.dart";
import "package:takion/src/presentation/features/library/widgets/top_entity_tile.dart";

@RoutePage()
class TopCharactersScreen extends StatelessWidget {
  final List<EntityStat> characters;

  const TopCharactersScreen({super.key, required this.characters});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Top characters")),
      body: ListView.builder(
        padding: context.spaced(const EdgeInsets.symmetric(vertical: 8)),
        itemCount: characters.length,
        itemBuilder: (context, index) {
          return TopEntityTile(
            index: index,
            entity: characters[index],
            kind: TopEntityKind.character,
            isLast: index == characters.length - 1,
          );
        },
      ),
    );
  }
}
