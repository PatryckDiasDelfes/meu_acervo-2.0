import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:hive_ce/hive.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show compute;

import 'epub_binary_store.dart';
import 'epub_import.dart';

class EpubImportQueue {
  const EpubImportQueue();
  static const _maxQueuedImportBytes = 100 * 1024 * 1024;
  static const maxBooks = 10;
  Future<({String? id, String? error})> stageFile(
    Box<dynamic> queue,
    XFile file,
  ) async {
    final name = file.name.trim();
    if (!name.toLowerCase().endsWith('.epub')) {
      return (id: null, error: '$name: extensão inválida.');
    }

    try {
      final length = await file.length();
      if (length == 0) return (id: null, error: '$name: arquivo vazio.');
      if (length > epubImportLimit) {
        return (id: null, error: '$name: excede 25 MiB.');
      }
      final queuedBytes = queue.values.whereType<Map>().fold<int>(0, (
        sum,
        item,
      ) {
        final bytes = item['bytes'];
        return sum + (bytes is Uint8List ? bytes.length : 0);
      });
      if (queuedBytes + length > _maxQueuedImportBytes) {
        return (
          id: null,
          error:
              '$name: fila temporária excede 100 MiB; conclua os itens pendentes antes de adicionar mais arquivos.',
        );
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return (id: null, error: '$name: arquivo vazio.');
      if (bytes.length > epubImportLimit) {
        return (id: null, error: '$name: excede 25 MiB.');
      }
      if (queuedBytes + bytes.length > _maxQueuedImportBytes) {
        return (
          id: null,
          error:
              '$name: fila temporária excede 100 MiB; conclua os itens pendentes antes de adicionar mais arquivos.',
        );
      }
      final id = const Uuid().v4();
      await queue.put(id, {
        'id': id,
        'name': name,
        'bytes': bytes,
        'queuedAt': DateTime.now().toIso8601String(),
      });
      return (id: id, error: null);
    } catch (_) {
      return (
        id: null,
        error: '$name: não foi possível preparar o arquivo para importação.',
      );
    }
  }

  Future<({bool imported, bool duplicate, bool retryable, String? error})>
  importQueuedFile(Box<dynamic> library, Map<String, dynamic> item) async {
    final name = item['name'] as String? ?? 'Arquivo EPUB';
    final rawBytes = item['bytes'];
    String? binaryPath;
    if (rawBytes is! List<int>) {
      return (
        imported: false,
        duplicate: false,
        retryable: false,
        error: '$name: item temporário inválido.',
      );
    }

    try {
      final bytes = rawBytes is Uint8List
          ? rawBytes
          : Uint8List.fromList(rawBytes);
      final details = await compute(inspectEpubBook, bytes);
      final existing = findImportedEpub(library.values, bytes, details.hash);
      if (existing != null) {
        return (
          imported: false,
          duplicate: true,
          retryable: false,
          error: null,
        );
      }
      if (library.values.whereType<Map>().where(isEpubRecord).length >=
          maxBooks) {
        return (
          imported: false,
          duplicate: false,
          retryable: true,
          error:
              'Limite de $maxBooks EPUBs atingido. Remova um livro para importar outro.',
        );
      }

      final id = const Uuid().v4();
      binaryPath = await saveEpubBinary(id, bytes);
      await library.put(id, <String, dynamic>{
        'id': id,
        'name': name,
        if (binaryPath != null) 'storagePath': binaryPath else 'bytes': bytes,
        'sha256': details.hash,
        'metadataLoaded': true,
        'title': details.title,
        'cover': details.cover,
        'cfi': null,
        'progress': 0.0,
        'addedAt': DateTime.now().toIso8601String(),
      });
      return (imported: true, duplicate: false, retryable: false, error: null);
    } on FormatException catch (error) {
      return (
        imported: false,
        duplicate: false,
        retryable: false,
        error: '$name: ${error.message}',
      );
    } catch (_) {
      if (binaryPath != null) {
        try {
          await deleteEpubBinary(binaryPath);
        } catch (_) {
          // A limpeza de um arquivo órfão não substitui a falha original.
        }
      }
      return (
        imported: false,
        duplicate: false,
        retryable: true,
        error: '$name: falha ao salvar; ficará pendente para nova tentativa.',
      );
    }
  }
}
