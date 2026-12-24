import 'dart:typed_data';

import 'backup_result.dart';
import 'models.dart';
import 'receipt_rules.dart';

/// Porta de persistência. O domínio e a interface falam só com esta interface;
/// o SQLite é um detalhe da implementação em `data/`.
abstract interface class AppRepository {
  // Leitura
  Future<Snapshot> load({DateTime? now});

  // Configurações e troca de celular
  Future<void> saveSettings(AppSettings settings);

  /// Substitui todos os dados pelos de um arquivo de troca, em uma única transação.
  /// [receipts] traz os nomes dos arquivos já gravados no cofre.
  Future<void> restore(BackupContent content, {Map<int, Receipt> receipts = const {}});

  /// Apaga todos os dados e as configurações, voltando ao app recém-instalado.
  Future<void> resetAll();

  // Pessoas
  Future<int> addProfile(String name, int color, {ProfileKind kind = ProfileKind.person});
  Future<void> updateProfile(Profile profile);
  Future<void> deleteProfile(int id);

  // Remédios e horários
  Future<int> addMedicine(Medicine m, ScheduleVersion v, {Centi initialStock = 0});
  Future<void> updateMedicine(Medicine m, {ScheduleVersion? newVersion, Centi? setStock});
  Future<void> setPaused(int medicineId, bool paused, DateTime from);
  Future<void> setArchived(int medicineId, bool archived);
  Future<void> deleteMedicine(int id);

  // Categorias criadas pela pessoa
  Future<void> addCategory(String name);
  Future<void> renameCategory(String from, String to);
  Future<void> deleteCategory(String name);

  // Receitas: só o registro. O conteúdo fica no cofre.
  /// Guarda a receita e devolve o nome do arquivo anterior, se havia um, para apagar.
  Future<String?> setReceipt(int medicineId, Receipt receipt);

  /// Remove o registro e devolve o nome do arquivo que deve ser apagado.
  Future<String?> removeReceipt(int medicineId);

  // Doses
  /// Registra as doses do horário que existem na agenda e ainda não têm registro.
  /// Devolve os ids dos remédios que foram de fato registrados.
  Future<List<int>> record(
    int profileId,
    DateTime slot,
    List<int> medicineIds,
    DoseStatus status, {
    DateTime? now,
  });
  /// Doses registradas em [day], por mais antigo que seja. [load] só traz os
  /// últimos dias.
  Future<List<DoseRecord>> recordsOn(DateTime day);
  Future<void> undo(int medicineId, DateTime slot);
  Future<void> snooze(int profileId, DateTime slot, DateTime until);

  // Estoque
  Future<void> addPurchase(int medicineId, Centi amount);
  Future<void> setStock(int medicineId, Centi value);

  // Identificadores de alarme (o Android exige inteiros)
  Future<Map<String, int>> alarmIds(Iterable<String> keys);
  Future<void> pruneAlarmIds(DateTime now);
}

/// Cofre das receitas. Guarda o conteúdo cifrado e devolve só um nome de arquivo.
abstract interface class ReceiptVault {
  Future<String> save(Uint8List bytes);
  Future<Uint8List> read(String file);
  Future<void> delete(String file);

  /// Apaga todas as receitas e a chave de cifragem.
  Future<void> deleteAll();
}

/// Reduz uma foto para guardar. Devolve JPEG sem metadados (sem localização da foto).
abstract interface class ReceiptImageReducer {
  Future<Uint8List> reduce(Uint8List bytes);
}

/// Porta do formato de arquivo de troca. A implementação cuida de JSON e criptografia.
abstract interface class BackupCodec {
  /// Com [receipts], a senha é obrigatória: as receitas nunca saem sem cifra.
  Future<String> encode(
    Snapshot snapshot,
    DateTime now, {
    String? password,
    List<ReceiptPayload> receipts = const [],
  });

  /// Lança [PasswordRequired] se o arquivo for protegido e [password] for nulo.
  Future<BackupContent> decode(String text, {String? password});
}
