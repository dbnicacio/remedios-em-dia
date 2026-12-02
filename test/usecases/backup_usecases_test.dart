// TDD: estes testes definem o comportamento dos casos de uso de troca de celular.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/ports.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';
import 'package:remedios_em_dia/domain/usecases/backup_usecases.dart';

class FakeRepository implements AppRepository {
  Snapshot snapshot = const Snapshot();
  BackupContent? restored;
  Map<int, Receipt> restoredReceipts = const {};
  int restoreCalls = 0;

  @override
  Future<Snapshot> load({DateTime? now}) async => snapshot;

  @override
  Future<void> restore(BackupContent content, {Map<int, Receipt> receipts = const {}}) async {
    restoreCalls++;
    restored = content;
    restoredReceipts = receipts;
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {}

  // Operações de dados que estes testes não usam.
  @override
  Object noSuchMethod(Invocation invocation) => throw UnimplementedError('');
}

class FakeVault implements ReceiptVault {
  final files = <String, Uint8List>{};
  final deleted = <String>[];
  int _n = 0;

  @override
  Future<String> save(Uint8List bytes) async {
    final name = 'arq${_n++}.bin';
    files[name] = bytes;
    return name;
  }

  @override
  Future<Uint8List> read(String file) async => files[file]!;

  @override
  Future<void> delete(String file) async {
    deleted.add(file);
    files.remove(file);
  }

  @override
  Future<void> deleteAll() async => files.clear();
}

class FakeCodec implements BackupCodec {
  BackupContent? content;
  Object? failure;
  String? lastPassword;
  List<ReceiptPayload> lastReceipts = const [];
  String encoded = '{}';

  @override
  Future<BackupContent> decode(String text, {String? password}) async {
    lastPassword = password;
    if (failure != null) throw failure!;
    return content!;
  }

  @override
  Future<String> encode(
    Snapshot snapshot,
    DateTime now, {
    String? password,
    List<ReceiptPayload> receipts = const [],
  }) async {
    lastPassword = password;
    lastReceipts = receipts;
    return encoded;
  }
}

BackupContent _content({int skipped = 0, List<ReceiptPayload> receipts = const []}) => BackupContent(
  snapshot: const Snapshot(),
  exportedAt: '2026-12-01T14:00',
  skippedHistory: skipped,
  date: DateTime(2026, 12, 1),
  receipts: receipts,
);

void main() {
  group('ler arquivo (antes da confirmação)', () {
    late FakeRepository repo;
    late FakeCodec codec;
    late ReadBackup readBackup;

    setUp(() {
      repo = FakeRepository();
      codec = FakeCodec();
      readBackup = ReadBackup(codec: codec);
    });

    test('devolve o conteúdo sem alterar nenhum dado', () async {
      codec.content = _content();
      final content = await readBackup('texto', password: null);
      expect(content, same(codec.content));
      expect(repo.restoreCalls, 0);
    });

    test('arquivo protegido sem senha pede a senha', () async {
      codec.failure = const PasswordRequired();
      await expectLater(
        readBackup('texto', password: null),
        throwsA(isA<PasswordRequired>()),
      );
    });

    test('senha informada é repassada ao codec', () async {
      codec.content = _content();
      await readBackup('texto', password: 'segredo-123');
      expect(codec.lastPassword, 'segredo-123');
    });

    test('arquivo inválido é recusado com mensagem', () async {
      codec.failure = const BackupFailure('O arquivo está incompleto ou danificado.');
      await expectLater(
        readBackup('texto', password: null),
        throwsA(isA<BackupFailure>()),
      );
    });
  });

  group('restaurar depois da confirmação', () {
    test('substitui os dados uma única vez, com o conteúdo lido', () async {
      final repo = FakeRepository();
      final content = _content(skipped: 3);
      await RestoreBackup(repository: repo, vault: FakeVault())(content);
      expect(repo.restoreCalls, 1);
      expect(repo.restored, same(content));
      expect(repo.restored!.skippedHistory, 3);
    });

    test('grava as receitas no cofre e manda os nomes dos arquivos ao banco', () async {
      final repo = FakeRepository();
      final vault = FakeVault();
      final payload = ReceiptPayload(medicineId: 4, kind: ReceiptKind.jpeg, bytes: Uint8List.fromList([1, 2, 3]));
      await RestoreBackup(repository: repo, vault: vault)(_content(receipts: [payload]));
      final saved = repo.restoredReceipts[4]!;
      expect(vault.files[saved.file], [1, 2, 3]);
      expect(saved.bytes, 3);
      expect(saved.kind, ReceiptKind.jpeg);
    });

    test('receitas antigas são apagadas só depois que a troca dá certo', () async {
      final repo = FakeRepository()
        ..snapshot = const Snapshot(receipts: {
          1: Receipt(medicineId: 1, file: 'velha.bin', kind: ReceiptKind.pdf, bytes: 9),
        });
      final vault = FakeVault()..files['velha.bin'] = Uint8List(9);
      await RestoreBackup(repository: repo, vault: vault)(_content());
      expect(vault.deleted, ['velha.bin']);
    });

    test('se a troca falhar, as receitas recém-gravadas são apagadas e as antigas ficam', () async {
      final repo = _FailingRestore();
      final vault = FakeVault()..files['velha.bin'] = Uint8List(9);
      final payload = ReceiptPayload(medicineId: 4, kind: ReceiptKind.jpeg, bytes: Uint8List.fromList([1]));
      await expectLater(
        RestoreBackup(repository: repo, vault: vault)(_content(receipts: [payload])),
        throwsStateError,
      );
      expect(vault.files.keys, ['velha.bin']);
    });
  });

  group('exportar', () {
    test('gera o arquivo a partir dos dados atuais, sem senha por padrão', () async {
      final repo = FakeRepository();
      final codec = FakeCodec()..encoded = 'arquivo';
      final text = await ExportBackup(codec: codec, repository: repo, vault: FakeVault())(DateTime(2026, 12, 1));
      expect(text, 'arquivo');
      expect(codec.lastPassword, isNull);
      expect(codec.lastReceipts, isEmpty);
    });

    test('repassa a senha quando o usuário protege o arquivo', () async {
      final codec = FakeCodec();
      await ExportBackup(codec: codec, repository: FakeRepository(), vault: FakeVault())(
        DateTime(2026, 12, 1),
        password: 'senha-forte-1',
      );
      expect(codec.lastPassword, 'senha-forte-1');
    });

    test('levar receitas sem senha é recusado antes de ler qualquer receita', () async {
      final codec = FakeCodec();
      await expectLater(
        ExportBackup(codec: codec, repository: FakeRepository(), vault: FakeVault())(
          DateTime(2026, 12, 1),
          includeReceipts: true,
        ),
        throwsA(isA<BackupFailure>()),
      );
      expect(codec.lastReceipts, isEmpty);
    });

    test('levar receitas com senha lê cada uma do cofre', () async {
      final vault = FakeVault()..files['r1.bin'] = Uint8List.fromList([7, 7]);
      final repo = FakeRepository()
        ..snapshot = const Snapshot(receipts: {
          3: Receipt(medicineId: 3, file: 'r1.bin', kind: ReceiptKind.jpeg, bytes: 2),
        });
      final codec = FakeCodec();
      await ExportBackup(codec: codec, repository: repo, vault: vault)(
        DateTime(2026, 12, 1),
        password: 'senha-forte-1',
        includeReceipts: true,
      );
      expect(codec.lastReceipts.single.medicineId, 3);
      expect(codec.lastReceipts.single.bytes, [7, 7]);
    });
  });
}

class _FailingRestore extends FakeRepository {
  @override
  Future<void> restore(BackupContent content, {Map<int, Receipt> receipts = const {}}) async {
    throw StateError('falha ao gravar');
  }
}
