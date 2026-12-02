import 'dart:typed_data';

/// Regras da receita anexada. Tudo aqui é independente de plataforma: o
/// processamento de imagem e a criptografia ficam na camada de dados.

enum ReceiptKind { jpeg, png, pdf }

enum ReceiptProblem { unsupported, tooLarge }

/// Receita anexada: foto ou PDF de até 20 MB antes de ser reduzida.
const maxReceiptInputBytes = 20 * 1024 * 1024;

/// Limite do arquivo guardado (depois da redução). PDF não é reduzido.
const maxReceiptStoredBytes = 15 * 1024 * 1024;

/// Maior lado da foto guardada. Com 2000 px, texto de receita continua legível.
const receiptMaxSide = 2000;

/// Qualidade do JPEG guardado. Abaixo disso, letras pequenas começam a borrar.
const receiptJpegQuality = 85;

/// Tipo pelo conteúdo, não pela extensão do nome.
ReceiptKind? detectReceiptKind(Uint8List bytes) {
  if (bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
    return ReceiptKind.jpeg;
  }
  if (bytes.length >= 4 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
    return ReceiptKind.png;
  }
  if (bytes.length >= 5 && String.fromCharCodes(bytes.sublist(0, 5)) == '%PDF-') {
    return ReceiptKind.pdf;
  }
  return null;
}

/// Motivo pelo qual o arquivo não pode ser anexado, ou nulo se pode.
ReceiptProblem? receiptProblem(Uint8List bytes) {
  if (bytes.length > maxReceiptInputBytes) return ReceiptProblem.tooLarge;
  if (detectReceiptKind(bytes) == null) return ReceiptProblem.unsupported;
  return null;
}

String receiptMessage(ReceiptProblem p) => switch (p) {
  ReceiptProblem.unsupported => 'Escolha uma foto (JPEG ou PNG) ou um arquivo PDF.',
  ReceiptProblem.tooLarge => 'O arquivo passa de 20 MB. Tire outra foto ou escolha um arquivo menor.',
};

/// Tamanho depois da redução: mantém a proporção e limita o maior lado.
(int, int) scaledSize(int width, int height, {int maxSide = receiptMaxSide}) {
  final longest = width > height ? width : height;
  if (longest <= maxSide) return (width, height);
  final scale = maxSide / longest;
  return ((width * scale).round(), (height * scale).round());
}

/// O que o banco guarda sobre a receita. O conteúdo fica num arquivo cifrado
/// à parte, identificado por [file] (um nome aleatório, sem dados da pessoa).
class Receipt {
  const Receipt({
    required this.medicineId,
    required this.file,
    required this.kind,
    required this.bytes,
  });

  final int medicineId;
  final String file;
  final ReceiptKind kind;

  /// Tamanho do arquivo guardado, para mostrar no aviso de exportação.
  final int bytes;
}

/// Conteúdo da receita, usado só na exportação e na importação.
class ReceiptPayload {
  const ReceiptPayload({
    required this.medicineId,
    required this.kind,
    required this.bytes,
  });

  final int medicineId;
  final ReceiptKind kind;
  final Uint8List bytes;
}

/// Tamanho que aparece no aviso antes de exportar, em texto curto.
String receiptSizeLabel(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',')} MB';
}
