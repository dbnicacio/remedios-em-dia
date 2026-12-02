import 'dart:typed_data';

import '../ports.dart';
import '../receipt_rules.dart';

/// Receita recusada antes de ser guardada. A mensagem vai direto para a tela.
class ReceiptRejected implements Exception {
  const ReceiptRejected(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Confere, reduz e guarda a receita. A anterior, se houver, é apagada.
///
/// Ordem importa: se algo falhar, o arquivo novo é apagado e a receita antiga
/// continua valendo.
class AttachReceipt {
  const AttachReceipt({
    required this.repository,
    required this.vault,
    required this.reducer,
  });

  final AppRepository repository;
  final ReceiptVault vault;
  final ReceiptImageReducer reducer;

  Future<void> call(int medicineId, Uint8List original) async {
    final problem = receiptProblem(original);
    if (problem != null) throw ReceiptRejected(receiptMessage(problem));
    final kind = detectReceiptKind(original)!;

    // Foto vira JPEG reduzido e sem metadados. PDF é guardado como veio.
    final stored = kind == ReceiptKind.pdf ? original : await reducer.reduce(original);
    if (stored.length > maxReceiptStoredBytes) {
      throw const ReceiptRejected('A receita ficou grande demais depois da redução. Tire outra foto.');
    }

    final file = await vault.save(stored);
    try {
      final previous = await repository.setReceipt(
        medicineId,
        Receipt(
          medicineId: medicineId,
          file: file,
          kind: kind == ReceiptKind.pdf ? ReceiptKind.pdf : ReceiptKind.jpeg,
          bytes: stored.length,
        ),
      );
      if (previous != null) await vault.delete(previous);
    } on Object {
      await vault.delete(file);
      rethrow;
    }
  }
}

/// Remove a receita do remédio e apaga o arquivo.
class RemoveReceipt {
  const RemoveReceipt({required this.repository, required this.vault});

  final AppRepository repository;
  final ReceiptVault vault;

  Future<void> call(int medicineId) async {
    final file = await repository.removeReceipt(medicineId);
    if (file != null) await vault.delete(file);
  }
}

/// Lê o conteúdo da receita para mostrar. O conteúdo não é guardado em lugar nenhum fora do cofre.
class ReadReceipt {
  const ReadReceipt({required this.vault});

  final ReceiptVault vault;

  Future<Uint8List> call(Receipt receipt) => vault.read(receipt.file);
}
