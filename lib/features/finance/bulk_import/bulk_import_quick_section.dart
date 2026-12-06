import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/ledger_repository.dart';
import '../../../providers/providers.dart';
import '../../../theme/app_theme.dart';
import 'bulk_import_line_codec.dart';
import 'bulk_import_quick_confirm_sheet.dart';

class BulkImportQuickSection extends ConsumerWidget {
  const BulkImportQuickSection({
    super.key,
    required this.onCommit,
  });

  final BulkImportCommitCallback onCommit;

  Future<void> _openQuick(
    BuildContext context,
    WidgetRef ref,
    String lineText,
  ) async {
    await showBulkImportQuickConfirmSheet(
      context: context,
      ref: ref,
      initialLineText: lineText,
      onCommit: onCommit,
    );
  }

  Future<void> _addFavorite(BuildContext context, WidgetRef ref, BulkImportShortcut shortcut) async {
    final repo = ref.read(ledgerRepositoryProvider);
    await repo.upsertBulkImportFavorite(
      label: bulkImportShortcutLabel(shortcut.lineText),
      lineText: shortcut.lineText,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Added to favorites')),
      );
    }
  }

  Future<void> _removeFavorite(BuildContext context, WidgetRef ref, String id) async {
    await ref.read(ledgerRepositoryProvider).deleteBulkImportFavorite(id);
  }

  Future<void> _editRecentCount(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(ledgerRepositoryProvider);
    var count = await repo.bulkImportRecentCount();
    if (!context.mounted) return;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) {
        var local = count;
        return StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('Recent shortcuts'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Show $local recent entries', style: const TextStyle(color: AppTheme.mutedFg)),
                Slider(
                  min: LedgerRepository.bulkImportRecentCountMin.toDouble(),
                  max: LedgerRepository.bulkImportRecentCountMax.toDouble(),
                  divisions: LedgerRepository.bulkImportRecentCountMax -
                      LedgerRepository.bulkImportRecentCountMin,
                  label: '$local',
                  value: local.toDouble(),
                  onChanged: (v) => setLocal(() => local = v.round()),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, local), child: const Text('Save')),
            ],
          ),
        );
      },
    );
    if (picked != null) {
      await repo.setBulkImportRecentCount(picked);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recentAsync = ref.watch(bulkImportRecentShortcutsProvider);
    final favoritesAsync = ref.watch(bulkImportFavoritesProvider);
    final recent = recentAsync.valueOrNull ?? [];
    final favorites = favoritesAsync.valueOrNull ?? [];
    final text = Theme.of(context).textTheme;

    if (recent.isEmpty && favorites.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Quick add',
              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            TextButton(
              onPressed: () => _editRecentCount(context, ref),
              child: const Text('Recent count'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (recent.isNotEmpty) ...[
          Text('Recent', style: text.labelMedium?.copyWith(color: AppTheme.mutedFg)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in recent)
                GestureDetector(
                  onLongPress: () => _addFavorite(context, ref, item),
                  child: ActionChip(
                    label: Text(item.label, style: const TextStyle(fontSize: 12)),
                    onPressed: () => _openQuick(context, ref, item.lineText),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (favorites.isNotEmpty) ...[
          Text('Favorites', style: text.labelMedium?.copyWith(color: AppTheme.mutedFg)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final fav in favorites)
                GestureDetector(
                  onLongPress: () => _removeFavorite(context, ref, fav.id),
                  child: ActionChip(
                    avatar: const Icon(Icons.star, size: 16, color: AppTheme.brandSecondary),
                    label: Text(fav.label, style: const TextStyle(fontSize: 12)),
                    onPressed: () => _openQuick(context, ref, fav.lineText),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}