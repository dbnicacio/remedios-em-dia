import '../backup_result.dart';
import '../models.dart';
import '../ports.dart';
import '../receipt_rules.dart';

/// Lê um arquivo de troca sem alterar nada. A tela mostra o resumo antes de
/// qualquer substituição.
///
/// Se o arquivo estiver protegido e [password] for nulo, lança [PasswordRequired].
class ReadBackup {
  const ReadBackup({required this.codec});

  final BackupCodec codec;

  Future<BackupContent> call(String text, {String? password}) =>
      codec.decode(text, password: password);
}

/// Substitui os dados deste celular pelo conteúdo já lido e confirmado.
///
/// As receitas são gravadas no cofre antes. Só depois que o banco confirma a
/// troca é que as receitas antigas são apagadas. Se a troca falhar, as novas
/// são apagadas e nada muda.
class RestoreBackup {
  const RestoreBackup({required this.repository, required this.vault});

  final AppRepository repository;
  final ReceiptVault vault;

  Future<void> call(BackupContent content) async {
    final current = await repository.load();
    final oldFiles = [for (final r in current.receipts.values) r.file];

    final written = <String>[];
    final receipts = <int, Receipt>{};
    try {
      for (final p in content.receipts) {
        final file = await vault.save(p.bytes);
        written.add(file);
        receipts[p.medicineId] = Receipt(
          medicineId: p.medicineId,
          file: file,
          kind: p.kind,
          bytes: p.bytes.length,
        );
      }
      await repository.restore(content, receipts: receipts);
    } on Object {
      for (final file in written) {
        await vault.delete(file);
      }
      rethrow;
    }
    for (final file in oldFiles) {
      await vault.delete(file);
    }
  }
}

/// Gera o texto do arquivo de troca a partir dos dados atuais.
///
/// Com [includeReceipts], a senha é obrigatória: receitas são dados de saúde e
/// nunca saem sem criptografia.
class ExportBackup {
  const ExportBackup({
    required this.codec,
    required this.repository,
    required this.vault,
  });

  final BackupCodec codec;
  final AppRepository repository;
  final ReceiptVault vault;

  Future<String> call(
    DateTime now, {
    String? password,
    bool includeReceipts = false,
  }) async {
    if (includeReceipts && (password == null || password.isEmpty)) {
      throw const BackupFailure(
        'Para levar as receitas, defina uma senha. Sem senha, elas não saem do celular.',
      );
    }
    final snapshot = await repository.load(now: now);
    final payloads = <ReceiptPayload>[];
    if (includeReceipts) {
      for (final r in snapshot.receipts.values) {
        payloads.add(ReceiptPayload(
          medicineId: r.medicineId,
          kind: r.kind,
          bytes: await vault.read(r.file),
        ));
      }
    }
    return codec.encode(snapshot, now, password: password, receipts: payloads);
  }
}

/// Tamanho total das receitas que a exportação levaria, para o aviso antes de exportar.
int receiptsBytes(Snapshot s) => s.receipts.values.fold(0, (sum, r) => sum + r.bytes);
