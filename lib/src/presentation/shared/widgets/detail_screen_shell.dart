import "dart:math" as math;
import "dart:ui";

import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:material_ui/material_ui.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/domain/common/string_extensions.dart";
import "package:takion/src/presentation/shared/widgets/async_state_panel.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/image_error_placeholder.dart";

class DetailScreenShell<T> extends ConsumerWidget {
  const DetailScreenShell({
    super.key,
    required this.asyncValue,
    this.entityId,
    this.loadingImageUrl,
    required this.entityType,
    this.initialChildSize = 0.60,
    required this.toImageUrl,
    this.toFallbackImageUrl,
    required this.toHeroTag,
    required this.toTitle,
    this.toSubtitle,
    this.toHeaderExtra,
    this.toTrailingHeaderAction,
    this.onRefresh,
    this.onRetry,
    this.onShare,
    this.onOpenInBrowser,
    this.appBarTrailingAction,
    required this.sheetContentBuilder,
    this.heroWidth = 220,
    this.heroHeight = 220,
    this.heroFit = BoxFit.cover,
    this.heroBorderRadius = 12,
    this.heroImageAlignment = Alignment.topCenter,
    this.circular = false,
    this.headerHeight = 350,
    this.showHero = true,
    this.headerBackground,
    this.imageHeaders,
  });

  final AsyncValue<T> asyncValue;
  final int? entityId;
  final String? loadingImageUrl;
  final String entityType;
  final double initialChildSize;
  final String? Function(T data) toImageUrl;
  final String? Function(T data)? toFallbackImageUrl;
  final String Function(T data) toHeroTag;
  final String Function(T data) toTitle;
  final String? Function(T data)? toSubtitle;
  final Widget? Function(T data)? toHeaderExtra;
  final Widget? Function(T data)? toTrailingHeaderAction;
  final void Function(T data)? onRefresh;
  final VoidCallback? onRetry;
  final void Function(T data)? onShare;
  final void Function(T data)? onOpenInBrowser;
  final Widget Function(T data)? appBarTrailingAction;
  final Iterable<Widget> Function(BuildContext context, T data, WidgetRef ref)
  sheetContentBuilder;
  final double heroWidth;
  final double heroHeight;
  final BoxFit heroFit;
  final double heroBorderRadius;
  final Alignment heroImageAlignment;
  final bool circular;
  final double headerHeight;
  final bool showHero;
  final Iterable<Widget> Function(BuildContext context, T data)?
  headerBackground;
  final Map<String, String>? imageHeaders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (asyncValue.hasValue) {
      return _buildData(context, ref, asyncValue.requireValue);
    }
    return asyncValue.when(
      loading: () => _buildLoading(context, ref),
      error: (error, _) => _buildError(context, error),
      data: (data) => _buildData(context, ref, data),
    );
  }

  Widget _buildLoading(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scaffoldBg = theme.colorScheme.surface;
    final fallbackLoadingImage = entityId != null
        ? watchEntityImageUrl(ref, entityType, entityId)
        : null;
    final effectiveLoadingImage =
        (loadingImageUrl != null && loadingImageUrl!.isNotEmpty)
        ? loadingImageUrl
        : fallbackLoadingImage;
    final hasImage =
        effectiveLoadingImage != null && effectiveLoadingImage.isNotEmpty;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final sheetTop = screenHeight * (1.0 - initialChildSize);
    final effectiveLoadingHeight = math.max(headerHeight, sheetTop + 48);

    return Scaffold(
      body: Stack(
        children: [
          SizedBox(
            height: effectiveLoadingHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage) ...[
                  ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                    child: CachedNetworkImage(
                      imageUrl: effectiveLoadingImage,
                      fit: BoxFit.cover,
                      memCacheWidth: 720,
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          scaffoldBg.withValues(alpha: 0.75),
                          Colors.transparent,
                          scaffoldBg.withValues(alpha: 0.75),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                    ),
                  ),
                ] else
                  ColoredBox(color: scaffoldBg),
              ],
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: initialChildSize,
            minChildSize: initialChildSize,
            maxChildSize: 0.9,
            snap: true,
            snapSizes: [initialChildSize, 0.9],
            builder: (context, scrollController) => DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: CustomScrollView(
                controller: scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 8),
                        child: Container(
                          width: 32,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurfaceVariant
                                .withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: _buildLoadingBody(context),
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

  Widget _buildLoadingBody(BuildContext context) {
    return ShimmerWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonBox(height: 22, width: 200, borderRadius: 4),
          const SizedBox(height: 24),
          const SkeletonBox(
            height: 14,
            width: double.infinity,
            borderRadius: 4,
          ),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, width: 240, borderRadius: 4),
          const SizedBox(height: 8),
          const SkeletonBox(height: 14, width: 180, borderRadius: 4),
          const SizedBox(height: 24),
          const SkeletonBox(height: 18, width: 100, borderRadius: 4),
          const SizedBox(height: 12),
          ...List.generate(
            3,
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
        ],
      ),
    );
  }

  Widget _buildError(BuildContext context, Object error) {
    final failure = ErrorMapper.fromException(error);
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: AsyncStatePanel.fromFailure(failure: failure, onRetry: onRetry),
      ),
    );
  }

  Widget _buildData(BuildContext context, WidgetRef ref, T data) {
    final theme = Theme.of(context);
    final scaffoldBg = theme.colorScheme.surface;
    final isRevalidating =
        asyncValue.isRefreshing ||
        (asyncValue.isLoading && asyncValue.hasValue);
    final resolvedImageUrl = toImageUrl(data);
    final fallbackImageUrl = toFallbackImageUrl?.call(data);
    final cachedDbImage = entityId != null
        ? watchEntityImageUrl(ref, entityType, entityId)
        : null;
    final imageUrl = (resolvedImageUrl != null && resolvedImageUrl.isNotEmpty)
        ? resolvedImageUrl
        : (fallbackImageUrl != null && fallbackImageUrl.isNotEmpty
              ? fallbackImageUrl
              : cachedDbImage);
    final heroTag = toHeroTag(data);
    final title = toTitle(data);
    final subtitle = toSubtitle?.call(data);
    final headerExtra = toHeaderExtra?.call(data);
    final trailingHeaderAction = toTrailingHeaderAction?.call(data);
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final topPadding = MediaQuery.paddingOf(context).top;
    final sheetTop = screenHeight * (1.0 - initialChildSize);
    final effectiveHeaderHeight = math.max(headerHeight, sheetTop + 48);
    final availableHeroHeight = sheetTop - topPadding - 14.0;

    final double effectiveHeroWidth;
    final double effectiveHeroHeight;

    if (circular) {
      final maxCircularSize = math.max(120.0, availableHeroHeight - 10.0);
      final size = math.min(math.min(heroWidth, heroHeight), maxCircularSize);
      effectiveHeroWidth = size;
      effectiveHeroHeight = size;
    } else {
      final maxHeight = math.max(120.0, availableHeroHeight - 10.0);
      final maxWidth = math.max(120.0, screenWidth - 40.0);
      effectiveHeroWidth = math.min(heroWidth, maxWidth);
      effectiveHeroHeight = math.min(heroHeight, maxHeight);
    }

    return Scaffold(
      body: Stack(
        children: [
          SizedBox(
            height: effectiveHeaderHeight,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (headerBackground != null)
                  ...headerBackground!(context, data)
                else ...[
                  if (hasImage)
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: _CachedImageWithFallback(
                        imageUrl: imageUrl,
                        fallbackImageUrl: fallbackImageUrl,
                        fit: BoxFit.cover,
                        httpHeaders: imageHeaders,
                        placeholder: (context, url) => ColoredBox(
                          color: theme.colorScheme.surfaceContainerHighest,
                        ),
                        errorWidget: (context, url, error) =>
                            imageErrorPlaceholder(
                              context,
                              url,
                              error,
                              label: null,
                            ),
                      ),
                    )
                  else
                    ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.55),
                          Colors.transparent,
                          scaffoldBg,
                        ],
                        stops: const [0.0, 0.3, 1.0],
                      ),
                    ),
                  ),
                ],
                if (showHero)
                  Positioned(
                    top: topPadding + 8.0,
                    bottom: (effectiveHeaderHeight - sheetTop) + 6.0,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: hasImage
                          ? Hero(
                              tag: heroTag,
                              transitionOnUserGestures: true,
                              child: GestureDetector(
                                onTap: () => context.pushRoute(
                                  ImagePreviewRoute(
                                    imageUrl: imageUrl,
                                    title: title,
                                    heroTag: heroTag,
                                  ),
                                ),
                                child: _buildHeroClip(
                                  context,
                                  data,
                                  title,
                                  hasImage,
                                  effectiveHeroWidth,
                                  effectiveHeroHeight,
                                ),
                              ),
                            )
                          : _buildHeroClip(
                              context,
                              data,
                              title,
                              hasImage,
                              effectiveHeroWidth,
                              effectiveHeroHeight,
                            ),
                    ),
                  ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    leading: Center(
                      child: BackButton(
                        style: detailHeaderIconButtonStyle(theme),
                      ),
                    ),
                    actions: [
                      if (isRevalidating)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHigh
                                    .withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: theme.colorScheme.primary.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    "Updating...",
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      else if (asyncValue.hasError)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.errorContainer
                                    .withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: theme.colorScheme.error.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.cloud_off_outlined,
                                    size: 12,
                                    color: theme.colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    "Cached",
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: theme.colorScheme.onErrorContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Center(
                          child: appBarTrailingAction != null
                              ? appBarTrailingAction!(data)
                              : EntityDetailActions(
                                  style: detailHeaderIconButtonStyle(theme),
                                  onRefresh: onRefresh != null
                                      ? () => onRefresh!(data)
                                      : null,
                                  onShare: onShare != null
                                      ? () => onShare!(data)
                                      : null,
                                  onOpenInBrowser: onOpenInBrowser != null
                                      ? () => onOpenInBrowser!(data)
                                      : null,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: initialChildSize,
            minChildSize: initialChildSize,
            maxChildSize: 0.9,
            snap: true,
            snapSizes: [initialChildSize, 0.9],
            builder: (context, scrollController) {
              return ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: Container(
                  color: theme.colorScheme.surface,
                  child: CustomScrollView(
                    controller: scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              Center(
                                child: Container(
                                  width: 32,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.4),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          title,
                                          style: theme.textTheme.titleLarge
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        if (subtitle != null) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            subtitle,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                                  color: theme
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (trailingHeaderAction != null) ...[
                                    const SizedBox(width: 16),
                                    trailingHeaderAction,
                                  ],
                                ],
                              ),
                              if (headerExtra != null) ...[
                                const SizedBox(height: 12),
                                headerExtra,
                              ],
                            ],
                          ),
                        ),
                      ),
                      ...sheetContentBuilder(context, data, ref),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: MediaQuery.of(context).padding.bottom + 24,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeroClip(
    BuildContext context,
    T data,
    String title,
    bool hasImage,
    double width,
    double height,
  ) {
    final imageUrl = hasImage ? toImageUrl(data) : null;
    final fallbackImageUrl = toFallbackImageUrl?.call(data);
    final effectiveAlignment = heroFit == BoxFit.contain
        ? Alignment.center
        : heroImageAlignment;

    final content = SizedBox(
      width: width,
      height: height,
      child: hasImage
          ? _CachedImageWithFallback(
              imageUrl: imageUrl!,
              fallbackImageUrl: fallbackImageUrl,
              fit: heroFit,
              alignment: effectiveAlignment,
              httpHeaders: imageHeaders,
              placeholder: (context, url) => bannerPlaceholder(context, title),
              errorWidget: (context, url, error) =>
                  bannerPlaceholder(context, title),
            )
          : bannerPlaceholder(context, title),
    );

    final clipped = circular
        ? ClipOval(child: content)
        : ClipRRect(
            borderRadius: BorderRadius.circular(heroBorderRadius),
            child: content,
          );

    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: circular ? null : BorderRadius.circular(heroBorderRadius),
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: clipped,
    );
  }

  static Widget bannerPlaceholder(BuildContext context, String name) {
    return Container(
      color: Theme.of(
        context,
      ).colorScheme.primaryContainer.withValues(alpha: 0.8),
      child: Center(
        child: Text(
          initials(name),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 36,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _CachedImageWithFallback extends StatelessWidget {
  const _CachedImageWithFallback({
    required this.imageUrl,
    this.fallbackImageUrl,
    this.fit,
    this.alignment,
    this.httpHeaders,
    required this.placeholder,
    required this.errorWidget,
  });

  final String imageUrl;
  final String? fallbackImageUrl;
  final BoxFit? fit;
  final Alignment? alignment;
  final Map<String, String>? httpHeaders;
  final Widget Function(BuildContext context, String url) placeholder;
  final Widget Function(BuildContext context, String url, Object error)
  errorWidget;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      memCacheWidth: 720,
      alignment: alignment ?? Alignment.center,
      httpHeaders: httpHeaders,
      placeholder: placeholder,
      errorWidget: (context, url, error) {
        AppLogger.warning(
          "SuperHero/Primary character image failed to load for URL: $url",
          error: error,
        );
        final fallback = fallbackImageUrl;
        if (fallback == null || fallback.isEmpty) {
          return errorWidget(context, url, error);
        }
        return CachedNetworkImage(
          imageUrl: fallback,
          fit: fit,
          memCacheWidth: 720,
          alignment: alignment ?? Alignment.center,
          placeholder: placeholder,
          errorWidget: (context, fallbackUrl, fallbackError) {
            AppLogger.warning(
              "Fallback character image also failed to load for URL: $fallbackUrl",
              error: fallbackError,
            );
            return errorWidget(context, fallbackUrl, fallbackError);
          },
        );
      },
    );
  }
}
