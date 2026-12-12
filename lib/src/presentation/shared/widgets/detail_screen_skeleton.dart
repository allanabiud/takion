import "dart:math" as math;

import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class DetailScreenSkeleton extends StatelessWidget {
  const DetailScreenSkeleton({super.key, required this.header, this.body});

  final Widget header;
  final Widget? body;

  /// Reaches a little under the sheet, like on the loaded page.
  static double headerHeight(BuildContext context) => math.max(
    350,
    MediaQuery.sizeOf(context).height * (1 - DetailLayout.sheetSize) + 48,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Stack(
        children: [
          SizedBox(
            height: headerHeight(context),
            child: Stack(fit: StackFit.expand, children: [header]),
          ),
          DraggableScrollableSheet(
            initialChildSize: DetailLayout.sheetSize,
            minChildSize: DetailLayout.sheetSize,
            maxChildSize: DetailLayout.sheetMaxSize,
            snap: true,
            snapSizes: const [
              DetailLayout.sheetSize,
              DetailLayout.sheetMaxSize,
            ],
            builder: (context, scrollController) => DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: DetailLayout.sheetRadius,
              ),
              child: CustomScrollView(
                controller: scrollController,
                slivers: [
                  const SliverToBoxAdapter(child: DetailDragHandle()),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child:
                          body ??
                          ShimmerWidget(
                            child: Column(
                              children: [
                                _buildSkeletonRow(),
                                const SizedBox(height: 16),
                                _buildSkeletonRow(),
                                const SizedBox(height: 16),
                                _buildSkeletonRow(),
                              ],
                            ),
                          ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _buildSkeletonRow() {
  return const Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SkeletonBox(width: 60, height: 80, borderRadius: 8),
      SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(height: 14),
            SizedBox(height: 10),
            SkeletonBox(height: 12, width: 200),
            SizedBox(height: 10),
            SkeletonBox(height: 12, width: 140),
          ],
        ),
      ),
    ],
  );
}
