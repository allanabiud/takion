import "dart:ui";
import "package:cached_network_image/cached_network_image.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";

class IssueDetailsSkeleton extends StatelessWidget {
  const IssueDetailsSkeleton({super.key, this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DetailScreenSkeleton(
      body: _buildShimmerBody(),
      header: Stack(
        fit: StackFit.expand,
        children: [
          if (imageUrl != null && imageUrl!.isNotEmpty)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                memCacheWidth: 720,
              ),
            )
          else
            ColoredBox(color: theme.colorScheme.surfaceContainerHighest),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  theme.colorScheme.surface.withValues(alpha: 0.75),
                  Colors.transparent,
                  theme.colorScheme.surface.withValues(alpha: 0.75),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
          Center(
            child: Container(
              width: 180,
              height: 270,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: imageUrl != null && imageUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: imageUrl!,
                        fit: BoxFit.cover,
                        memCacheWidth: 720,
                        errorWidget: (context, url, error) =>
                            const Icon(Icons.image, size: 48),
                      )
                    : const Icon(Icons.image, size: 48),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildShimmerBody() {
    return ShimmerWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 3),
                    SkeletonBox(height: 22, width: 220, borderRadius: 4),
                    SizedBox(height: 11),
                    SkeletonBox(height: 16, width: 180, borderRadius: 4),
                    SizedBox(height: 16),
                    SkeletonBox(height: 16, width: 200, borderRadius: 4),
                    SizedBox(height: 8),
                  ],
                ),
              ),
              SizedBox(width: 12),
              SkeletonBox(height: 44, width: 44, borderRadius: 12),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            spacing: 8,
            children: [
              Expanded(child: SkeletonBox(height: 64, borderRadius: 12)),
              Expanded(child: SkeletonBox(height: 64, borderRadius: 12)),
              Expanded(child: SkeletonBox(height: 64, borderRadius: 12)),
            ],
          ),
          const SizedBox(height: 24),
          const SkeletonBox(height: 18, width: 90, borderRadius: 4),
          const SizedBox(height: 12),
          const SkeletonBox(
            height: 14,
            width: double.infinity,
            borderRadius: 4,
          ),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, width: 280, borderRadius: 4),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, width: 220, borderRadius: 4),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, width: 120, borderRadius: 4),
          const SizedBox(height: 24),
          const SkeletonBox(height: 18, width: 80, borderRadius: 4),
          const SizedBox(height: 12),
          SizedBox(
            height: 148,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              padding: EdgeInsets.zero,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SkeletonBox(width: 95, height: 148, borderRadius: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(height: 18, width: 100, borderRadius: 4),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              padding: EdgeInsets.zero,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SkeletonBox(width: 95, height: 132, borderRadius: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(height: 18, width: 70, borderRadius: 4),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              padding: EdgeInsets.zero,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SkeletonBox(width: 100, height: 132, borderRadius: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(height: 18, width: 60, borderRadius: 4),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              padding: EdgeInsets.zero,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SkeletonBox(width: 100, height: 132, borderRadius: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(height: 18, width: 90, borderRadius: 4),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              padding: EdgeInsets.zero,
              itemBuilder: (_, _) => const Padding(
                padding: EdgeInsets.only(right: 12),
                child: SkeletonBox(width: 100, height: 132, borderRadius: 12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SkeletonBox(height: 18, width: 70, borderRadius: 4),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(
              5,
              (_) => const SkeletonBox(height: 28, width: 80, borderRadius: 14),
            ),
          ),
          const SizedBox(height: 24),
          const SkeletonBox(height: 18, width: 80, borderRadius: 4),
          const SizedBox(height: 12),
          ...List.generate(
            6,
            (_) => const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: SkeletonBox(height: 14, borderRadius: 4),
                  ),
                  SizedBox(width: 8),
                  Expanded(child: SkeletonBox(height: 14, borderRadius: 4)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const SkeletonBox(height: 12, width: 160, borderRadius: 4),
        ],
      ),
    );
  }
}
