import "package:flutter/services.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:material_ui/material_ui.dart";
import "package:takion/src/core/logging/app_logger.dart";
import "package:takion/src/core/network/metron_account_service.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/features/onboarding/widgets/onboarding_page_scaffold.dart";
import "package:takion/src/presentation/features/settings/providers/metron_account_provider.dart";
import "package:takion/src/presentation/providers/providers.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";
import "package:takion/src/presentation/shared/widgets/metron_connected_state.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/presentation/shared/widgets/timeline_rail.dart";
import "package:takion/src/presentation/shared/widgets/wavy_progress.dart";
import "package:url_launcher/url_launcher.dart";

/// Explains how to get a Metron token and connects with it. Also used without
/// the other welcome pages when someone has to connect again.
class MetronInfoPage extends ConsumerStatefulWidget {
  const MetronInfoPage({
    super.key,
    required this.onContinue,
    this.onBack,
    this.onConnected,
    this.hasProgress = true,
  });

  final VoidCallback onContinue;
  final VoidCallback? onBack;

  /// Called right after connecting, to move on without showing that it worked.
  final VoidCallback? onConnected;
  final bool hasProgress;

  @override
  ConsumerState<MetronInfoPage> createState() => _MetronInfoPageState();
}

class _MetronInfoPageState extends ConsumerState<MetronInfoPage> {
  final _tokenController = TextEditingController();
  bool _isConnecting = false;
  String? _maskedToken;
  String? _error;

  /// Metron bans an address for repeated refused sign-ins, so a token it has
  /// refused is not sent again.
  final _refused = <String>{};

  @override
  void dispose() {
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = "Paste your API token first.");
      return;
    }
    if (_refused.contains(token)) {
      setState(() => _error = _refusedMessage);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _isConnecting = true;
      _error = null;
    });
    try {
      final connected = await ref
          .read(metronAccountServiceProvider)
          .connect(token);
      if (!mounted) return;
      if (!connected) {
        _refused.add(token);
        setState(() => _error = _refusedMessage);
        return;
      }
      _tokenController.clear();
      setState(() => _maskedToken = maskMetronToken(token));
      ref.invalidate(metronConnectionProvider);
      ref.invalidate(authStateProvider);
      widget.onConnected?.call();
    } catch (error) {
      AppLogger.error("Metron connect exception", error: error);
      if (mounted) {
        TakionAlerts.safeError(
          context,
          error,
          userMessage: "Could not connect to Metron",
        );
      }
    } finally {
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  static const _refusedMessage =
      "Metron does not know this token. Copy it again and paste it here.";

  Future<void> _disconnect() async {
    await ref.read(metronAccountServiceProvider).disconnect();
    if (!mounted) return;
    setState(() => _maskedToken = null);
    ref.invalidate(metronConnectionProvider);
    ref.invalidate(authStateProvider);
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted) return;
    if (text == null || text.isEmpty) {
      TakionAlerts.info(context, "There is nothing to paste");
      return;
    }
    _tokenController.text = text;
    setState(() => _error = null);
  }

  Future<void> _openMetron() async {
    final opened = await launchUrl(
      Uri.parse("https://metron.cloud/accounts/signup/"),
      mode: LaunchMode.externalApplication,
    );
    if (!opened && mounted) TakionAlerts.signupLaunchFailed(context);
  }

  Future<void> _loadStoredToken() async {
    final token = await ref.read(metronAccountServiceProvider).getStoredToken();
    if (token != null && mounted) {
      setState(() => _maskedToken = maskMetronToken(token));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConnected = ref.watch(metronConnectionProvider).value == true;
    final isOffline =
        ref.watch(connectivityStatusProvider).value ==
        AppConnectivityStatus.offline;
    if (isConnected && _maskedToken == null) {
      Future.microtask(_loadStoredToken);
    }

    if (isConnected) {
      return OnboardingPageScaffold(
        key: const ValueKey(true),
        hasProgress: widget.hasProgress,
        hero: const _Link(isConnected: true),
        title: const TextSpan(text: "You are connected"),
        subtitle: "Your library is fetched once you are done here.",
        content: OnboardingRow(
          isFirst: true,
          isLast: true,
          leading: const OnboardingIcon(Icons.key),
          title: "API token",
          subtitle: _maskedToken,
          trailing: TextButton(
            onPressed: _disconnect,
            child: const Text("Disconnect"),
          ),
        ),
        actions: OnboardingActions(
          label: "Continue",
          onPressed: widget.onContinue,
          onBack: widget.onBack,
        ),
      );
    }

    return OnboardingPageScaffold(
      key: const ValueKey(false),
      hasProgress: widget.hasProgress,
      hero: const _Link(isConnected: false),
      title: const TextSpan(text: "Connect to Metron"),
      subtitle:
          "Metron is where the details of your comics come from, such as "
          "covers, credits and release dates. Your library is kept in sync "
          "with it.",
      content: SpacedPadding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Step(
              number: 1,
              title: "Sign in or create an account",
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: isOffline ? null : _openMetron,
                  icon: const Icon(Icons.open_in_new, size: 20),
                  label: const Text("Open Metron"),
                ),
              ),
            ),
            const _Step(
              number: 2,
              title: "Create an API token",
              child: _Hint("On your account page there."),
            ),
            _Step(
              number: 3,
              title: "Paste it here",
              isLast: true,
              child: _TokenField(
                controller: _tokenController,
                error: isOffline
                    ? "You are offline. Connecting needs the internet."
                    : _error,
                isEnabled: !_isConnecting,
                onChanged: () {
                  if (_error != null) setState(() => _error = null);
                },
                onPaste: _paste,
                onSubmitted: isOffline ? null : _connect,
              ),
            ),
          ],
        ),
      ),
      actions: OnboardingActions(
        label: "Connect",
        onPressed: isOffline ? null : _connect,
        onBack: widget.onBack,
        isBusy: _isConnecting,
      ),
    );
  }
}

/// Takion and Metron, with a line between them once they are connected.
class _Link extends StatelessWidget {
  const _Link({required this.isConnected});

  final bool isConnected;

  static const double _size = 92;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Container(
            width: _size,
            height: _size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(32),
            ),
            child: OnboardingStar(size: 54, color: colors.onPrimaryContainer),
          ),
          SizedBox(
            width: 72,
            child: isConnected
                ? const WavyProgress(value: 1)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i < 6; i++)
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: colors.outline,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
          ),
          Container(
            width: _size,
            height: _size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isConnected
                  ? colors.tertiaryContainer
                  : colors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.atom,
              size: 50,
              color: isConnected
                  ? colors.onTertiaryContainer
                  : colors.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.child,
    this.isLast = false,
  });

  final int number;
  final String title;
  final Widget child;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final line = colors.surfaceContainerHighest;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TimelineRail(
          above: number == 1 ? null : line,
          below: isLast ? null : line,
          mark: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.secondaryContainer,
              shape: BoxShape.circle,
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  "$number",
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              title,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        // Goes on with the line beside what belongs to the step.
        TimelineRail(
          above: isLast ? null : line,
          below: isLast ? null : line,
          mark: const SizedBox.shrink(),
          child: SpacedPadding(
            padding: EdgeInsets.fromLTRB(8, 4, 0, isLast ? 0 : 14),
            child: child,
          ),
        ),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _TokenField extends StatelessWidget {
  const _TokenField({
    required this.controller,
    required this.error,
    required this.isEnabled,
    required this.onChanged,
    required this.onPaste,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String? error;
  final bool isEnabled;
  final VoidCallback onChanged;
  final VoidCallback onPaste;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const outer = Radius.circular(AppRadius.group);
    const inner = Radius.circular(AppRadius.inner);
    const corners = BorderRadius.horizontal(left: outer, right: inner);
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: corners,
      borderSide: BorderSide(color: color, width: width),
    );
    final hasError = error != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: isEnabled,
                  obscureText: true,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => onChanged(),
                  onSubmitted: (_) => onSubmitted?.call(),
                  decoration: InputDecoration(
                    hintText: "API token",
                    prefixIcon: const Icon(Icons.key),
                    fillColor: theme.colorScheme.surfaceContainer,
                    enabledBorder: border(
                      hasError
                          ? theme.colorScheme.error
                          : theme.colorScheme.outline,
                      hasError ? 2 : 1,
                    ),
                    disabledBorder: border(theme.colorScheme.outlineVariant, 1),
                    focusedBorder: border(
                      hasError
                          ? theme.colorScheme.error
                          : theme.colorScheme.primary,
                      2,
                    ),
                  ),
                ),
              ),
              FilledButton.tonal(
                onPressed: isEnabled ? onPaste : null,
                style: const ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size(64, 56)),
                  padding: WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 16),
                  ),
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.horizontal(
                        left: inner,
                        right: outer,
                      ),
                    ),
                  ),
                ),
                child: const Text("Paste"),
              ),
            ],
          ),
        ),
        if (error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
