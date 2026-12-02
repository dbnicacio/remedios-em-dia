// TDD: categoria, encerrado e receita atravessam a troca de celular, com as proteções do arquivo.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/backup.dart';
import 'package:remedios_em_dia/domain/backup_result.dart';
import 'package:remedios_em_dia/domain/models.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 9, 9, 9]);

Snapshot _snap({String category = 'Antibiótico', bool archived = true, List<String> custom = const ['Colírio']}) =>
    Snapshot(
      profiles: const [Profile(id: 1, name: 'Ana', color: 0)],
      medicines: [
        Medicine(id: 4, profileId: 1, name: 'Remédio B', strength: '500 mg', category: category, archived: archived),
      ],
      versions: {
        4: [
          ScheduleVersion(
            effectiveFrom: DateTime(2026, 9, 2),
            times: const [480],
            startDate: DateTime(2026, 9, 2),
            endDate: DateTime(2026, 9, 9),
            dose: 100,
          ),
        ],
      },
      categories: custom,
    );

final _now = DateTime(2026, 12, 2, 9);

void main() {
  test('categoria, encerrado e categorias criadas voltam iguais', () async {
    final text = await encodeBackup(_snap(), _now, password: 'senha-forte-1');
    final back = await decodeBackup(text, password: 'senha-forte-1');
    final m = back.snapshot.medicines.single;
    expect(m.category, 'Antibiótico');
    expect(m.archived, isTrue);
    expect(back.snapshot.categories, ['Colírio']);
  });

  test('arquivo sem os campos novos (do protótipo) lê como ativo e sem categoria', () async {
    const text = '{"app":"remedios-em-dia","version":1,"exportedAt":"2026-12-01T10:00",'
        '"data":{"people":[{"id":1,"name":"Ana"}],"meds":[{"id":1,"person":1,"name":"Remédio A",'
        '"strength":"","unit":"comprimido","dose":100,"times":["08:00"],"pack":0,"stock":0,"lead":5,'
        '"doctor":"","purpose":"","start":"2026-12-01","end":""}],"records":{},"snoozed":{},"history":[],'
        '"settings":{},"date":"2026-12-01","now":"10:00","next":2}}';
    final back = await decodeBackup(text);
    final m = back.snapshot.medicines.single;
    expect(m.category, '');
    expect(m.archived, isFalse);
  });

  test('receita sem senha não sai no arquivo', () async {
    await expectLater(
      encodeBackup(
        _snap(),
        _now,
        receipts: [ReceiptPayload(medicineId: 4, kind: ReceiptKind.jpeg, bytes: _jpeg)],
      ),
      throwsA(isA<BackupFailure>()),
    );
  });

  test('receita volta com o mesmo conteúdo, depois da senha', () async {
    final text = await encodeBackup(
      _snap(),
      _now,
      password: 'senha-forte-1',
      receipts: [ReceiptPayload(medicineId: 4, kind: ReceiptKind.jpeg, bytes: _jpeg)],
    );
    expect(text.contains('Remédio B'), isFalse, reason: 'o conteúdo inteiro fica cifrado');
    final back = await decodeBackup(text, password: 'senha-forte-1');
    expect(back.receipts.single.medicineId, 4);
    expect(back.receipts.single.bytes, _jpeg);
  });

  test('arquivo com receita pede senha para ser lido', () async {
    final text = await encodeBackup(
      _snap(),
      _now,
      password: 'senha-forte-1',
      receipts: [ReceiptPayload(medicineId: 4, kind: ReceiptKind.jpeg, bytes: _jpeg)],
    );
    await expectLater(decodeBackup(text), throwsA(isA<PasswordRequired>()));
    await expectLater(decodeBackup(text, password: 'senha-errada-9'), throwsA(isA<BackupFailure>()));
  });

  test('receita cujo conteúdo não é do tipo declarado é recusada', () async {
    final text = await encodeBackup(
      _snap(),
      _now,
      password: 'senha-forte-1',
      receipts: [ReceiptPayload(medicineId: 4, kind: ReceiptKind.pdf, bytes: _jpeg)],
    );
    await expectLater(decodeBackup(text, password: 'senha-forte-1'), throwsA(isA<BackupFailure>()));
  });

  test('categoria que não existe na lista é recusada como arquivo danificado', () async {
    final text = await encodeBackup(_snap(category: 'Inventada', custom: const []), _now, password: 'senha-forte-1');
    await expectLater(decodeBackup(text, password: 'senha-forte-1'), throwsA(isA<BackupFailure>()));
  });
}
