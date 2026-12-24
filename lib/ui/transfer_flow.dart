import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../domain/backup_result.dart';
import '../domain/format.dart';
import '../domain/wording.dart';
import '../domain/receipt_rules.dart';
import '../domain/usecases/backup_usecases.dart';
import '../state/app_store.dart';
import 'widgets.dart';

/// Tamanho mínimo da senha do arquivo. Igual ao protótipo.
const minBackupPassword = 8;

/// Uma cópia real tem poucos KB; o limite evita carregar um arquivo gigante na memória.
const maxBackupBytes = 20 * 1024 * 1024;

/// Exporta os dados. A pessoa escolhe se protege com senha antes de compartilhar.
Future<void> exportFlow(BuildContext context, AppStore store) async {
  // Receitas só saem com senha: quem levar as receitas escolhe a senha agora.
  final withReceipts = store.data.receipts.isEmpty
      ? false
      : await _chooseReceipts(context, store);
  if (withReceipts == null || !context.mounted) return;
  final protect = withReceipts ? true : await _chooseProtection(context);
  if (protect == null || !context.mounted) return;
  final password = protect ? await _newPassword(context) : null;
  if (protect && (password == null || !context.mounted)) return;

  final String text;
  try {
    text = await store.makeBackup(password: password, includeReceipts: withReceipts);
  } on BackupFailure catch (e) {
    if (context.mounted) showMessage(context, e.message);
    return;
  }
  final now = DateTime.now();
  final name = 'remedios-em-dia-${isoDay(now)}${protect ? '-com-senha' : ''}.json';
  if (!context.mounted) return;
  // O Android mostra a janela para escolher onde salvar; o app não sabe se foi salvo.
  final result = await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(utf8.encode(text), mimeType: 'application/json', name: name)],
    fileNameOverrides: [name],
    subject: 'Cópia do Remédios em Dia',
  ));
  if (context.mounted && result.status == ShareResultStatus.unavailable) {
    showMessage(context, 'Não foi possível abrir o compartilhamento neste celular. Nada foi exportado.');
  }
}

/// Importa um arquivo. Nada é substituído antes do resumo e da confirmação.
Future<void> importFlow(BuildContext context, AppStore store) async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['json'],
  );
  if (files.isEmpty || !context.mounted) return;
  final picked = files.single;
  final path = picked.path;
  if (path == null) return;
  final file = File(path);
  if (await file.length() > maxBackupBytes) {
    if (context.mounted) showMessage(context, 'O arquivo é grande demais para ser uma cópia do app. Nada foi alterado.');
    return;
  }
  final bytes = await file.readAsBytes();
  if (!context.mounted) return;

  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    showMessage(context, 'Este arquivo não é uma cópia do Remédios em Dia. Nada foi alterado.');
    return;
  }

  BackupContent content;
  try {
    content = await _read(context, store, text);
  } on BackupFailure catch (e) {
    if (context.mounted) showMessage(context, '${e.message} Nada foi alterado.');
    return;
  } on _Cancelled {
    return;
  }
  if (!context.mounted) return;

  final confirmed = await confirm(
    context,
    title: 'Substituir os dados deste celular?',
    message: _summary(content),
    action: 'Substituir dados',
    destructive: true,
  );
  if (!confirmed || !context.mounted) return;

  // Na tela de boas-vindas, a importação troca a própria tela: o aviso final
  // usa o contexto do navegador, que continua montado.
  final navigator = Navigator.of(context, rootNavigator: true);
  try {
    await store.replaceWith(content);
  } catch (_) {
    if (context.mounted) showMessage(context, 'Não foi possível salvar os dados. Nada foi alterado.');
    return;
  }
  if (navigator.mounted) await _afterImport(navigator.context, content);
}

/// Lê o arquivo e pede a senha se for preciso, até abrir ou a pessoa desistir.
Future<BackupContent> _read(BuildContext context, AppStore store, String text) async {
  String? password;
  while (true) {
    try {
      return await store.readFile(text, password: password);
    } on PasswordRequired {
      if (!context.mounted) throw const _Cancelled();
      password = await _askPassword(context);
      if (password == null) throw const _Cancelled();
    }
  }
}

class _Cancelled implements Exception {
  const _Cancelled();
}

String _summary(BackupContent c) {
  final s = c.snapshot;
  final history = s.records.length;
  final receipts = c.receipts.isEmpty
      ? ''
      : '${plural(c.receipts.length, 'receita', 'receitas')}, ';
  return 'Arquivo de ${br(c.exportedAt.substring(0, 10))}, às ${c.exportedAt.substring(11)}: '
      '${describeProfiles(s.profiles)}, '
      '${plural(s.medicines.length, 'remédio', 'remédios')}, '
      '$receipts'
      '${plural(history, 'dose registrada', 'doses registradas')}.\n\n'
      'Os dados não serão juntados: os deste celular serão trocados pelos do arquivo.';
}

/// Pergunta se as receitas vão no arquivo. Devolve nulo se a pessoa desistir.
Future<bool?> _chooseReceipts(BuildContext context, AppStore store) {
  final count = store.data.receipts.length;
  // O arquivo guarda as receitas em texto (base64), que ocupa cerca de um terço a mais.
  final size = receiptSizeLabel(receiptsBytes(store.data) * 4 ~/ 3);
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Levar as receitas juntas?'),
      content: Text(
        'Você tem ${plural(count, 'receita anexada', 'receitas anexadas')}. '
        'Levá-las deixa o arquivo com cerca de $size a mais e ele passa a ter senha, '
        'porque receitas são dados de saúde.\n\n'
        'Sem as receitas, o arquivo é pequeno e as receitas continuam só neste celular.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Só os dados')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Levar as receitas')),
      ],
    ),
  );
}

String br(String isoDay) => isoDay.split('-').reversed.join('/');

/// Depois de trocar de celular, o alarme do aparelho antigo pode continuar tocando.
Future<void> _afterImport(BuildContext context, BackupContent content) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Antes da próxima dose'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Doses ${content.snapshot.profiles.hasPets ? 'registradas' : 'tomadas'} depois de '
          '${br(content.exportedAt.substring(0, 10))}, às ${content.exportedAt.substring(11)}, '
          'não estão no arquivo. Confira no celular antigo e não '
          '${content.snapshot.profiles.hasPets ? 'repita a dose' : 'tome de novo'}.',
        ),
        const SizedBox(height: 12),
        const Text('Desligue os alarmes do celular antigo, para não tocarem nos dois.'),
        const SizedBox(height: 12),
        const Text('Teste o alarme neste celular. O Android pode pedir permissão de novo.'),
      ],
    ),
    actions: [
      FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Entendi')),
    ],
  ),
);

Future<bool?> _chooseProtection(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Proteger o arquivo com senha?'),
    content: const Text(
      'Sem senha, quem tiver o arquivo consegue ler os dados. Com senha, só quem souber a senha. '
      'Se a senha for esquecida, não há como recuperar o arquivo.',
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Sem senha')),
      FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Com senha')),
    ],
  ),
);

Future<String?> _newPassword(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => const _PasswordDialog(
    title: 'Crie uma senha',
    hint: 'Anote em um lugar seguro: o app não guarda a senha.',
    confirm: true,
  ),
);

Future<String?> _askPassword(BuildContext context) => showDialog<String>(
  context: context,
  builder: (_) => const _PasswordDialog(
    title: 'Este arquivo tem senha',
    hint: 'A senha criada no celular antigo.',
    confirm: false,
  ),
);

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.title, required this.hint, required this.confirm});
  final String title;
  final String hint;
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _password.text;
    if (widget.confirm && value.length < minBackupPassword) {
      setState(() => _error = 'Use pelo menos $minBackupPassword caracteres.');
      return;
    }
    if (widget.confirm && value != _again.text) {
      setState(() => _error = 'As senhas não são iguais.');
      return;
    }
    if (value.isEmpty) {
      setState(() => _error = 'Digite a senha.');
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.hint),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: 'Senha', errorText: _error),
          onSubmitted: (_) => _submit(),
        ),
        if (widget.confirm) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _again,
            obscureText: !_show,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Repita a senha'),
            onSubmitted: (_) => _submit(),
          ),
        ],
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar senha'),
          value: _show,
          onChanged: (v) => setState(() => _show = v ?? false),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: _submit, child: const Text('Continuar')),
    ],
  );
}
