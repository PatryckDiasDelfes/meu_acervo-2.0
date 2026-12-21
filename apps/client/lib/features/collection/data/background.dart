import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/acervo_api.dart';
import 'local/stub.dart' if (dart.library.io) 'local/native.dart';
import 'local/vault.dart';
import 'offline_library.dart';

bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
Future<void> startSyncWorker() async {
  if (!_android) return;
  try {
    await Workmanager().initialize(dispatchSync);
  } catch (_) {
    debugPrint('Agendamento Android indisponível.');
  }
}

Future<void> cancelUpload(String owner) async {
  if (!_android) return;
  try {
    await Workmanager().cancelByUniqueName('upload-$owner');
  } catch (_) {
    debugPrint('Agendamento Android indisponível.');
  }
}

Future<void> scheduleUpload(String owner) async {
  if (!_android) return;
  try {
    await Workmanager().registerOneOffTask(
      'upload-$owner',
      'upload',
      inputData: {'owner': owner},
      constraints: Constraints(networkType: NetworkType.connected),
      initialDelay: const Duration(minutes: 1),
      existingWorkPolicy: ExistingWorkPolicy.keep,
    );
  } catch (_) {
    debugPrint('Envio aguardará a retomada do aplicativo.');
  }
}

@pragma('vm:entry-point')
void dispatchSync() {
  Workmanager().executeTask((task, input) async {
    final owner = input?['owner'];
    if (task != 'upload' || owner is! String || !AppConfig.isConfigured) {
      return true;
    }
    final client = http.Client();
    OfflineLibrary? db;
    LibraryVault? preflightVault;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final key =
          'sb-${Uri.parse(AppConfig.supabaseUrl).host.split('.').first}-auth-token';
      final raw = prefs.getString(key);
      if (raw == null) return true;
      final session = Session.fromJson(jsonDecode(raw));
      if (session == null || session.user.id != owner || session.isExpired) {
        return true;
      }
      final api = AcervoApi(
        AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/$'), ''),
        client,
        () => session.accessToken,
      );
      final vault = await openNativeVault(owner, background: true);
      if (vault == null) return true;
      preflightVault = vault;
      if (!await vault.hasPendingOperations()) return true;
      db = OfflineLibrary(
        api,
        owner,
        background: true,
        vaultFactory: () async => vault,
      );
      preflightVault = null;
      await db.open();
      if (db.pending == 0) return true;
      await db.sync();
      return db.pending == 0 || db.conflict != null;
    } catch (_) {
      return false;
    } finally {
      client.close();
      await db?.shutdown();
      await preflightVault?.close();
    }
  });
}
