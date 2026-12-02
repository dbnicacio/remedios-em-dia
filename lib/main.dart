import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'data/backup_codec.dart';
import 'data/receipt_stores.dart';
import 'data/receipt_vault.dart';
import 'data/repository.dart';
import 'ui/receipt_io.dart';
import 'domain/usecases/backup_usecases.dart';
import 'domain/usecases/category_usecases.dart';
import 'domain/usecases/receipt_usecases.dart';
import 'domain/usecases/reset_usecases.dart';
import 'domain/usecases/treatment_usecases.dart';
import 'services/alarm_service.dart';
import 'state/app_store.dart';

/// Ponto de composição: aqui se escolhe a implementação concreta de cada porta.
/// O resto do app depende só das interfaces do domínio.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Atkinson Hyperlegible Next'], text);
  });

  final repo = await Repository.open();
  // PDFs abertos numa sessão anterior são apagados ao iniciar.
  await clearOpenedReceipts();
  final alarms = AlarmService(repo);
  final launch = await alarms.init();
  const codec = BackupCodecImpl();

  // Receitas ficam numa pasta privada do app, ao lado do banco, e cifradas.
  final vault = EncryptedReceiptVault(
    directory: () async => Directory(p.join(await getDatabasesPath(), 'receitas')),
    keys: const SecureReceiptKeyStore(),
  );
  const reducer = PhotoReceiptReducer();

  final store = AppStore(
    repo,
    alarms,
    readBackup: const ReadBackup(codec: codec),
    restoreBackup: RestoreBackup(repository: repo, vault: vault),
    exportBackup: ExportBackup(codec: codec, repository: repo, vault: vault),
    resetApp: ResetAppData(repo, alarms, vault),
    manageCategories: ManageCategories(repository: repo),
    archiveTreatment: ArchiveTreatment(repository: repo),
    attachReceipt: AttachReceipt(repository: repo, vault: vault, reducer: reducer),
    removeReceipt: RemoveReceipt(repository: repo, vault: vault),
    readReceipt: ReadReceipt(vault: vault),
  );
  await store.start();
  runApp(RemediosApp(store: store, launch: launch));
}
