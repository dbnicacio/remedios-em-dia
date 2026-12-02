import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../domain/receipt_rules.dart';
import 'widgets.dart';

/// Pasta temporária para abrir PDFs no app de PDF do celular. Fica dentro do
/// app (não é pública) e é limpa a cada abertura do app.
Future<Directory> _openedDir() async =>
    Directory(p.join(await getDatabasesPath(), 'abertos'));

/// Apaga os PDFs descriptografados que sobraram de uma sessão anterior.
Future<void> clearOpenedReceipts() async {
  final dir = await _openedDir();
  if (await dir.exists()) await dir.delete(recursive: true);
}

/// Escolhe uma receita pela câmera ou pelos arquivos. Devolve nulo se a pessoa
/// desistiu ou se o arquivo foi recusado (nesse caso, mostra o motivo).
Future<Uint8List?> pickReceipt(BuildContext context, {required bool fromCamera}) async {
  final String? path;
  if (fromCamera) {
    final photo = await ImagePicker().pickImage(source: ImageSource.camera);
    path = photo?.path;
  } else {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    path = files.isEmpty ? null : files.single.path;
  }
  if (path == null || !context.mounted) return null;

  final file = File(path);
  try {
    if (await file.length() > maxReceiptInputBytes) {
      if (context.mounted) showMessage(context, receiptMessage(ReceiptProblem.tooLarge));
      return null;
    }
    final bytes = await file.readAsBytes();
    final problem = receiptProblem(bytes);
    if (problem != null) {
      if (context.mounted) showMessage(context, receiptMessage(problem));
      return null;
    }
    return bytes;
  } finally {
    // A foto da câmera fica num arquivo temporário do próprio app. Ele não deve sobrar.
    if (fromCamera && await file.exists()) await file.delete();
  }
}

/// Mostra a receita: foto com zoom, ou PDF aberto no app de PDF.
class ReceiptViewer extends StatelessWidget {
  const ReceiptViewer({
    super.key,
    required this.title,
    required this.kind,
    required this.load,
  });

  final String title;
  final ReceiptKind kind;
  final Future<Uint8List> Function() load;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: FutureBuilder<Uint8List>(
      future: load(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final bytes = snap.data;
        if (bytes == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Não foi possível abrir esta receita.', textAlign: TextAlign.center),
            ),
          );
        }
        if (kind == ReceiptKind.pdf) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'A receita é um PDF. Ele abre no app de PDF do celular.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => _openPdf(context, bytes),
                    child: const Text('Abrir PDF'),
                  ),
                ],
              ),
            ),
          );
        }
        return InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true)),
        );
      },
    ),
  );
}

Future<void> _openPdf(BuildContext context, Uint8List bytes) async {
  final dir = await _openedDir();
  await dir.create(recursive: true);
  final file = File(p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}.pdf'));
  await file.writeAsBytes(bytes, flush: true);
  final result = await OpenFilex.open(file.path);
  if (result.type != ResultType.done && context.mounted) {
    showMessage(context, 'Nenhum aplicativo de PDF conseguiu abrir a receita.');
  }
}
