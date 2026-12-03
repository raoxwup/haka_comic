import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:haka_comic/database/download_task_helper.dart';
import 'package:haka_comic/utils/extension.dart';
import 'package:haka_comic/utils/log.dart';
import 'package:haka_comic/utils/native_folder_picker.dart';
import 'package:haka_comic/views/download/download_storage.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

enum DownloadMigrationStage { preparing, copying, verifying, cleaning }

class DownloadMigrationProgress {
  const DownloadMigrationProgress({
    required this.stage,
    required this.copiedBytes,
    required this.totalBytes,
    this.currentFolder,
  });

  final DownloadMigrationStage stage;
  final int copiedBytes;
  final int totalBytes;
  final String? currentFolder;

  double? get fraction {
    if (totalBytes <= 0) return null;
    return (copiedBytes / totalBytes).clamp(0, 1);
  }
}

class DownloadStorageMigrationResult {
  const DownloadStorageMigrationResult({required this.folderNames});

  final List<String> folderNames;
}

class DownloadStorageMigrator {
  DownloadStorageMigrator({DownloadTaskHelper? helper})
    : _helper = helper ?? DownloadTaskHelper();

  static const _pendingMigrationKey = 'pendingDownloadStorageMigration';

  final DownloadTaskHelper _helper;

  static Future<void> recoverPendingMigration() async {
    final prefs = SharedPreferencesAsync();
    final encoded = await prefs.getString(_pendingMigrationKey);
    if (encoded == null || encoded.isEmpty) return;

    late final _PendingMigrationJournal journal;
    try {
      journal = _decodeJournal(encoded);
    } catch (_) {
      await prefs.remove(_pendingMigrationKey);
      rethrow;
    }
    final destination = DownloadStorage.fromDescriptor(journal.destination);
    final current = await DownloadStorage.load();
    // A 1.2.8 journal may record the former spelling of a committed default.
    if (current.hasSameLocation(destination) ||
        (current.android128DownloadPath != null &&
            destination.localRootPath == current.android128DownloadPath)) {
      await prefs.remove(_pendingMigrationKey);
      return;
    }

    final cleaned = await _cleanupFolders(
      destination,
      journal.folderNames,
      logPrefix: 'recover pending migration destination',
    );
    if (!cleaned) {
      throw const FileSystemException('无法清理上次迁移留下的目标目录');
    }
    await prefs.remove(_pendingMigrationKey);
  }

  static Future<void> markPendingMigrationCommitted() async {
    await SharedPreferencesAsync().remove(_pendingMigrationKey);
  }

  /// Runs with the download worker idle. Only folders belonging to known tasks
  /// are adopted. Each rename is on the same volume and can be retried on startup.
  static Future<void> adoptAndroid128Downloads(
    DownloadStorage storage,
    Iterable<String> folderNames, {
    DownloadStorage? otherLocation,
  }) async {
    final previousPath = storage.android128DownloadPath;
    if (previousPath == null) return;
    final previous = Directory(previousPath);
    if (await FileSystemEntity.type(previousPath, followLinks: false) !=
        FileSystemEntityType.directory) {
      return;
    }
    // A worker restarted mid-migration must not move originals into a directory
    // that the pending journal could still roll back.
    if (await SharedPreferencesAsync().getString(_pendingMigrationKey) !=
        null) {
      return;
    }

    final names = folderNames.toSet();
    final folders = await previous
        .list(followLinks: false)
        .where(
          (entry) =>
              entry is Directory && names.contains(p.basename(entry.path)),
        )
        .cast<Directory>()
        .toList();
    if (folders.isEmpty) return;

    // A user-selected tree can point into the former default location.
    final tree = otherLocation?.androidTreeUri;
    final selected = tree == null
        ? otherLocation?.localRootPath
        : await NativeFolderPicker.resolveTreePath(tree);
    if (selected != null) {
      final oldPath = await previous.resolveSymbolicLinks();
      if (p.equals(selected, oldPath)) {
        return; // Leave it to the explicit migration.
      }
      for (final folder in folders) {
        final path = p.join(oldPath, p.basename(folder.path));
        if (p.equals(path, selected) ||
            p.isWithin(path, selected) ||
            p.isWithin(selected, path)) {
          throw FileSystemException('下载位置互相包含', selected);
        }
      }
    } else if (otherLocation != null) {
      // Some SAF providers do not expose the path. Avoid moving a folder
      // that might also be the user's selected source or destination.
      for (final folder in folders) {
        final name = p.basename(folder.path);
        if (await otherLocation.entryExists(name)) {
          throw FileSystemException('所选位置已存在同名漫画目录', name);
        }
      }
    }

    await storage.ensureReady();
    final root = storage.localRootPath!;
    if (await FileSystemEntity.type(root, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw FileSystemException('默认下载位置不是目录', root);
    }
    for (final folder in folders) {
      await _mergeAndroidEntry(folder, p.join(root, p.basename(folder.path)));
    }
  }

  static Future<void> _mergeAndroidEntry(
    FileSystemEntity source,
    String target,
  ) async {
    final type = await FileSystemEntity.type(target, followLinks: false);
    if (source is! File && source is! Directory) {
      throw FileSystemException('不支持的下载文件类型', source.path);
    }
    if (type == FileSystemEntityType.notFound) {
      await source.rename(target);
      return;
    }
    if (source is Directory && type == FileSystemEntityType.directory) {
      for (final entry in await source.list(followLinks: false).toList()) {
        await _mergeAndroidEntry(entry, p.join(target, p.basename(entry.path)));
      }
      await source.delete(); // Only remove an empty directory.
      return;
    }
    if (source is! File || type != FileSystemEntityType.file) {
      throw FileSystemException('下载目录中存在文件与目录重名', target);
    }

    final existing = File(target);
    final size = await source.length();
    final existingSize = await existing.length();
    if (size == 0 ||
        (size == existingSize &&
            await sha256.bind(source.openRead()).first ==
                await sha256.bind(existing.openRead()).first)) {
      await source.delete();
      return;
    }
    if (existingSize > 0) {
      // Keep both versions if the same page was downloaded with different contents.
      var backup = '$target.bak';
      for (
        var i = 1;
        await FileSystemEntity.type(backup, followLinks: false) !=
            FileSystemEntityType.notFound;
        i++
      ) {
        backup = '$target.$i.bak';
      }
      await existing.rename(backup);
    }
    await source.rename(target);
  }

  Future<DownloadStorageMigrationResult> copyAndVerify({
    required DownloadStorage source,
    required DownloadStorage destination,
    required ValueChanged<DownloadMigrationProgress> onProgress,
  }) async {
    await recoverPendingMigration();
    await source.ensureReady();
    await destination.ensureReady();

    final tasks = await _helper.getAll();
    final folderNames = tasks
        .map((task) => task.comic.title.legalized)
        .toSet()
        .toList();

    await adoptAndroid128Downloads(
      source,
      folderNames,
      otherLocation: destination,
    );
    await adoptAndroid128Downloads(
      destination,
      folderNames,
      otherLocation: source,
    );

    onProgress(
      const DownloadMigrationProgress(
        stage: DownloadMigrationStage.preparing,
        copiedBytes: 0,
        totalBytes: 0,
      ),
    );

    final sourceStats = <String, NativeDirectoryStats>{};
    var totalBytes = 0;
    for (final folderName in folderNames) {
      if (folderName.trim().isEmpty ||
          folderName == '.' ||
          folderName == '..' ||
          folderName.contains(RegExp(r'[/\\]'))) {
        throw FileSystemException('漫画目录名称无效', folderName);
      }
      if (await destination.entryExists(folderName)) {
        // On returning to the default, this comic can already be home and
        // have no files at the custom location. Keep it out of rollback.
        if (destination.android128DownloadPath != null &&
            !await source.entryExists(folderName) &&
            await destination.directoryExists(folderName)) {
          continue;
        }
        throw FileSystemException('目标位置已存在同名文件或目录', folderName);
      }
      if (!await source.directoryExists(folderName)) continue;
      final stats = await source.directoryStats(folderName);
      sourceStats[folderName] = stats;
      totalBytes += stats.totalBytes;
    }

    await _writePendingMigration(
      destination: destination,
      folderNames: sourceStats.keys.toList(),
    );

    final createdFolders = <String>[];
    try {
      var copiedBytes = 0;
      for (final folderName in sourceStats.keys) {
        onProgress(
          DownloadMigrationProgress(
            stage: DownloadMigrationStage.copying,
            copiedBytes: copiedBytes,
            totalBytes: totalBytes,
            currentFolder: folderName,
          ),
        );

        void reportBytes(int bytes) {
          copiedBytes += bytes;
          onProgress(
            DownloadMigrationProgress(
              stage: DownloadMigrationStage.copying,
              copiedBytes: copiedBytes,
              totalBytes: totalBytes,
              currentFolder: folderName,
            ),
          );
        }

        createdFolders.add(folderName);
        NativeDirectoryStats? verified;
        if (source.isAndroidSaf || destination.isAndroidSaf) {
          verified = await NativeFolderPicker.copyMigrationDirectory(
            folderName: folderName,
            sourceTreeUri: source.androidTreeUri,
            sourceRootPath: source.localRootPath,
            destinationTreeUri: destination.androidTreeUri,
            destinationRootPath: destination.localRootPath,
            onProgress: reportBytes,
          );
        } else {
          await destination.copyLocalDirectoryInto(
            source: Directory(source.absoluteFilePath(folderName)!),
            destinationRelativePath: folderName,
            onProgress: reportBytes,
          );
        }
        onProgress(
          DownloadMigrationProgress(
            stage: DownloadMigrationStage.verifying,
            copiedBytes: copiedBytes,
            totalBytes: totalBytes,
            currentFolder: folderName,
          ),
        );
        final actual = verified ?? await destination.directoryStats(folderName);
        final expected = sourceStats[folderName]!;
        if (actual.fileCount != expected.fileCount ||
            actual.totalBytes != expected.totalBytes) {
          throw FileSystemException('迁移后的文件校验失败', folderName);
        }
      }

      onProgress(
        DownloadMigrationProgress(
          stage: DownloadMigrationStage.verifying,
          copiedBytes: totalBytes,
          totalBytes: totalBytes,
        ),
      );
      return DownloadStorageMigrationResult(folderNames: createdFolders);
    } catch (_) {
      final cleaned = await _cleanupFolders(
        destination,
        createdFolders.reversed,
        logPrefix: 'cleanup failed migration target',
      );
      if (cleaned) {
        await markPendingMigrationCommitted();
      }
      rethrow;
    }
  }

  Future<void> cleanupSource({
    required DownloadStorage source,
    required DownloadStorageMigrationResult result,
    required ValueChanged<DownloadMigrationProgress> onProgress,
  }) async {
    for (final folderName in result.folderNames) {
      onProgress(
        DownloadMigrationProgress(
          stage: DownloadMigrationStage.cleaning,
          copiedBytes: 1,
          totalBytes: 1,
          currentFolder: folderName,
        ),
      );
      try {
        await source.deleteDirectory(folderName);
      } catch (error, stackTrace) {
        Log.w(
          'cleanup old download directory failed ($folderName)',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
  }

  Future<bool> cleanupDestination({
    required DownloadStorage destination,
    required DownloadStorageMigrationResult result,
  }) async {
    final cleaned = await _cleanupFolders(
      destination,
      result.folderNames.reversed,
      logPrefix: 'cleanup failed migration destination',
    );
    if (cleaned) {
      await markPendingMigrationCommitted();
    }
    return cleaned;
  }

  static Future<void> _writePendingMigration({
    required DownloadStorage destination,
    required List<String> folderNames,
  }) async {
    final journal = <String, Object?>{
      'destination': destination.toDescriptor(),
      'folderNames': folderNames,
    };
    await SharedPreferencesAsync().setString(
      _pendingMigrationKey,
      jsonEncode(journal),
    );
  }

  static _PendingMigrationJournal _decodeJournal(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid download migration journal');
    }
    final rawDestination = decoded['destination'];
    final rawFolderNames = decoded['folderNames'];
    if (rawDestination is! Map || rawFolderNames is! List) {
      throw const FormatException('Invalid download migration journal');
    }
    return _PendingMigrationJournal(
      destination: Map<String, Object?>.from(rawDestination),
      folderNames: rawFolderNames.whereType<String>().toList(),
    );
  }

  static Future<bool> _cleanupFolders(
    DownloadStorage storage,
    Iterable<String> folderNames, {
    required String logPrefix,
  }) async {
    var succeeded = true;
    for (final folderName in folderNames) {
      try {
        await storage.deleteDirectory(folderName);
      } catch (error, stackTrace) {
        succeeded = false;
        Log.w('$logPrefix ($folderName)', error: error, stackTrace: stackTrace);
      }
    }
    return succeeded;
  }
}

class _PendingMigrationJournal {
  const _PendingMigrationJournal({
    required this.destination,
    required this.folderNames,
  });

  final Map<String, Object?> destination;
  final List<String> folderNames;
}
