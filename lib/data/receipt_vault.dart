import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

import '../domain/backup_result.dart';
import '../domain/ports.dart';

/// Guarda a chave de cifragem das receitas. No Android, a implementação usa o
/// armazenamento seguro (Keystore), fora do alcance do resto do app.
abstract interface class ReceiptKeyStore {
  Future<Uint8List?> read();
  Future<void> write(Uint8List key);
  Future<void> clear();
}

/// Cofre das receitas: cada uma vira um arquivo cifrado com AES-256-GCM.
///
/// Formato do arquivo: nonce (12 bytes) | texto cifrado | tag (16 bytes).
/// O nome do arquivo entra como dado autenticado: um arquivo copiado para
/// outro nome não é aceito.
class EncryptedReceiptVault implements ReceiptVault {
  EncryptedReceiptVault({
    required this.directory,
    required this.keys,
    Random? random,
  }) : _random = random ?? Random.secure();

  /// Pasta privada do app. Não fica na galeria nem nas cópias de segurança.
  final Future<Directory> Function() directory;
  final ReceiptKeyStore keys;
  final Random _random;

  static final _cipher = AesGcm.with256bits();
  static final _name = RegExp(r'^[0-9a-f]{32}\.bin$');
  static const _nonceLength = 12;
  static const _tagLength = 16;

  @override
  Future<String> save(Uint8List bytes) async {
    final name = '${_hex(16)}.bin';
    final nonce = _bytes(_nonceLength);
    final box = await _cipher.encrypt(
      bytes,
      secretKey: await _key(),
      nonce: nonce,
      aad: utf8.encode(name),
    );
    final file = await _file(name);
    await file.writeAsBytes([...nonce, ...box.cipherText, ...box.mac.bytes], flush: true);
    return name;
  }

  @override
  Future<Uint8List> read(String name) async {
    final file = await _file(name);
    final data = await file.readAsBytes();
    if (data.length < _nonceLength + _tagLength) throw const FormatException('receita truncada');
    final box = SecretBox(
      data.sublist(_nonceLength, data.length - _tagLength),
      nonce: data.sublist(0, _nonceLength),
      mac: Mac(data.sublist(data.length - _tagLength)),
    );
    try {
      final clear = await _cipher.decrypt(box, secretKey: await _key(), aad: utf8.encode(name));
      return Uint8List.fromList(clear);
    } on SecretBoxAuthenticationError {
      throw const BackupFailure('Não foi possível abrir esta receita. O arquivo pode estar danificado.');
    }
  }

  @override
  Future<void> delete(String name) async {
    final file = await _file(name);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> deleteAll() async {
    final dir = await directory();
    if (await dir.exists()) await dir.delete(recursive: true);
    await keys.clear();
  }

  /// Só nomes gerados pelo próprio cofre. Impede caminhos como "../algo".
  Future<File> _file(String name) async {
    if (!_name.hasMatch(name)) throw const FormatException('nome de receita inválido');
    final dir = await directory();
    if (!await dir.exists()) await dir.create(recursive: true);
    return File(p.join(dir.path, name));
  }

  Future<SecretKey> _key() async {
    var raw = await keys.read();
    if (raw == null) {
      raw = _bytes(32);
      await keys.write(raw);
    }
    return SecretKey(raw);
  }

  Uint8List _bytes(int n) => Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  String _hex(int n) => _bytes(n).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
