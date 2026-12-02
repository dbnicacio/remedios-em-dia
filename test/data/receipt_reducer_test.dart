// TDD: a foto reduzida continua legível, vira JPEG e não carrega metadados.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:remedios_em_dia/data/receipt_stores.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';

void main() {
  const reducer = PhotoReceiptReducer();

  test('foto grande vira JPEG com maior lado de 2000 px, mantendo a proporção', () async {
    final big = img.Image(width: 4000, height: 3000, numChannels: 3);
    final png = Uint8List.fromList(img.encodePng(big));

    final out = await reducer.reduce(png);

    expect(detectReceiptKind(out), ReceiptKind.jpeg);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 2000);
    expect(decoded.height, 1500);
  });

  test('foto pequena não é ampliada', () async {
    final small = img.Image(width: 800, height: 600, numChannels: 3);
    final out = await reducer.reduce(Uint8List.fromList(img.encodeJpg(small)));
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 800);
    expect(decoded.height, 600);
  });

  test('metadados (como a localização da foto) não sobrevivem à redução', () async {
    final photo = img.Image(width: 1000, height: 800, numChannels: 3)
      ..exif.imageIfd.make = 'Modelo secreto';
    final original = Uint8List.fromList(img.encodeJpg(photo, quality: 95));
    expect(String.fromCharCodes(original).contains('Modelo secreto'), isTrue);

    final out = await reducer.reduce(original);

    expect(String.fromCharCodes(out).contains('Modelo secreto'), isFalse);
  });

  test('arquivo que não é imagem é recusado com mensagem para a pessoa', () async {
    await expectLater(
      reducer.reduce(Uint8List.fromList([1, 2, 3, 4, 5])),
      throwsA(anything),
    );
  });
}
