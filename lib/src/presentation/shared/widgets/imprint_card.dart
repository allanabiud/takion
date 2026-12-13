import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

/// A row that opens an imprint's page.
class ImprintCard extends ConsumerWidget {
  const ImprintCard({super.key, required this.imprintId, required this.name});

  final int imprintId;
  final String name;

  static const double _logoSize = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final imageUrl = imprintId > 0
        ? ref.watch(imprintImageStreamProvider(imprintId)).value
        : null;

    return GroupedSurface(
      horizontalMargin: 0,
      isFirst: true,
      isLast: true,
      onTap: () => context.pushRoute(ImprintDetailsRoute(imprintId: imprintId)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        child: Row(
          children: [
            EntityCover(
              imageUrl: imageUrl,
              placeholderLabel: initials(name),
              width: _logoSize,
              height: _logoSize,
              borderRadius: AppRadius.cover,
              aspectRatio: 1,
              iconSize: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
