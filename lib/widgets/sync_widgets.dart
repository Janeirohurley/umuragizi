import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../services/sync_service.dart';
import '../utils/app_theme.dart';

/// Sync status indicator widget — shows last sync time and status
class SyncStatusIndicator extends StatefulWidget {
  const SyncStatusIndicator({super.key});

  @override
  State<SyncStatusIndicator> createState() => _SyncStatusIndicatorState();
}

class _SyncStatusIndicatorState extends State<SyncStatusIndicator> {
  DateTime? _lastSyncAt;
  bool _syncing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLastSync();
  }

  Future<void> _loadLastSync() async {
    final t = await SyncService.getLastSyncTime();
    if (mounted) setState(() => _lastSyncAt = t);
  }

  Future<void> _sync() async {
    final settings = context.read<SettingsProvider>();
    if (!settings.isConfigured) return;

    setState(() {
      _syncing = true;
      _error = null;
    });

    try {
      await SyncService.fullSync(
        serverUrl: settings.serverUrl,
        accessToken: settings.accessToken!,
        deviceId: settings.deviceId!,
        privateKeyPem: settings.privateKey!,
      );
      await _loadLastSync();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    if (!settings.isConfigured) return const SizedBox.shrink();

    return GestureDetector(
      onTap: _syncing ? null : _sync,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spacingMedium,
          vertical: AppTheme.spacingSmall,
        ),
        decoration: BoxDecoration(
          color: _error != null
              ? AppTheme.errorRed.withOpacity(0.1)
              : _syncing
                  ? AppTheme.infoBlue.withOpacity(0.1)
                  : AppTheme.lightGreen.withOpacity(0.5),
          borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
          border: Border.all(
            color: _error != null
                ? AppTheme.errorRed.withOpacity(0.3)
                : _syncing
                    ? AppTheme.infoBlue.withOpacity(0.3)
                    : AppTheme.successGreen.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_syncing) ...[
              SizedBox(
                width: 12,
                height: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.infoBlue,
                ),
              ),
              const SizedBox(width: AppTheme.spacingSmall),
              Text(
                'Synchronisation...',
                style: AppTheme.bodyTextSecondary.copyWith(
                  color: AppTheme.infoBlue,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ] else if (_error != null) ...[
              Icon(Icons.error_outline, size: 14, color: AppTheme.errorRed),
              const SizedBox(width: AppTheme.spacingSmall),
              Flexible(
                child: Text(
                  'Erreur sync',
                  style: AppTheme.bodyTextSecondary.copyWith(
                    color: AppTheme.errorRed,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ] else ...[
              Icon(Icons.cloud_done_outlined, size: 14, color: AppTheme.successGreen),
              const SizedBox(width: AppTheme.spacingSmall),
              Text(
                _lastSyncAt != null
                    ? 'Sync: ${_formatTime(_lastSyncAt!)}'
                    : 'Sync: jamais',
                style: AppTheme.bodyTextSecondary.copyWith(
                  color: AppTheme.darkGreen,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return "à l'instant";
    if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes}min';
    if (diff.inHours < 24) return 'il y a ${diff.inHours}h';
    return '${dt.day}/${dt.month} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

/// Conflict resolution dialog — shows when push returns conflicts
class ConflictResolutionDialog extends StatefulWidget {
  final Map<String, dynamic> pushResult;

  const ConflictResolutionDialog({super.key, required this.pushResult});

  static Future<void> show(BuildContext context, Map<String, dynamic> result) {
    return showDialog(
      context: context,
      builder: (_) => ConflictResolutionDialog(pushResult: result),
    );
  }

  @override
  State<ConflictResolutionDialog> createState() => _ConflictResolutionDialogState();
}

class _ConflictResolutionDialogState extends State<ConflictResolutionDialog> {
  @override
  Widget build(BuildContext context) {
    final results = widget.pushResult['results'] as Map<String, dynamic>? ?? {};

    // Count totals
    int totalInserted = 0;
    int totalUpdated = 0;
    int totalConflicts = 0;

    final tableResults = <_TableResult>[];

    for (final entry in results.entries) {
      final r = entry.value as Map<String, dynamic>;
      final inserted = r['inserted'] as int? ?? 0;
      final updated = r['updated'] as int? ?? 0;
      final conflicts = r['conflicts'] as int? ?? 0;

      totalInserted += inserted;
      totalUpdated += updated;
      totalConflicts += conflicts;

      if (inserted + updated + conflicts > 0) {
        tableResults.add(_TableResult(
          name: entry.key,
          inserted: inserted,
          updated: updated,
          conflicts: conflicts,
        ));
      }
    }

    final hasConflicts = totalConflicts > 0;

    return AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
      ),
      title: Row(
        children: [
          Icon(
            hasConflicts ? Icons.warning_amber_rounded : Icons.cloud_done_outlined,
            color: hasConflicts ? AppTheme.warningOrange : AppTheme.successGreen,
            size: 24,
          ),
          const SizedBox(width: AppTheme.spacingSmall),
          Expanded(
            child: Text(
              hasConflicts ? 'Conflits de synchronisation' : 'Synchronisation réussie',
              style: AppTheme.bottomSheetTitle,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary row
          Container(
            padding: const EdgeInsets.all(AppTheme.spacingMedium),
            decoration: BoxDecoration(
              color: hasConflicts
                  ? AppTheme.lightWarning.withOpacity(0.5)
                  : AppTheme.lightGreen.withOpacity(0.5),
              borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _SummaryItem(
                  value: totalInserted,
                  label: 'Ajoutés',
                  color: AppTheme.successGreen,
                ),
                _SummaryItem(
                  value: totalUpdated,
                  label: 'Mis à jour',
                  color: AppTheme.infoBlue,
                ),
                if (hasConflicts)
                  _SummaryItem(
                    value: totalConflicts,
                    label: 'Conflits',
                    color: AppTheme.warningOrange,
                  ),
              ],
            ),
          ),

          if (hasConflicts) ...[
            const SizedBox(height: AppTheme.spacingMedium),
            Text(
              'Les conflits surviennent quand la même donnée a été modifiée sur deux appareils. Le serveur a priorité.',
              style: AppTheme.bodyTextSecondary.copyWith(
                color: AppTheme.textSecondaryOf(context),
              ),
            ),
          ],

          if (tableResults.isNotEmpty) ...[
            const SizedBox(height: AppTheme.spacingMedium),
            Text(
              'Détails par table',
              style: AppTheme.sectionSubtitle.copyWith(
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
            const SizedBox(height: AppTheme.spacingSmall),
            ...tableResults.map((t) => _buildTableRow(t)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Fermer',
            style: AppTheme.buttonTextSecondary.copyWith(
              color: AppTheme.primaryPurple,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTableRow(_TableResult t) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t.name,
              style: AppTheme.listItemTitle.copyWith(
                color: AppTheme.textPrimaryOf(context),
              ),
            ),
          ),
          if (t.inserted > 0)
            _Tag(text: '+${t.inserted}', color: AppTheme.successGreen),
          if (t.updated > 0)
            _Tag(text: '~${t.updated}', color: AppTheme.infoBlue),
          if (t.conflicts > 0)
            _Tag(text: '!${t.conflicts}', color: AppTheme.warningOrange),
        ],
      ),
    );
  }
}

class _TableResult {
  final String name;
  final int inserted;
  final int updated;
  final int conflicts;

  _TableResult({
    required this.name,
    required this.inserted,
    required this.updated,
    required this.conflicts,
  });
}

class _SummaryItem extends StatelessWidget {
  final int value;
  final String label;
  final Color color;

  const _SummaryItem({
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: AppTheme.statValue.copyWith(color: color),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTheme.statLabel.copyWith(
            color: AppTheme.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;

  const _Tag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: Text(
        text,
        style: AppTheme.tagText.copyWith(color: color, fontSize: 9),
      ),
    );
  }
}

/// Sync action button for settings page
class SyncNowButton extends StatefulWidget {
  const SyncNowButton({super.key});

  @override
  State<SyncNowButton> createState() => _SyncNowButtonState();
}

class _SyncNowButtonState extends State<SyncNowButton> {
  bool _syncing = false;

  Future<void> _sync() async {
    final settings = context.read<SettingsProvider>();
    if (!settings.isConfigured) return;

    setState(() => _syncing = true);

    try {
      final result = await SyncService.push(
        serverUrl: settings.serverUrl,
        accessToken: settings.accessToken!,
        deviceId: settings.deviceId!,
        privateKeyPem: settings.privateKey!,
      );

      // Pull after push
      await SyncService.pull(
        serverUrl: settings.serverUrl,
        accessToken: settings.accessToken!,
        deviceId: settings.deviceId!,
        privateKeyPem: settings.privateKey!,
      );

      if (mounted) {
        // Show result dialog
        await ConflictResolutionDialog.show(context, result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur de synchronisation: $e'),
            backgroundColor: AppTheme.errorRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _syncing
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : IconButton(
            icon: Icon(
              Icons.sync,
              color: AppTheme.primaryPurple,
            ),
            onPressed: _sync,
            tooltip: 'Synchroniser maintenant',
          );
  }
}
