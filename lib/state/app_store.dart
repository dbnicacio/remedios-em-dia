import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../domain/ports.dart';
import '../domain/receipt_rules.dart';
import '../domain/backup_result.dart';
import '../domain/usecases/backup_usecases.dart';
import '../domain/usecases/category_usecases.dart';
import '../domain/usecases/receipt_usecases.dart';
import '../domain/usecases/reset_usecases.dart';
import '../domain/usecases/treatment_usecases.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/alarm_port.dart';

class AppStore extends ChangeNotifier with WidgetsBindingObserver {
  AppStore(
    this._repo,
    this.alarms, {
    required this.readBackup,
    required this.restoreBackup,
    required this.exportBackup,
    required this.resetApp,
    required this.manageCategories,
    required this.archiveTreatment,
    required this.attachReceipt,
    required this.removeReceipt,
    required this.readReceipt,
  });

  final AppRepository _repo;
  final AlarmScheduler alarms;

  // Troca de celular: a lógica está nos casos de uso do domínio.
  final ReadBackup readBackup;
  final RestoreBackup restoreBackup;
  final ExportBackup exportBackup;
  final ResetAppData resetApp;

  // Organização: categorias, encerrados e receitas.
  final ManageCategories manageCategories;
  final ArchiveTreatment archiveTreatment;
  final AttachReceipt attachReceipt;
  final RemoveReceipt removeReceipt;
  final ReadReceipt readReceipt;

  Snapshot data = const Snapshot();
  AlarmPermissions? permissions;

  /// O último agendamento falhou. A tela precisa avisar, porque o alarme pode
  /// não tocar.
  bool alarmsFailed = false;

  Timer? _clock;
  StreamSubscription<void>? _changes;

  DateTime get now => DateTime.now();

  Future<void> start() async {
    WidgetsBinding.instance.addObserver(this);
    _changes = alarms.changed.listen((_) => refresh());
    // Atualiza textos como "Atrasado 5 min".
    _clock = Timer.periodic(
      const Duration(seconds: 30),
      (_) => notifyListeners(),
    );
    await _reload();
    unawaited(refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _changes?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  Future<void> _reload() async {
    data = await _repo.load();
    notifyListeners();
  }

  Future<void> refresh() async {
    await _reload();
    await _syncAlarms();
  }

  Future<void> _syncAlarms() async {
    try {
      permissions = await alarms.permissions();
      await alarms.sync();
      alarmsFailed = false;
    } on Object catch (error) {
      debugPrint('Falha ao agendar alarmes: ${error.runtimeType}');
      alarmsFailed = true;
    }
    notifyListeners();
  }

  /// Cancelar um aviso nunca pode impedir que o dado salvo apareça na tela.
  Future<void> _quietly(Future<void> Function() job) async {
    try {
      await job();
    } on Object catch (error) {
      debugPrint('Falha ao cancelar aviso: ${error.runtimeType}');
      alarmsFailed = true;
    }
  }

  // Perfis

  Future<int> addProfile(String name, int color, {ProfileKind kind = ProfileKind.person}) async {
    final id = await _repo.addProfile(name, color, kind: kind);
    await _reload();
    return id;
  }

  Future<void> updateProfile(Profile profile) async {
    await _repo.updateProfile(profile);
    await refresh();
  }

  Future<void> deleteProfile(int id) async {
    for (final m in data.medicines) {
      if (m.profileId == id) await _removeReceiptIfAny(m.id);
    }
    await _repo.deleteProfile(id);
    await _quietly(alarms.clearAll);
    await refresh();
  }

  // Remédios

  /// Devolve o ID do remédio criado, para anexar a receita logo em seguida.
  Future<int> addMedicine(
    Medicine m,
    ScheduleVersion v,
    Centi initialStock,
  ) async {
    final id = await _repo.addMedicine(m, v, initialStock: initialStock);
    await refresh();
    return id;
  }

  /// Encerra à mão ou reativa. Os alarmes são reagendados pelo refresh.
  Future<void> setArchived(Medicine m, {required bool archived}) async {
    await archiveTreatment(m.id, archived: archived);
    await refresh();
  }

  // Categorias

  Future<void> addCategory(String name) async {
    await manageCategories.add(name, data.categories);
    await _reload();
  }

  Future<void> renameCategory(String from, String to) async {
    await manageCategories.rename(from, to, data.categories);
    await _reload();
  }

  Future<void> deleteCategory(String name) async {
    await manageCategories.delete(name);
    await _reload();
  }

  // Receitas

  Future<void> attachReceiptTo(int medicineId, Uint8List bytes) async {
    await attachReceipt(medicineId, bytes);
    await _reload();
  }

  Future<void> removeReceiptOf(int medicineId) async {
    await removeReceipt(medicineId);
    await _reload();
  }

  Future<Uint8List> receiptBytes(Receipt receipt) => readReceipt(receipt);

  Future<void> _removeReceiptIfAny(int medicineId) async {
    if (data.receipts.containsKey(medicineId)) await removeReceipt(medicineId);
  }

  Future<void> updateMedicine(
    Medicine m, {
    ScheduleVersion? newVersion,
    Centi? setStock,
  }) async {
    await _repo.updateMedicine(m, newVersion: newVersion, setStock: setStock);
    await refresh();
  }

  Future<void> setPaused(Medicine m, bool paused) async {
    await _repo.setPaused(m.id, paused, nextMinute(now));
    if (paused) await _quietly(alarms.clearAll);
    await refresh();
  }

  Future<void> deleteMedicine(int id) async {
    // A receita sai antes: o banco apaga a linha, mas o arquivo cifrado é do cofre.
    await _removeReceiptIfAny(id);
    await _repo.deleteMedicine(id);
    await _quietly(alarms.clearAll);
    await refresh();
  }

  bool isPaused(Medicine m) => data.versions[m.id]?.lastOrNull?.paused ?? false;

  // Doses

  Future<List<DoseRecord>> recordsOn(DateTime day) => _repo.recordsOn(day);

  Future<void> record(
    int profileId,
    DateTime slot,
    List<int> medicineIds,
    DoseStatus status,
  ) async {
    await _repo.record(profileId, slot, medicineIds, status);
    await _reload();
    await _quietly(() => alarms.silence(profileId, slot));
    await _syncAlarms();
  }

  Future<void> undo(int medicineId, DateTime slot) async {
    await _repo.undo(medicineId, slot);
    await refresh();
  }

  Future<void> snooze(int profileId, DateTime slot) async {
    await _repo.snooze(profileId, slot, now.add(snoozeDuration));
    await _quietly(() => alarms.silence(profileId, slot));
    await refresh();
  }

  /// Para o som agora e mantém as próximas repetições.
  Future<void> silence(int profileId, DateTime slot) async {
    await _quietly(() => alarms.silence(profileId, slot));
    await _syncAlarms();
  }

  // Estoque

  /// Lê o arquivo sem alterar nada, para mostrar o resumo antes da confirmação.
  Future<BackupContent> readFile(String text, {String? password}) =>
      readBackup(text, password: password);

  /// Gera o arquivo de troca com os dados atuais. Receitas exigem senha.
  Future<String> makeBackup({String? password, bool includeReceipts = false}) =>
      exportBackup(DateTime.now(), password: password, includeReceipts: includeReceipts);

  /// Substitui os dados deste celular pelo conteúdo confirmado. Os alarmes
  /// antigos são cancelados e reagendados a partir dos novos dados.
  Future<void> replaceWith(BackupContent content) async {
    await restoreBackup(content);
    await _quietly(alarms.clearAll);
    await refresh();
  }

  /// Apaga tudo e volta ao cadastro inicial. Se falhar, os dados ficam como estavam.
  Future<void> resetAll() async {
    await resetApp();
    alarmsFailed = false;
    await _reload();
  }

  /// Salva formato, som e tema. Mudanças de alarme reagendam as doses pendentes.
  Future<void> setSettings(AppSettings settings) async {
    await _repo.saveSettings(settings);
    await refresh();
  }

  Future<void> addPurchase(int medicineId, Centi amount) async {
    await _repo.addPurchase(medicineId, amount);
    await _quietly(() => alarms.clearBuyReminder(medicineId));
    await refresh();
  }

  Future<void> setStock(int medicineId, Centi amount) async {
    await _repo.setStock(medicineId, amount);
    await _quietly(() => alarms.clearBuyReminder(medicineId));
    await refresh();
  }
}

/// Uma mudança feita "agora" vale a partir do próximo minuto e preserva a dose
/// do minuto atual.
DateTime nextMinute(DateTime now) =>
    floorMinute(now).add(const Duration(minutes: 1));

class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child})
    : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// Para usar em eventos, sem reconstruir o widget quando os dados mudarem.
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
