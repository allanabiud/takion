import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class SeriesAssociatedCard extends StatelessWidget {
  const SeriesAssociatedCard({super.key, required this.associated});

  final List<SeriesDetailsAssociated> associated;

  @override
  Widget build(BuildContext context) => TitledSection(
    title: "Associated series",
    child: DetailRows(
      icon: Icons.collections_bookmark_outlined,
      rows: [
        for (final entry in associated)
          (
            label: entry.series,
            onTap: () =>
                context.pushRoute(SeriesDetailsRoute(seriesId: entry.id)),
          ),
      ],
    ),
  );
}
