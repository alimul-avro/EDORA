import '../../../core/utils/formatters.dart';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers.dart';
import '../../../core/repositories.dart';
import '../../../core/theme/edora_colors.dart';
import '../../../core/utils/app_exceptions.dart';
import '../../../core/utils/ids.dart';
import '../../../shared/models/system.dart';
import '../../../shared/widgets/edora_data_grid.dart';
import '../../../shared/widgets/module_page.dart';
import '../../../shared/widgets/primitives.dart';
import '../../authentication/presentation/auth_providers.dart';

class BackupScreen extends ConsumerStatefulWidget {
  const BackupScreen({super.key});

  @override
  ConsumerState<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends ConsumerState<BackupScreen> {
  bool _busy = false;

  Future<String> _backupDirectory() async {
    final directory = await getApplicationSupportDirectory();
    final dir = Directory(p.join(directory.path, 'backups'));
    await dir.create(recursive: true);
    return dir.path;
  }

  @override
  Widget build(BuildContext context) {
    final actor = ref.watch(authControllerProvider);
    return ModulePage(
      title: context.tr('backup.title'),
      subtitle: context.tr('backup.subtitle'),
      actions: <Widget>[
        EdoraSecondaryButton(
          label: context.tr('backup.restore'),
          icon: Icons.settings_backup_restore,
          busy: _busy,
          onPressed: _restore,
        ),
        EdoraPrimaryButton(
          label: context.tr('backup.create'),
          icon: Icons.cloud_download_outlined,
          busy: _busy,
          onPressed: _create,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          PanelCard(
            title: context.tr('backup.contents'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${context.tr('backup.attachments')} · ${context.tr('backup.checksum')} SHA-256 · schema v${AppInfo.schemaVersion}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.tokens.mutedText),
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Icon(Icons.info_outline, size: 13, color: EdoraColors.information),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.tr('backup.restoreConfirm'),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: context.tokens.mutedText),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<List<BackupRecord>>(
              key: ValueKey<int>(ref.watch(dataRevisionProvider)),
              future: ref.read(backupServiceProvider).history(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const LoadingState();
                final rows = snapshot.data ?? const <BackupRecord>[];
                if (rows.isEmpty) return EmptyState(title: context.tr('backup.empty'), icon: Icons.cloud_off_outlined);
                return EdoraDataGrid<BackupRecord>(
                  rows: rows,
                  rowActions: (record) => <Widget>[
                    IconButton(
                      tooltip: context.tr('action.restore'),
                      icon: const Icon(Icons.restore, size: 17),
                      onPressed: () => _restoreFile(record.filePath),
                    ),
                  ],
                  columns: <GridColumn<BackupRecord>>[
                    GridColumn<BackupRecord>(
                      label: context.tr('backup.file'),
                      flex: 3,
                      value: (r) => r.fileName,
                      sortValue: (r) => r.fileName,
                    ),
                    GridColumn<BackupRecord>(
                      label: context.tr('backup.size'),
                      width: 100,
                      numeric: true,
                      value: (r) => context.fmt.bytes(r.sizeBytes),
                      sortValue: (r) => r.sizeBytes,
                    ),
                    GridColumn<BackupRecord>(
                      label: context.tr('backup.checksum'),
                      width: 150,
                      value: (r) => r.checksum.substring(0, 12),
                    ),
                    GridColumn<BackupRecord>(
                      label: context.tr('label.date'),
                      width: 160,
                      value: (r) => context.fmt.dateTime(r.createdAt),
                      sortValue: (r) => r.createdAt,
                    ),
                    GridColumn<BackupRecord>(
                      label: context.tr('settings.schema'),
                      width: 90,
                      numeric: true,
                      value: (r) => 'v${r.schemaVersion}',
                    ),
                  ],
                );
              },
            ),
          ),
          if (actor == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr('error.permissionDenied'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: EdoraColors.error),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final dir = await _backupDirectory();
      final name = Ids.timestampedFileName('edora-backup', AppInfo.backupExtension);
      final manifest = await ref.read(backupServiceProvider).createBackupFile(
            targetPath: p.join(dir, name),
          );
      final actor = ref.read(authControllerProvider);
      if (actor != null) {
        await ref.read(backupServiceProvider).logRestore(actor.userId, name, manifest);
      }
      if (!mounted) return;
      bumpDataFrom(ref);
      showToast(context, '${context.tr('backup.created')} · ${context.fmt.dateTime(manifest.createdAt)}');
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: <XTypeGroup>[
          XTypeGroup(label: 'EDORA backup', extensions: <String>[AppInfo.backupExtension.replaceFirst('.', '')]),
        ],
      );
      if (file == null) return;
      await _restoreFile(file.path);
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    }
  }

  Future<void> _restoreFile(String path) async {
    final confirmed = await showConfirmDialog(
      context,
      title: context.tr('backup.restoreTitle'),
      message: context.tr('backup.restoreConfirm'),
      confirmLabel: context.tr('action.restore'),
      destructive: true,
    );
    if (!confirmed) return;
    setState(() => _busy = true);
    try {
      final service = ref.read(backupServiceProvider);
      final staged = await service.stageRestore(path);
      await service.applyStagedRestore(staged);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.tr('backup.restored')),
          content: Text(dialogContext.tr('backup.restartNeeded')),
          actions: <Widget>[
            FilledButton(
              onPressed: () => exit(0),
              child: Text(dialogContext.tr('action.close')),
            ),
          ],
        ),
      );
    } on AppException catch (error) {
      if (mounted) showToast(context, context.tr(error.messageKey), error: true);
    } on Object catch (error) {
      if (mounted) showToast(context, describeError(context, error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
