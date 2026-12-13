import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";
import "package:package_info_plus/package_info_plus.dart";
import "package:takion/src/core/constants/settings_keys.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/core/sync/periodic_sync_manager.dart";
import "package:takion/src/core/theme/app_motion.dart";
import "package:takion/src/data/common/services/drive_backup_service.dart";
import "package:takion/src/presentation/features/search/providers/search_state_provider.dart";
import "package:takion/src/presentation/features/sync/sync_pill.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/widgets/components.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

@RoutePage()
class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => MainScreenState();
}

class MainScreenState extends ConsumerState<MainScreen>
    with SingleTickerProviderStateMixin {
  static const _headerHeight = 64.0;

  final _searchButtonKey = GlobalKey();

  /// Where the search page grows from.
  Rect _searchOrigin = Rect.zero;
  static const titles = ["Home", "Releases", "Library"];

  late AnimationController _animController;
  late CurvedAnimation _anim;
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();

  bool _overlayVisible = false;

  void openSearch() {
    if (_overlayVisible &&
        _animController.status == AnimationStatus.completed) {
      return;
    }
    if (_animController.isAnimating) return;

    final button = _searchButtonKey.currentContext?.findRenderObject();
    final page = context.findRenderObject();
    if (button is RenderBox && page is RenderBox) {
      _searchOrigin =
          button.localToGlobal(Offset.zero, ancestor: page) & button.size;
    }
    _overlayVisible = true;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_overlayVisible) return;
      _animController.forward(from: 0.0);
    });
  }

  void _dismissSearch([VoidCallback? onComplete]) {
    _searchController.clear();
    _searchFocusNode.unfocus();
    _animController.reverse().then((_) {
      if (!mounted) return;
      setState(() => _overlayVisible = false);
      onComplete?.call();
    });
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    final target = ref.read(searchStateProvider).target;
    ref.read(searchStateProvider.notifier).addHistory(query);
    _searchFocusNode.unfocus();
    context.pushRoute(
      SearchResultsRoute(query: query, searchChoice: target.label),
    );
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _anim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeInOutCubic,
    );
    _animController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _searchFocusNode.requestFocus();
      }
    });
    _searchController.addListener(_onSearchChanged);
    ref.read(searchStateProvider);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final info = await PackageInfo.fromPlatform();
      final dao = ref.read(driftDatabaseProvider).settingsDao;
      final lastSeen = await dao.getString(
        SettingsKeys.lastSeenChangelogVersion,
      );
      if (lastSeen != info.version) {
        await dao.setString(
          SettingsKeys.lastSeenChangelogVersion,
          info.version,
        );
        if (!mounted) return;
        showChangelogSheet(context);
      }

      try {
        final driveService = ref.read(driveSyncServiceProvider);
        final db = ref.read(driftDatabaseProvider);
        await PeriodicSyncManager.instance.backupOnRestart(
          db: db,
          driveService: driveService,
        );
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _animController.dispose();
    _anim.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = Offset.zero & MediaQuery.sizeOf(context);
    final topPadding = MediaQuery.paddingOf(context).top;

    final mainContent = AutoTabsRouter(
      routes: const [HomeRoute(), ReleasesRoute(), LibraryRoute()],
      duration: AppMotion.of(context, AppMotion.fadeDuration),
      transitionBuilder: (context, child, animation) =>
          FadeTransition(opacity: animation, child: child),
      builder: (context, child) {
        final tabsRouter = context.tabsRouter;
        return PopScope(
          canPop: tabsRouter.activeIndex == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && tabsRouter.activeIndex != 0) {
              tabsRouter.setActiveIndex(0);
            }
          },
          child: Scaffold(
            appBar: AppBar(
              toolbarHeight: _headerHeight,
              titleSpacing: 16,
              title: _HeaderTitle(titles[tabsRouter.activeIndex]),
              actions: [
                const SyncPill(),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: "Scan barcode",
                  icon: const Icon(LucideIcons.scanBarcode, size: 26),
                  onPressed: () =>
                      context.pushRoute(const BarcodeScannerRoute()),
                ),
                IconButton(
                  tooltip: "Settings",
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => context.pushRoute(const SettingsRoute()),
                ),
                const SizedBox(width: 4),
              ],
            ),
            body: child,
            extendBody: true,
            bottomNavigationBar: FloatingNavBar(
              beside: DockButton(
                key: _searchButtonKey,
                icon: Icons.search,
                tooltip: "Search",
                onPressed: openSearch,
              ),
              selectedIndex: tabsRouter.activeIndex,
              onSelected: tabsRouter.setActiveIndex,
              items: const [
                (
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home,
                  label: "Home",
                ),
                (
                  icon: Icons.new_releases_outlined,
                  selectedIcon: Icons.new_releases,
                  label: "Releases",
                ),
                (
                  icon: Icons.collections_bookmark_outlined,
                  selectedIcon: Icons.collections_bookmark,
                  label: "Library",
                ),
              ],
            ),
          ),
        );
      },
    );

    return PopScope(
      canPop: !_overlayVisible,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _dismissSearch();
      },
      child: Stack(
        children: [
          IgnorePointer(ignoring: _overlayVisible, child: mainContent),
          if (_overlayVisible)
            GestureDetector(
              onTap: _dismissSearch,
              child: AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  return Opacity(
                    opacity: _anim.value * 0.5,
                    child: Container(color: Colors.black),
                  );
                },
              ),
            ),
          if (_overlayVisible)
            AnimatedBuilder(
              animation: _anim,
              builder: (context, _) {
                final t = _anim.value;
                final contentOpacity = ((t - 0.3) / 0.7).clamp(0.0, 1.0);
                final colors = Theme.of(context).colorScheme;

                return Positioned.fromRect(
                  rect: Rect.lerp(_searchOrigin, page, t)!,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      _searchOrigin.width / 2 * (1 - t),
                    ),
                    child: Material(
                      color: Color.lerp(
                        colors.primaryContainer,
                        colors.surfaceContainerHigh,
                        (t / 0.4).clamp(0.0, 1.0),
                      ),
                      // The page keeps its size and is uncovered as the
                      // button grows.
                      child: OverflowBox(
                        alignment: Alignment.topCenter,
                        minWidth: page.width,
                        maxWidth: page.width,
                        minHeight: page.height,
                        maxHeight: page.height,
                        child: Opacity(
                          opacity: contentOpacity,
                          child: Column(
                            children: [
                              SizedBox(height: topPadding),
                              SizedBox(
                                height: 56,
                                child: _buildSearchFieldRow(),
                              ),
                              Expanded(child: _buildSearchBody()),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSearchFieldRow() {
    final showClearButton = _searchController.text.isNotEmpty;
    final target = ref.watch(searchStateProvider).target;

    return Row(
      children: [
        const HGap(8),
        IconButton(
          tooltip: "Back",
          icon: const Icon(Icons.arrow_back),
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: _dismissSearch,
        ),
        Expanded(
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            textAlignVertical: TextAlignVertical.center,
            decoration: InputDecoration(
              hintText: target.hint,
              border: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.only(left: 12),
            ),
            onSubmitted: (_) => _submitSearch(),
          ),
        ),
        if (showClearButton)
          IconButton(
            tooltip: "Clear",
            icon: const Icon(Icons.close, size: 24),
            onPressed: _searchController.clear,
          )
        else
          const SizedBox(width: 48),
        IconButton(
          tooltip: "Scan barcode",
          icon: const Icon(LucideIcons.scanBarcode),
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: () => context.pushRoute(const BarcodeScannerRoute()),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildSearchBody() {
    final state = ref.watch(searchStateProvider);
    final target = state.target;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VGap(12),
        ConnectedScrollGroup(
          buttons: [
            for (final target in SearchTarget.values)
              ConnectedButton(value: target, label: target.label),
          ],
          selected: target,
          offColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          onSelected: ref.read(searchStateProvider.notifier).setTarget,
        ),
        const VGap(12),
        Expanded(
          child: state.history.isEmpty
              ? const EmptyContentState(
                  icon: Icons.history_outlined,
                  message: "No search history.",
                )
              : ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: state.history.length,
                  itemBuilder: (context, index) {
                    final item = state.history[index];
                    return GroupedSurface(
                      isFirst: index == 0,
                      isLast: index == state.history.length - 1,
                      color: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      child: SettingsRow(
                        icon: Icons.history,
                        title: item,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: "Fill search field",
                              icon: const Icon(Icons.north_west),
                              onPressed: () {
                                _searchController.text = item;
                                _searchController.selection =
                                    TextSelection.fromPosition(
                                      TextPosition(
                                        offset: _searchController.text.length,
                                      ),
                                    );
                                _searchFocusNode.requestFocus();
                              },
                            ),
                            IconButton(
                              tooltip: "Delete from history",
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                ref
                                    .read(searchStateProvider.notifier)
                                    .removeHistory(item);
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          _searchController.text = item;
                          _submitSearch();
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// The star and the name of the tab, which slides a little when it changes.
class _HeaderTitle extends StatelessWidget {
  const _HeaderTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SvgPicture.asset(
          "assets/branding/takion_logo.svg",
          width: 30,
          height: 30,
          colorFilter: ColorFilter.mode(
            theme.colorScheme.primary,
            BlendMode.srcIn,
          ),
        ),
        const HGap(10),
        Flexible(
          child: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.standardDuration),
            // One title leaves before the next comes in, as two at once on the
            // same spot cannot be read.
            switchInCurve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
            switchOutCurve: const Interval(0.7, 1),
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previous, ?current],
            ),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            ),
            child: FittedBox(
              key: ValueKey(title),
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                title,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
