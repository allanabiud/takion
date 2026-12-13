import "package:material_ui/material_ui.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/widgets/lucide_icons.dart";

String maskMetronToken(String token) {
  if (token.length <= 8) {
    return "${token.substring(0, 2)}…${token.substring(token.length - 2)}";
  }
  return "${token.substring(0, 3)}…${token.substring(token.length - 4)}";
}

Widget buildMetronAccountCard({
  Key? key,
  required BuildContext context,
  required bool isConnected,
  required String maskedToken,
  required VoidCallback onConnect,
  required VoidCallback onDisconnect,
}) {
  return MetronAccountCard(
    key: key,
    isConnected: isConnected,
    maskedToken: maskedToken,
    onConnect: onConnect,
    onDisconnect: onDisconnect,
  );
}

class MetronAccountCard extends StatefulWidget {
  final bool isConnected;
  final String maskedToken;
  final VoidCallback onConnect;
  final VoidCallback onDisconnect;

  const MetronAccountCard({
    super.key,
    required this.isConnected,
    required this.maskedToken,
    required this.onConnect,
    required this.onDisconnect,
  });

  @override
  State<MetronAccountCard> createState() => _MetronAccountCardState();
}

class _MetronAccountCardState extends State<MetronAccountCard> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isConnected = widget.isConnected;
    final primaryColor = theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.group),
        border: Border.all(
          color: theme.colorScheme.secondaryContainer,
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isConnected
                        ? primaryColor.withValues(alpha: 0.15)
                        : theme.colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    LucideIcons.atom,
                    size: 20,
                    color: isConnected
                        ? primaryColor
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  isConnected ? "Connected" : "Disconnected",
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: isConnected ? primaryColor : theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Icon(
                  LucideIcons.key,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(
                  "API token",
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.smallCover),
                  ),
                  child: Text(
                    isConnected ? widget.maskedToken : "-",
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: "monospace",
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (isConnected)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.errorContainer,
                  foregroundColor: theme.colorScheme.onErrorContainer,
                ),
                onPressed: widget.onDisconnect,
                icon: const Icon(LucideIcons.unlink, size: 16),
                label: const Text("Disconnect account"),
              ),
            )
          else
            FilledButton.icon(
              onPressed: widget.onConnect,
              icon: const Icon(LucideIcons.link, size: 16),
              label: const Text("Connect account"),
            ),
        ],
      ),
    );
  }
}
