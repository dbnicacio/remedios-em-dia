// TDD: a receita só entra no cofre depois de conferida e reduzida; a anterior é apagada.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/ports.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';
import 'package:remedios_em_dia/domain/usecases/receipt_usecases.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
final _pdf = Uint8List.fromList('%PDF-1.7 texto'.codeUnits);

class _Vault implements ReceiptVault {
  final saved = <String, Uint8List>{};
  final deleted = <String>[];
  int _n = 0;

  @override
  Future<String> save(Uint8List bytes) async {
    final name = 'f${_n++}.bin';
    saved[name] = bytes;
    return name;
  }

  @override
  Future<Uint8List> read(String file) async => saved[file]!;

  @override
  Future<void> delete(String file) async => deleted.add(file);

  @override
  Future<void> deleteAll() async {}
}

class _Reducer implements ReceiptImageReducer {
  int calls = 0;
  @override
  Future<Uint8List> reduce(Uint8List bytes) async {
    calls++;
    return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDB]); // JPEG pequeno
  }
}

class _Repo implements AppRepository {
  String? previous;
  Receipt? last;
  bool fail = false;

  @override
  Future<String?> setReceipt(int medicineId, Receipt receipt) async {
    if (fail) throw StateError('banco indisponível');
    last = receipt;
    return previous;
  }

  @override
  Object noSuchMethod(Invocation invocation) => throw UnimplementedError('${invocation.memberName}');
}

void main() {
  late _Vault vault;
  late _Reducer reducer;
  late _Repo repo;
  late AttachReceipt attach;

  setUp(() {
    vault = _Vault();
    reducer = _Reducer();
    repo = _Repo();
    attach = AttachReceipt(repository: repo, vault: vault, reducer: reducer);
  });

  test('foto é reduzida antes de ir para o cofre, e o registro vira JPEG', () async {
    await attach(7, _jpeg);
    expect(reducer.calls, 1);
    expect(vault.saved.values.single, [0xFF, 0xD8, 0xFF, 0xDB]);
    expect(repo.last!.kind, ReceiptKind.jpeg);
    expect(repo.last!.medicineId, 7);
  });

  test('PDF vai para o cofre como está, sem redução', () async {
    await attach(7, _pdf);
    expect(reducer.calls, 0);
    expect(vault.saved.values.single, _pdf);
    expect(repo.last!.kind, ReceiptKind.pdf);
  });

  test('arquivo de tipo desconhecido é recusado sem gravar nada', () async {
    expect(
      () => attach(7, Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<ReceiptRejected>()),
    );
    expect(vault.saved, isEmpty);
  });

  test('receita nova apaga o arquivo anterior', () async {
    repo.previous = 'antiga.bin';
    await attach(7, _jpeg);
    expect(vault.deleted, ['antiga.bin']);
  });

  test('se o banco falhar, o arquivo recém-gravado é apagado', () async {
    repo.fail = true;
    await expectLater(attach(7, _jpeg), throwsStateError);
    expect(vault.saved.keys, vault.deleted);
  });
}
