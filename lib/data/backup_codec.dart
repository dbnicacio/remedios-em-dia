import '../domain/backup_result.dart';
import '../domain/models.dart';
import '../domain/ports.dart';
import '../domain/receipt_rules.dart';
import 'backup.dart' as format;

/// Adaptador da porta [BackupCodec]: o formato JSON e a criptografia vivem aqui.
class BackupCodecImpl implements BackupCodec {
  const BackupCodecImpl();

  @override
  Future<String> encode(
    Snapshot snapshot,
    DateTime now, {
    String? password,
    List<ReceiptPayload> receipts = const [],
  }) => format.encodeBackup(snapshot, now, password: password, receipts: receipts);

  @override
  Future<BackupContent> decode(String text, {String? password}) =>
      format.decodeBackup(text, password: password);
}
