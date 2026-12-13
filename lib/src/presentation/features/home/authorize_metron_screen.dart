import "package:auto_route/auto_route.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/network/metron_account_service.dart";
import "package:takion/src/core/notifications/notification_service.dart";
import "package:takion/src/core/router/app_router.gr.dart";
import "package:takion/src/presentation/features/onboarding/widgets/metron_info_page.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";

/// Asks for a Metron account when there is none any more.
@RoutePage()
class AuthorizeMetronScreen extends ConsumerStatefulWidget {
  const AuthorizeMetronScreen({super.key});

  @override
  ConsumerState<AuthorizeMetronScreen> createState() =>
      _AuthorizeMetronScreenState();
}

class _AuthorizeMetronScreenState extends ConsumerState<AuthorizeMetronScreen> {
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_leaveIfConnected);
  }

  Future<void> _leaveIfConnected() async {
    final isConnected = await ref
        .read(metronAccountServiceProvider)
        .getConnection();
    if (isConnected) await _leave();
  }

  Future<void> _leave() async {
    if (_isLeaving || !mounted) return;
    _isLeaving = true;
    await context.router.replaceAll([const MainRoute()]);
    NotificationService.instance.tryNavigateToMyPulls();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: ref.watch(metronConnectionProvider).value == true,
    child: Scaffold(
      body: MetronInfoPage(
        hasProgress: false,
        onContinue: _leave,
        onConnected: _leave,
      ),
    ),
  );
}
