import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/app_constants.dart';
import '../database/app_database.dart';
import '../database/schema.dart';
import '../utils/app_exceptions.dart';
import '../utils/folders.dart';
import '../utils/ids.dart';
import '../../shared/models/system.dart';

class BackupManifest {
  const BackupManifest({
    required this.formatVersion,
    required this.appVersion,
    required this.schemaVersion,
    required this.createdAt,
    required this.checksums,
    required this.counts,
    this.attachments = 0,
  });

  final int formatVersion;
  final String appVersion;
  final int schemaVersion;
  final DateTime createdAt;

  /// relative path -> sha256 of the entry bytes
  final Map<String, String> checksums;
  final Map<String, int> counts;
  final int attachments;

  Map<String, Object?> toJson() => <String, Object?>{
        'format_version': formatVersion,
        'app_version': appVersion,
        'schema_version': schemaVersion,
        'created_at': FormattersIso.iso(createdAt),
        'checksums': checksums,
        'counts': counts,
        'attachments': attachments,
      };

  factory BackupManifest.fromJson(Map<String, Object?> json) => BackupManifest(
        formatVersion: json['format_version'] is int ? json['format_version']! as int : int.tryParse('${json['format_version']}') ?? 0,
        appVersion: '${json['app_version'] ?? ''}',
        schemaVersion: int.tryParse('${json['schema_version']}') ?? 0,
        createdAt: DateTime.tryParse('${json['created_at']}') ?? DateTime.now(),
        checksums: <String, String>{
          for (final entry in (json['checksums'] as Map<String, dynamic>? ?? <String, dynamic>{}).entries)
            entry.key: '${entry.value}',
        },
        counts: <String, int>{
          for (final entry in (json['counts'] as Map<String, dynamic>? ?? <String, dynamic>{}).entries)
            entry.key: int.tryParse('${entry.value}') ?? 0,
        },
        attachments: int.tryParse('${json['attachments']}') ?? 0,
      );
}

/// Tiny ISO helper to keep backup JSON independent of the UI formatters.
abstract final class FormattersIso {
  static String iso(DateTime value) => value.toIso8601String();
}

/// Contents of a validated `.edubackup` file.
class BackupContents {
  const BackupContents({required this.manifest, required this.databaseBytes, required this.attachments});

  final BackupManifest manifest;
  final Uint8List databaseBytes;
  final Map<String, Uint8List> attachments;
}

/// Pure archive logic: build, parse and verify. No Flutter/plugin dependency, so
/// the whole backup contract is unit-testable.
abstract final class BackupArchive {
  static const manifestEntry = 'manifest.json';
  static const databaseEntry = 'database/edora.db';

  static Uint8List build({
    required Uint8List databaseBytes,
    required int schemaVersion,
    required Map<String, int> counts,
    Map<String, Uint8List> attachments = const <String, Uint8List>{},
    String appVersion = AppInfo.version,
    DateTime? createdAt,
  }) {
    final archive = Archive();
    final checksums = <String, String>{};

    void add(String path, List<int> bytes) {
      archive.addFile(ArchiveFile(path, bytes.length, bytes));
      checksums[path] = Ids.sha256Hex(bytes);
    }

    add(databaseEntry, databaseBytes);
    attachments.forEach((name, bytes) => add('attachments/$name', bytes));

    final manifest = BackupManifest(
      formatVersion: AppInfo.backupFormatVersion,
      appVersion: appVersion,
      schemaVersion: schemaVersion,
      createdAt: createdAt ?? DateTime.now(),
      checksums: checksums,
      counts: counts,
      attachments: attachments.length,
    );
    final manifestBytes = utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest.toJson()));
    archive.addFile(ArchiveFile(manifestEntry, manifestBytes.length, manifestBytes));
    return Uint8List.fromList(ZipEncoder().encode(archive) ?? const <int>[]);
  }

  /// Parses and fully verifies a backup. Throws [BackupException] with a
  /// localizable key when anything is off.
  static BackupContents parse(Uint8List bytes) {
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object catch (error) {
      throw BackupException('backup.invalid', detail: '$error');
    }
    final manifestFile = archive.files.where((f) => f.name == manifestEntry).firstOrNull;
    if (manifestFile == null) throw const BackupException('backup.invalid', detail: 'manifest missing');
    Map<String, Object?> manifestJson;
    try {
      manifestJson = jsonDecode(utf8.decode(manifestFile.content as List<int>)) as Map<String, Object?>;
    } on Object catch (error) {
      throw BackupException('backup.invalid', detail: 'manifest unreadable: $error');
    }
    final manifest = BackupManifest.fromJson(manifestJson);
    if (manifest.formatVersion != AppInfo.backupFormatVersion) {
      throw const BackupException('backup.incompatible', detail: 'format version mismatch');
    }
    if (manifest.schemaVersion > AppInfo.schemaVersion) {
      throw const BackupException('backup.incompatible', detail: 'backup was created by a newer build');
    }
    if (manifest.schemaVersion < AppInfo.minRestorableSchemaVersion) {
      throw const BackupException('backup.incompatible', detail: 'backup schema too old');
    }

    final dbFile = archive.files.where((f) => f.name == databaseEntry).firstOrNull;
    if (dbFile == null) throw const BackupException('backup.invalid', detail: 'database missing');
    final dbBytes = Uint8List.fromList(dbFile.content as List<int>);

    final checksum = manifest.checksums[databaseEntry];
    if (checksum == null || checksum != Ids.sha256Hex(dbBytes)) {
      throw const BackupException('backup.corrupted', detail: 'database checksum mismatch');
    }

    final attachments = <String, Uint8List>{};
    for (final file in archive.files) {
      if (!file.name.startsWith('attachments/') || file.isFile == false) continue;
      final name = file.name.substring('attachments/'.length);
      final data = Uint8List.fromList(file.content as List<int>);
      final expected = manifest.checksums[file.name];
      if (expected != null && expected != Ids.sha256Hex(data)) {
        throw BackupException('backup.corrupted', detail: 'attachment checksum mismatch: $name');
      }
      attachments[name] = data;
    }
    return BackupContents(manifest: manifest, databaseBytes: dbBytes, attachments: attachments);
  }
}

/// Creates backups of the live database and restores validated archives.
class BackupService {
  BackupService(this._db);

  final AppDatabase _db;

  Future<BackupManifest> createBackupFile({
    required String targetPath,
    bool includeAttachments = true,
  }) async {
    final counts = await _db.tableCounts(SchemaSql.backupTables);
    final attachments = <String, Uint8List>{};
    final dbDir = Directory(p.dirname(_db.path));
    if (includeAttachments) {
      final attachmentsDir = Directory(p.join(dbDir.path, 'attachments'));
      if (attachmentsDir.existsSync()) {
        for (final entity in attachmentsDir.listSync(recursive: true)) {
          if (entity is! File) continue;
          final relative = p.relative(entity.path, from: attachmentsDir.path);
          attachments[relative] = await entity.readAsBytes();
        }
      }
    }
    // Close-and-copy is the safest consistent snapshot on every platform.
    await _db.db.execute('PRAGMA wal_checkpoint(FULL)');
    final dbBytes = await File(_db.path).readAsBytes();
    final archiveBytes = BackupArchive.build(
      databaseBytes: dbBytes,
      schemaVersion: AppInfo.schemaVersion,
      counts: counts,
      attachments: attachments,
    );
    final file = File(targetPath);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(archiveBytes, flush: true);
    final manifest = BackupArchive.parse(archiveBytes).manifest;
    await _db.db.insert('backups', <String, Object?>{
      'file_name': p.basename(targetPath),
      'file_path': targetPath,
      'size_bytes': archiveBytes.length,
      'checksum': Ids.sha256Hex(archiveBytes),
      'schema_version': AppInfo.schemaVersion,
      'app_version': AppInfo.version,
      'record_counts': jsonEncode(counts),
      'note': includeAttachments ? 'with attachments' : 'database only',
      'created_at': nowStamp(),
    });
    return manifest;
  }

  Future<List<BackupRecord>> history() async {
    final rows = await _db.db.query('backups', orderBy: 'created_at DESC LIMIT 100');
    return rows.map(BackupRecord.fromMap).toList(growable: false);
  }

  /// Validates a file on disk without touching the live database.
  Future<BackupContents> validateFile(String path) async {
    final file = File(path);
    if (!await file.exists()) throw const BackupException('backup.invalid', detail: 'file missing');
    final bytes = await file.readAsBytes();
    final contents = BackupArchive.parse(bytes);
    await _verifySqlite(contents.databaseBytes);
    return contents;
  }

  /// Runs `PRAGMA integrity_check` on a temporary copy of the backup database.
  Future<void> _verifySqlite(Uint8List bytes) async {
    final tempDir = await Directory.systemTemp.createTemp('edora_restore_');
    final tempFile = File(p.join(tempDir.path, 'verify.db'));
    try {
      await tempFile.writeAsBytes(bytes, flush: true);
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(tempFile.path, options: OpenDatabaseOptions(readOnly: true));
      try {
        final integrity = await db.rawQuery('PRAGMA integrity_check');
        final version = await db.rawQuery('PRAGMA user_version');
        if (integrity.isEmpty || '${integrity.first.values.first}'.toLowerCase() != 'ok') {
          throw const BackupException('backup.validationFailed', detail: 'integrity_check failed');
        }
        final schemaVersion = version.isEmpty ? 0 : int.tryParse('${version.first.values.first}') ?? 0;
        if (schemaVersion > AppInfo.schemaVersion) {
          throw BackupException('backup.incompatible', detail: 'schema $schemaVersion');
        }
      } finally {
        await db.close();
      }
    } on AppException {
      rethrow;
    } on Object catch (error) {
      throw BackupException('backup.validationFailed', detail: '$error');
    } finally {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    }
  }

  /// Writes the restored database next to the live file and keeps a safety copy
  /// of the current one. The caller must restart the app afterwards (the open
  /// connection cannot be swapped safely while widgets hold it).
  Future<String> stageRestore(String archivePath) async {
    final contents = await validateFile(archivePath);
    final dbPath = _db.path;
    final safetyCopy = '$dbPath.pre-restore';
    if (await File(dbPath).exists()) {
      await File(dbPath).copy(safetyCopy);
    }
    final staged = '$dbPath.restore';
    await File(staged).writeAsBytes(contents.databaseBytes, flush: true);
    return staged;
  }

  /// Completes a staged restore. Call only after the app has released the
  /// database (the UI calls this and then restarts the process).
  Future<void> applyStagedRestore(String stagedPath) async {
    if (!await File(stagedPath).exists()) {
      throw const BackupException('backup.validationFailed', detail: 'staged file missing');
    }
    await _db.close();
    for (final suffix in const <String>['-wal', '-shm']) {
      final sidecar = File('${_db.path}$suffix');
      if (await sidecar.exists()) {
        await sidecar.delete();
      }
    }
    await File(stagedPath).rename(_db.path);
  }

  /// Record of a restore operation in the audit trail.
  Future<void> logRestore(int userId, String archivePath, BackupManifest manifest) async {
    await _db.db.insert('audit_logs', <String, Object?>{
      'user_id': userId == 0 ? null : userId,
      'username': null,
      'action': 'backup_restored',
      'entity': 'backup',
      'entity_id': p.basename(archivePath),
      'details': 'schema ${manifest.schemaVersion}, ${manifest.createdAt.toIso8601String()}',
      'created_at': nowStamp(),
    });
  }
}
