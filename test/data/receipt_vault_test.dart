// TDD: receita fica cifrada no disco, não pode ser trocada de nome e some por completo ao apagar tudo.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/data/receipt_vault.dart';

class _MemoryKeys implements ReceiptKeyStore {
  Uint8List? key;
  @override
  Future<Uint8List?> read() async => key;
  @override
  Future<void> write(Uint8List k) async => key = k;
  @override
  Future<void> clear() async => key = null;
}

void main() {
  late Directory dir;
  late _MemoryKeys keys;
  late EncryptedReceiptVault vault;
  final secret = Uint8List.fromList('Losartana 50 mg - Dra. Lia'.codeUnits);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre-teste');
    keys = _MemoryKeys();
    vault = EncryptedReceiptVault(directory: () async => Directory('${dir.path}/receitas'), keys: keys);
  });
  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('o que sai do cofre é igual ao que entrou', () async {
    final name = await vault.save(secret);
    expect(await vault.read(name), secret);
  });

  test('o arquivo no disco não mostra o texto da receita', () async {
    final name = await vault.save(secret);
    final onDisk = await File('${dir.path}/receitas/$name').readAsBytes();
    expect(String.fromCharCodes(onDisk).contains('Losartana'), isFalse);
  });

  test('arquivo alterado no disco não abre', () async {
    final name = await vault.save(secret);
    final file = File('${dir.path}/receitas/$name');
    final data = await file.readAsBytes();
    data[data.length - 1] ^= 0x01;
    await file.writeAsBytes(data);
    await expectLater(vault.read(name), throwsA(anything));
  });

  test('arquivo copiado para outro nome não abre (o nome faz parte da cifra)', () async {
    final name = await vault.save(secret);
    const other = 'ffffffffffffffffffffffffffffffff.bin';
    await File('${dir.path}/receitas/$name').copy('${dir.path}/receitas/$other');
    await expectLater(vault.read(other), throwsA(anything));
  });

  test('nome fora do padrão do cofre é recusado (sem sair da pasta)', () async {
    await expectLater(vault.read('../segredo.bin'), throwsFormatException);
    await expectLater(vault.delete('/etc/passwd'), throwsFormatException);
  });

  test('apagar tudo remove os arquivos e a chave', () async {
    final name = await vault.save(secret);
    await vault.deleteAll();
    expect(await File('${dir.path}/receitas/$name').exists(), isFalse);
    expect(keys.key, isNull);
  });

  test('a chave é criada uma vez e reaproveitada', () async {
    await vault.save(secret);
    final first = keys.key;
    await vault.save(secret);
    expect(keys.key, first);
  });
}
