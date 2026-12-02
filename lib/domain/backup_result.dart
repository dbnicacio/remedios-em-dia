import 'models.dart';
import 'receipt_rules.dart';

/// O que uma leitura de arquivo de troca produziu, pronto para ser restaurado.
class BackupContent {
  const BackupContent({
    required this.snapshot,
    required this.exportedAt,
    required this.skippedHistory,
    required this.date,
    this.receipts = const [],
  });

  final Snapshot snapshot;

  /// Momento da exportação, no formato AAAA-MM-DDTHH:MM.
  final String exportedAt;

  /// Registros antigos que não puderam ser ligados a um remédio existente.
  final int skippedHistory;
  final DateTime date;

  /// Receitas que vieram no arquivo, já conferidas (tipo e tamanho).
  final List<ReceiptPayload> receipts;
}

/// Falha de leitura ou escrita de um arquivo de troca, com mensagem para a pessoa.
class BackupFailure implements Exception {
  const BackupFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// O arquivo está protegido por senha e ela ainda não foi informada.
class PasswordRequired implements Exception {
  const PasswordRequired();
}
