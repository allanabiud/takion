import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/features/browse/providers/browse_providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

@RoutePage()
class ArcBrowseScreen extends StatelessWidget {
  const ArcBrowseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GenericBrowseScreen<ArcList>(
      title: "Browse story arcs",
      provider: arcBrowseProvider.call,
      emptyMessage: "No story arcs found.",
      skeleton: const RowsSkeleton(image: RowSkeletonImage.square),
      emptyIcon: Icons.search_off,
      itemBuilder: (context, item, index, total) => EntityListTile(
        entityType: "arc",
        entityId: item.id,
        name: item.name,
        isFirst: index == 0,
        isLast: index == total - 1,
        onTap: () => context.pushRoute(ArcDetailsRoute(arcId: item.id)),
      ),
    );
  }
}
