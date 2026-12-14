import "package:auto_route/auto_route.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/entities.dart";
import "package:takion/src/presentation/shared/widgets/details_property_card.dart";

class SeriesInfoCard extends StatelessWidget {
  const SeriesInfoCard({super.key, required this.details});

  final SeriesDetails details;

  @override
  Widget build(BuildContext context) {
    final start = details.yearBegan;
    final end = details.yearEnd;
    final years = (start == null && end == null)
        ? null
        : (start != null && end != null)
        ? "$start to $end"
        : (start != null)
        ? "$start to now"
        : "Until $end";

    final status = details.status?.trim();
    final lowerStatus = status?.toLowerCase() ?? "";

    return DetailsPropertyCard(
      items: [
        DetailPropertyItem(
          label: "Status",
          value: status,
          icon: Icons.flag_outlined,
          tone: lowerStatus.contains("cancel")
              ? DetailTone.warning
              : lowerStatus.contains("ongoing") ||
                    lowerStatus.contains("active")
              ? DetailTone.good
              : DetailTone.plain,
        ),
        DetailPropertyItem(
          label: "Type",
          value: details.seriesType?.name,
          icon: Icons.menu_book_outlined,
        ),
        DetailPropertyItem(
          label: "Published",
          value: years,
          icon: Icons.calendar_today_outlined,
        ),
        DetailPropertyItem(
          label: "Issues",
          value: details.issueCount?.toString(),
          icon: Icons.layers_outlined,
        ),
        DetailPropertyItem(
          label: "Volume",
          value: details.volume?.toString(),
          icon: Icons.collections_bookmark_outlined,
        ),
        if (details.imprint case final imprint?)
          DetailPropertyItem(
            label: "Imprint",
            value: imprint.name,
            icon: Icons.local_offer_outlined,
            onTap: () =>
                context.pushRoute(ImprintDetailsRoute(imprintId: imprint.id)),
          ),
      ],
    );
  }
}
