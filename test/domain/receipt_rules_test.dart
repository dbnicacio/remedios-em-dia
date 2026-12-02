// TDD: a receita é conferida pelo conteúdo (não pela extensão) e reduzida sem perder a leitura.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:remedios_em_dia/domain/receipt_rules.dart';

void main() {
  group('tipo do arquivo', () {
    test('reconhece JPEG, PNG e PDF pelos primeiros bytes', () {
      expect(detectReceiptKind(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0])), ReceiptKind.jpeg);
      expect(detectReceiptKind(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A])), ReceiptKind.png);
      expect(detectReceiptKind(Uint8List.fromList('%PDF-1.7\n'.codeUnits)), ReceiptKind.pdf);
    });

    test('arquivo com extensão de foto mas conteúdo de outra coisa é recusado', () {
      expect(detectReceiptKind(Uint8List.fromList('MZ\x90\x00'.codeUnits)), isNull);
      expect(detectReceiptKind(Uint8List(0)), isNull);
    });
  });

  group('tamanho', () {
    test('arquivo acima do limite é recusado antes de ser processado', () {
      final big = Uint8List(maxReceiptInputBytes + 1)..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(receiptProblem(big), ReceiptProblem.tooLarge);
    });

    test('arquivo pequeno de tipo aceito passa', () {
      final ok = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      expect(receiptProblem(ok), isNull);
    });

    test('tipo não suportado tem problema próprio', () {
      expect(receiptProblem(Uint8List.fromList([1, 2, 3])), ReceiptProblem.unsupported);
    });
  });

  group('redução da foto', () {
    test('foto menor que o limite mantém o tamanho', () {
      expect(scaledSize(1200, 900), (1200, 900));
    });

    test('lado maior passa a ter no máximo 2000 px, mantendo a proporção', () {
      expect(scaledSize(4000, 3000), (2000, 1500));
      expect(scaledSize(3000, 4000), (1500, 2000));
    });
  });
}
