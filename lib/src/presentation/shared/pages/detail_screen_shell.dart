import "dart:math" as math;
import "dart:ui";

import "package:auto_route/auto_route.dart";
import "package:cached_network_image/cached_network_image.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/core/theme/app_spacing.dart";
import "package:takion/src/core/errors/error_mapper.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/theme/app_shapes.dart";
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
    required this.toImageUrl,
    this.toFallbackImageUrl,
    required this.toHeroTag,
    required this.toTitle,
    this.toMeta,
    this.toFavorite,
    this.toActions,
    this.onRefresh,
    this.onRetry,
    this.onShare,
    this.onOpenInBrowser,
    this.onAddToReadingList,
    required this.sheetContentBuilder,
    this.heroWidth = 220,
    this.heroHeight = 220,
    this.heroFit = BoxFit.cover,
    this.heroBorderRadius = 12,
    this.heroImageAlignment = Alignment.topCenter,
    this.circular = false,
    this.showHero = true,
    this.headerBackground,
    this.imageHeaders,
  });

  final AsyncValue<T> asyncValue;
  final int? entityId;
  final String? loadingImageUrl;
  final String entityType;
  final String? Function(T data) toImageUrl;
  final String? Function(T data)? toFallbackImageUrl;
  final String Function(T data) toHeroTag;
  final String Function(T data) toTitle;

  /// The lines, button and actions of the [DetailSheetHeader].
  final List<Widget> Function(T data)? toMeta;
  final Widget Function(T data)? toFavorite;
  final Widget Function(T data)? toActions;
  final void Function(T data)? onRefresh;
  final VoidCallback? onRetry;
  final void Function(T data)? onShare;
  final void Function(T data)? onOpenInBrowser;
  final VoidCallback? onAddToReadingList;
  final Iterable<Widget> Function(BuildContext context, T data, WidgetRef ref)
  sheetContentBuilder;
  final double heroWidth;
  final double heroHeight;
  final BoxFit heroFit;
  final double heroBorderRadius;
  final Alignment heroImageAlignment;
  final bool circular;
  final bool showHero;
  final Iterable<Widget> Function(BuildContext context, T data)?
  headerBackground;
  final Map<String, String>? imageHeaders;

  static const _headerHeight = 350.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RouteArrival(
    isReady: asyncValue.hasValue,
    builder: (context, showContent, coverKey) {
      if (asyncValue.hasValue && showContent) {
        return _buildData(context, ref, asyncValue.requireValue, coverKey);
      }
      if (asyncValue.hasError && !asyncValue.isLoading) {
        return _buildError(context, asyncValue.error!);
      }
      return _buildLoading(context, ref, coverKey);
    },
  );

  Widget _buildLoading(BuildContext context, WidgetRef ref, Key coverKey) {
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
    final sheetTop = screenHeight * (1.0 - DetailLayout.sheetSize);
    final heroSize = _heroSize(context);
    final effectiveLoadingHeight = math.max(_headerHeight, sheetTop + 48);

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
                // The cover from the list lands here while the page loads.
                if (showHero && hasImage && entityId != null)
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 8.0,
                    bottom: (effectiveLoadingHeight - sheetTop) + 6.0,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Hero(
                        key: coverKey,
                        tag: entityType == "series"
                            ? "series-$entityId"
                            : "$entityType-image-$entityId",
                        transitionOnUserGestures: true,
                        child: GestureDetector(
                          child: _buildHeroClip(
                            context,
                            imageUrl: effectiveLoadingImage,
                            title: "",
                            width: heroSize.$1,
                            height: heroSize.$2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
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
                  // The header of the loaded page, with gaps in it.
                  SliverToBoxAdapter(
                    child: ShimmerWidget(
                      child: DetailSheetHeader.loading(
                        hasFavorite: toFavorite != null,
                      ),
                    ),
                  ),
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: SpacedPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DetailLayout.margin,
                      ),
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

  /// The summary and details below the header, as lines of text.
  Widget _buildLoadingBody(BuildContext context) {
    final theme = Theme.of(context);
    final body = theme.textTheme.bodyMedium;
    return ShimmerWidget(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          const VGap(20),
          for (final width in const <double>[300, 280, 220])
            SkeletonLine(width: width, style: body),
          const VGap(20),
          SkeletonLine(width: 90, style: theme.textTheme.titleMedium),
          const VGap(8),
          for (final width in const <double>[140, 110, 160])
            SpacedPadding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 100,
                    child: SkeletonLine(width: 70, style: body),
                  ),
                  Flexible(
                    child: SkeletonLine(width: width, style: body),
                  ),
                ],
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

  Widget _buildData(BuildContext context, WidgetRef ref, T data, Key coverKey) {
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
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final topPadding = MediaQuery.paddingOf(context).top;
    final sheetTop = screenHeight * (1.0 - DetailLayout.sheetSize);
    final effectiveHeaderHeight = math.max(_headerHeight, sheetTop + 48);

    final (effectiveHeroWidth, effectiveHeroHeight) = _heroSize(context);

    return Scaffold(
      body: SheetCoverScope(
        child: Stack(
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
                        imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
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
                            scaffoldBg.withValues(alpha: 0.75),
                            Colors.transparent,
                            scaffoldBg.withValues(alpha: 0.75),
                          ],
                          stops: const [0.0, 0.5, 1.0],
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
                      child: SheetCoverHero(
                        child: Center(
                          child: hasImage
                              ? Hero(
                                  key: coverKey,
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
                                      imageUrl: imageUrl,
                                      fallbackImageUrl: fallbackImageUrl,
                                      title: title,
                                      width: effectiveHeroWidth,
                                      height: effectiveHeroHeight,
                                    ),
                                  ),
                                )
                              : _buildHeroClip(
                                  context,
                                  imageUrl: imageUrl,
                                  fallbackImageUrl: fallbackImageUrl,
                                  title: title,
                                  width: effectiveHeroWidth,
                                  height: effectiveHeroHeight,
                                ),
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
                          SpacedPadding(
                            padding: context.spaced(
                              const EdgeInsets.only(right: 8),
                            ),
                            child: Center(
                              child: AnimatedContainer(
                                duration: AppMotion.of(
                                  context,
                                  const Duration(milliseconds: 250),
                                ),
                                padding: context.spaced(
                                  const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerHigh
                                      .withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.group,
                                  ),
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
                                      child: StarLoader(
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                    const HGap(6),
                                    Text(
                                      "Updating...",
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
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
                          SpacedPadding(
                            padding: context.spaced(
                              const EdgeInsets.only(right: 8),
                            ),
                            child: Center(
                              child: Container(
                                padding: context.spaced(
                                  const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                ),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.errorContainer
                                      .withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.group,
                                  ),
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
                                    const HGap(6),
                                    Text(
                                      "Cached",
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: theme
                                                .colorScheme
                                                .onErrorContainer,
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        SpacedPadding(
                          padding: context.spaced(
                            const EdgeInsets.only(right: 8),
                          ),
                          child: Center(
                            child: EntityDetailActions(
                              style: detailHeaderIconButtonStyle(theme),
                              onAddToReadingList: onAddToReadingList,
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
              initialChildSize: DetailLayout.sheetSize,
              minChildSize: DetailLayout.sheetSize,
              maxChildSize: DetailLayout.sheetMaxSize,
              snap: true,
              snapSizes: const [
                DetailLayout.sheetSize,
                DetailLayout.sheetMaxSize,
              ],
              builder: (context, scrollController) {
                return Material(
                  color: theme.colorScheme.surface,
                  borderRadius: DetailLayout.sheetRadius,
                  clipBehavior: Clip.antiAlias,
                  child: FadeInOnce(
                    child: CustomScrollView(
                      controller: scrollController,
                      slivers: [
                        SliverToBoxAdapter(
                          child: DetailSheetHeader(
                            title: title,
                            meta: toMeta?.call(data) ?? const [],
                            favorite: toFavorite?.call(data),
                            actions: toActions?.call(data),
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
      ),
    );
  }

  /// The picture's size, kept clear of the sheet below it.
  (double, double) _heroSize(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final sheetTop = screen.height * (1.0 - DetailLayout.sheetSize);
    final available = sheetTop - MediaQuery.paddingOf(context).top - 24.0;
    final maxHeight = math.max(120.0, available);
    if (circular) {
      final size = math.min(math.min(heroWidth, heroHeight), maxHeight);
      return (size, size);
    }
    return (
      math.min(heroWidth, math.max(120.0, screen.width - 40.0)),
      math.min(heroHeight, maxHeight),
    );
  }

  Widget _buildHeroClip(
    BuildContext context, {
    required String? imageUrl,
    String? fallbackImageUrl,
    required String title,
    required double width,
    required double height,
  }) {
    final hasImage = imageUrl != null && imageUrl.isNotEmpty;
    final effectiveAlignment = heroFit == BoxFit.contain
        ? Alignment.center
        : heroImageAlignment;

    final content = SizedBox(
      width: width,
      height: height,
      child: hasImage
          ? _CachedImageWithFallback(
              imageUrl: imageUrl,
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
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Center(
        child: Text(
          initials(name),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSecondaryContainer,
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
