import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image/image.dart' as img;

import '../domain/ports.dart';
import '../domain/receipt_rules.dart';
import 'receipt_vault.dart';
import '../domain/usecases/receipt_usecases.dart';

/// Chave da receita no armazenamento seguro do Android.
class SecureReceiptKeyStore implements ReceiptKeyStore {
  const SecureReceiptKeyStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _name = 'receipt-key-v1';

  @override
  Future<Uint8List?> read() async {
    final value = await _storage.read(key: _name);
    return value == null ? null : base64Decode(value);
  }

  @override
  Future<void> write(Uint8List key) => _storage.write(key: _name, value: base64Encode(key));

  @override
  Future<void> clear() => _storage.delete(key: _name);
}

/// Reduz a foto: gira pela orientação do celular, limita o maior lado e
/// regrava como JPEG. A regravação também apaga os metadados (localização,
/// modelo do aparelho, data exata).
class PhotoReceiptReducer implements ReceiptImageReducer {
  const PhotoReceiptReducer();

  @override
  Future<Uint8List> reduce(Uint8List bytes) => Isolate.run(() => _reduce(bytes));
}

/// Acima disso, a foto é recusada antes de ocupar memória demais.
const _maxPixels = 60000000;

Uint8List _reduce(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const ReceiptRejected('Não foi possível ler esta foto. Tire outra ou escolha outro arquivo.');
  }
  if (decoded.width * decoded.height > _maxPixels) {
    throw const ReceiptRejected('A foto tem resolução alta demais. Tire outra com menos zoom.');
  }

  // A orientação precisa ser aplicada antes de apagar os metadados, senão a receita sai de lado.
  final upright = img.bakeOrientation(decoded);
  final (w, h) = scaledSize(upright.width, upright.height);
  final resized = w == upright.width && h == upright.height
      ? upright
      : img.copyResize(upright, width: w, height: h, interpolation: img.Interpolation.average);

  // Canvas novo: sem metadados, e com fundo branco no lugar de transparência.
  final clean = img.Image(
    width: w,
    height: h,
    numChannels: 3,
    backgroundColor: img.ColorRgb8(255, 255, 255),
  );
  img.compositeImage(clean, resized);
  return Uint8List.fromList(img.encodeJpg(clean, quality: receiptJpegQuality));
}
