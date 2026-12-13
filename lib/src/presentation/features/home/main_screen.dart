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
  static const titles = ["Home", "Releases", "Library"];

  late AnimationController _animController;
  late CurvedAnimation _anim;
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _chipKeys = <SearchTarget, GlobalKey>{};
  SearchTarget? _lastTarget;

  bool _overlayVisible = false;

  void openSearch() {
    if (_overlayVisible &&
        _animController.status == AnimationStatus.completed) {
      return;
    }
    if (_animController.isAnimating) return;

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
    _lastTarget = null;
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
        _scrollToSelectedChip(animate: true);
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
    final bodyHeight = MediaQuery.of(context).size.height;
    final bodyWidth = MediaQuery.of(context).size.width;
    final topPadding = MediaQuery.of(context).padding.top;
    final searchBarTop = topPadding + _headerHeight;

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
                final pillTop = searchBarTop * (1 - t);
                final pillLeft = 16 * (1 - t);
                final pillWidth = bodyWidth - 32 * (1 - t);
                final pillHeight = 56 + (bodyHeight - 56) * t;
                final pillRadius = 28 * (1 - t);
                final topInset = topPadding * t;
                final contentOpacity = ((t - 0.2) / 0.8).clamp(0.0, 1.0);

                return Positioned(
                  top: pillTop,
                  left: pillLeft,
                  width: pillWidth,
                  height: pillHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(pillRadius),
                    child: Material(
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      child: Column(
                        children: [
                          if (t > 0.01) SizedBox(height: topInset),
                          SizedBox(height: 56, child: _buildSearchFieldRow()),
                          if (t > 0.2)
                            Expanded(
                              child: Opacity(
                                opacity: contentOpacity,
                                child: _buildSearchBody(),
                              ),
                            ),
                        ],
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
        const SizedBox(width: 8),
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

  void _scrollToSelectedChip({required bool animate}) {
    if (!mounted || !_overlayVisible || _animController.isAnimating) return;
    final target = ref.read(searchStateProvider).target;
    final key = _chipKeys[target];
    final context = key?.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
        curve: Curves.easeInOut,
      );
    }
  }

  Widget _buildSearchBody() {
    final state = ref.watch(searchStateProvider);
    final target = state.target;

    if (_lastTarget != target) {
      _lastTarget = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToSelectedChip(animate: !_animController.isAnimating);
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: List.generate(SearchTarget.values.length, (i) {
              final t = SearchTarget.values[i];
              return Padding(
                padding: EdgeInsets.only(
                  right: i < SearchTarget.values.length - 1 ? 8 : 0,
                ),
                child: ChoiceChip(
                  key: _chipKeys[t] ??= GlobalKey(),
                  label: Text(t.label),
                  selected: state.target == t,
                  onSelected: (_) {
                    ref.read(searchStateProvider.notifier).setTarget(t);
                  },
                ),
              );
            }),
          ),
        ),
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
                    return ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(item),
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
        const SizedBox(width: 10),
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
