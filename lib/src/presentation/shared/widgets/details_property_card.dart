import "dart:async";

import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";
import "package:takion/src/presentation/shared/widgets/spaced.dart";
import "package:takion/src/core/theme/app_shapes.dart";
import "package:takion/src/presentation/shared/alerts/takion_alerts.dart";
import "package:takion/src/presentation/shared/widgets/grouped_surface.dart";
import "package:takion/src/presentation/shared/widgets/titled_section.dart";

/// How a fact stands out from the ones around it.
enum DetailTone { plain, good, warning }

/// One fact in a [DetailsPropertyCard].
class DetailPropertyItem {
  const DetailPropertyItem({
    required this.label,
    required this.value,
    this.icon,
    this.onTap,
    this.isCopyable = false,
    this.link,
    this.isWide = false,
    this.tone = DetailTone.plain,
  });

  final String label;

  /// Left out of the card when there is none.
  final String? value;
  final IconData? icon;

  /// Opens a page about it.
  final VoidCallback? onTap;

  /// Tapping copies the value.
  final bool isCopyable;

  /// A page on the web that tapping opens. Holding copies the value instead.
  final Uri? link;

  /// For values too long to share a line, such as barcodes.
  final bool isWide;
  final DetailTone tone;

  bool get _hasValue => value?.trim().isNotEmpty ?? false;
}

/// The facts of a details screen, as a block of tiles. Short ones share a line.
class DetailsPropertyCard extends StatelessWidget {
  const DetailsPropertyCard({
    super.key,
    this.title = "Details",
    required this.items,
    this.columns = 2,
  });

  final String title;
  final List<DetailPropertyItem> items;
  final int columns;

  List<List<DetailPropertyItem>> _rows(int columns) {
    final rows = <List<DetailPropertyItem>>[];
    var row = <DetailPropertyItem>[];
    void finish() {
      if (row.isNotEmpty) rows.add(row);
      row = [];
    }

    for (final item in items.where((item) => item._hasValue)) {
      if (item.isWide) finish();
      row.add(item);
      if (item.isWide || row.length == columns) finish();
    }
    finish();
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final isLargeText = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    final rows = _rows(isLargeText ? 1 : columns);
    if (rows.isEmpty) return const SizedBox.shrink();

    return TitledSection(
      title: title,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: GroupedSurface.gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: GroupedSurface.gap,
                children: [
                  for (final (j, item) in row.indexed)
                    Expanded(
                      child: _FactTile(
                        item: item,
                        radius: BorderRadius.only(
                          topLeft: _corner(i == 0 && j == 0),
                          topRight: _corner(i == 0 && j == row.length - 1),
                          bottomLeft: _corner(i == rows.length - 1 && j == 0),
                          bottomRight: _corner(
                            i == rows.length - 1 && j == row.length - 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Radius _corner(bool isOuter) =>
      Radius.circular(isOuter ? AppRadius.group : AppRadius.inner);
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.item, required this.radius});

  final DetailPropertyItem item;
  final BorderRadius radius;

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: item.value!.trim()));
    TakionAlerts.copiedToClipboard(context, item.label);
  }

  Future<void> _open(BuildContext context, Uri link) async {
    final opened = await launchUrl(link, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      TakionAlerts.couldNotOpenInBrowser(context, item.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (fill, ink, quietInk, iconColor) = switch (item.tone) {
      DetailTone.plain => (
        colors.surfaceContainer,
        colors.onSurface,
        colors.onSurfaceVariant,
        colors.primary,
      ),
      DetailTone.good => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
        colors.onPrimaryContainer,
        colors.onPrimaryContainer,
      ),
      DetailTone.warning => (
        colors.errorContainer,
        colors.onErrorContainer,
        colors.onErrorContainer,
        colors.onErrorContainer,
      ),
    };
    final link = item.link;
    final onTap =
        item.onTap ??
        (link != null
            ? () => unawaited(_open(context, link))
            : item.isCopyable
            ? () => _copy(context)
            : null);

    return Material(
      color: fill,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: link != null ? () => _copy(context) : null,
        child: SpacedPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (item.icon case final icon?) ...[
                Icon(icon, size: 22, color: iconColor),
                const HGap(12),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: quietInk,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.value!.trim(),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const HGap(6),
                Icon(
                  item.onTap != null
                      ? Icons.chevron_right
                      : link != null
                      ? Icons.open_in_new
                      : Icons.copy_outlined,
                  size: item.onTap != null ? 20 : 16,
                  color: quietInk,
                  semanticLabel: item.onTap != null
                      ? null
                      : link != null
                      ? "Open on ${item.label}"
                      : "Copy",
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
