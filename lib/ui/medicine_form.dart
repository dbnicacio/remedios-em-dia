import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/medicine_summary.dart';
import '../domain/models.dart';
import '../domain/receipt_rules.dart';
import '../domain/schedule.dart';
import '../domain/usecases/treatment_usecases.dart';
import '../state/app_store.dart';
import 'category_screens.dart';
import 'receipt_block.dart';
import 'receipt_io.dart';
import 'widgets.dart';

/// Abre o cadastro. Com [medicine], edita. Com [template], cadastra um tratamento
/// novo copiado de um encerrado (sem a receita antiga).
Future<void> openMedicineForm(
  BuildContext context, {
  Medicine? medicine,
  ReuseTemplate? template,
}) => Navigator.of(context).push(
  MaterialPageRoute(builder: (_) => MedicineForm(medicine: medicine, template: template)),
);

/// Cuidado mostrado para antibióticos. Não repete em todo cadastro.
const _antibioticNote =
    'Tome até o fim do tratamento, nos horários certos, mesmo se melhorar antes. '
    'Qualquer problema, fale com o médico.';

class MedicineForm extends StatefulWidget {
  const MedicineForm({super.key, this.medicine, this.template});
  final Medicine? medicine;
  final ReuseTemplate? template;

  @override
  State<MedicineForm> createState() => _MedicineFormState();
}

class _MedicineFormState extends State<MedicineForm> {
  final _form = GlobalKey<FormState>();
  final _scheduleKey = GlobalKey();
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _dose = TextEditingController(text: '1');
  final _every = TextEditingController(text: '2');
  final _packSize = TextEditingController();
  final _packs = TextEditingController(text: '1');
  final _lead = TextEditingController(text: '5');
  final _notes = TextEditingController();
  final _doctor = TextEditingController();
  final _purpose = TextEditingController();

  late int _profileId;
  late DateTime _start;
  DateTime? _end;
  DoseUnit _unit = DoseUnit.tablet;
  RepeatKind _kind = RepeatKind.daily;
  Set<int> _weekdays = {};
  List<int> _times = [];
  bool _trackStock = false;
  bool _openSchedule = false;
  bool _openStock = false;
  bool _openDetails = false;
  bool _fromTomorrow = true;
  ScheduleVersion? _original;

  /// Categoria escolhida. Vazio quando não há.
  String _category = '';

  /// Receita escolhida agora, guardada só quando a pessoa salvar.
  Uint8List? _newReceipt;

  /// A receita existente deve ser removida ao salvar.
  bool _dropReceipt = false;

  bool _dirty = false;
  bool _saving = false;
  bool _submitted = false;

  bool get _editing => widget.medicine != null;

  /// A quantidade inicial é pedida ao cadastrar ou ao ligar o controle.
  bool get _asksStock =>
      _trackStock && (!_editing || !widget.medicine!.trackStock);

  List<TextEditingController> get _controllers => [
    _name, _strength, _dose, _every, _packSize, _packs, _lead, _notes, _doctor, _purpose, //
  ];

  @override
  void initState() {
    super.initState();
    final store = StoreScope.read(context);
    final m = widget.medicine;
    _start = dateOnly(store.now);
    _profileId =
        m?.profileId ??
        widget.template?.medicine.profileId ??
        store.data.profiles.first.id;
    if (m != null) {
      _name.text = m.name;
      _strength.text = m.strength;
      _notes.text = m.notes;
      _category = m.category;
    _doctor.text = m.doctor;
    _purpose.text = m.purpose;
      _unit = m.unit;
      _trackStock = m.trackStock;
      _lead.text = '${m.leadDays}';
      if (m.packSize > 0) _packSize.text = formatNumber(m.packSize);
      final v = store.data.versions[m.id]?.lastOrNull;
      if (v != null) {
        _original = v;
        _times = [...v.times];
        _kind = v.kind;
        _weekdays = {...v.weekdays};
        if (v.kind == RepeatKind.interval) _every.text = '${v.everyDays}';
        _start = v.startDate;
        _end = v.endDate;
        _dose.text = formatNumber(v.dose);
      }
    }
    final template = widget.template;
    if (template != null) _fillFrom(template);
    for (final controller in _controllers) {
      controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Preenche o cadastro com um tratamento encerrado. O estoque começa vazio:
  /// a pessoa informa quantas unidades tem agora.
  void _fillFrom(ReuseTemplate t) {
    final c = t.medicine;
    final v = t.version;
    _name.text = c.name;
    _strength.text = c.strength;
    _notes.text = c.notes;
    _doctor.text = c.doctor;
    _purpose.text = c.purpose;
    _unit = c.unit;
    _category = c.category;
    _trackStock = c.trackStock;
    _lead.text = '${c.leadDays}';
    _packSize.text = c.packSize > 0 ? formatNumber(c.packSize) : '';
    _packs.text = '';
    _times = [...v.times];
    _kind = v.kind;
    _weekdays = {...v.weekdays};
    if (v.kind == RepeatKind.interval) _every.text = '${v.everyDays}';
    _start = v.startDate;
    _end = v.endDate;
    _dose.text = formatNumber(v.dose);
  }

  void _changed() => setState(() => _dirty = true);

  /// Há receita a mostrar: a já guardada (se não foi removida) ou a escolhida agora.
  bool get _hasReceipt =>
      _newReceipt != null || (!_dropReceipt && _savedReceipt != null);

  Receipt? get _savedReceipt => widget.medicine == null
      ? null
      : StoreScope.read(context).data.receipts[widget.medicine!.id];

  Future<void> _pickReceipt({required bool camera}) async {
    final bytes = await pickReceipt(context, fromCamera: camera);
    if (bytes == null || !mounted) return;
    _update(() {
      _newReceipt = bytes;
      _dropReceipt = false;
    });
  }

  void _removeReceipt() => _update(() {
    _newReceipt = null;
    _dropReceipt = _savedReceipt != null;
  });

  void _viewReceipt() {
    final pending = _newReceipt;
    final saved = _savedReceipt;
    final ReceiptViewer viewer;
    if (pending != null) {
      viewer = ReceiptViewer(
        title: 'Receita',
        kind: detectReceiptKind(pending) ?? ReceiptKind.jpeg,
        load: () async => pending,
      );
    } else {
      final store = StoreScope.read(context);
      final r = saved!;
      viewer = ReceiptViewer(
        title: 'Receita',
        kind: r.kind,
        load: () => store.receiptBytes(r),
      );
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => viewer));
  }

  void _update(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  String? get _timesError =>
      _times.isEmpty ? 'Adicione pelo menos um horário.' : null;

  String? get _weekdaysError =>
      _kind == RepeatKind.weekdays && _weekdays.isEmpty
      ? 'Escolha pelo menos um dia.'
      : null;

  String? get _endError => _end != null && _end!.isBefore(_start)
      ? 'O término precisa ser depois do início.'
      : null;

  bool get _scheduleHasError =>
      _weekdaysError != null ||
      _endError != null ||
      (_kind == RepeatKind.interval && _integer(1, 365)(_every.text) != null);

  /// O que falta no estoque, para mostrar no resumo da seção fechada.
  String? get _stockError {
    if (!_trackStock) return null;
    if (_positive(_packSize.text) != null) return 'Falta: quantas unidades vêm na ${_unit.pack}';
    if (_asksStock && _positive(_packs.text) != null) return 'Falta: quantas ${_unit.packs} você tem';
    if (_integer(1, 60)(_lead.text) != null) return 'Falta: com quantos dias de antecedência avisar';
    return null;
  }

  int get _missingCount => [
    _name.text.trim().isEmpty,
    _positive(_dose.text) != null,
    _timesError != null,
    _scheduleHasError,
    _stockError != null,
  ].where((e) => e).length;

  static String? _positive(String? text) {
    final value = parseCenti(text ?? '');
    return value == null || value == 0
        ? 'Digite um número maior que zero.'
        : null;
  }

  static String? Function(String?) _integer(int min, int max) => (text) {
    final value = int.tryParse((text ?? '').trim());
    return value == null || value < min || value > max
        ? 'Digite um número inteiro de $min a $max.'
        : null;
  };

  /// Nulo enquanto faltar algum dado do horário.
  ScheduleVersion? _draft(DateTime effectiveFrom) {
    final dose = parseCenti(_dose.text);
    final every = _kind == RepeatKind.interval
        ? int.tryParse(_every.text.trim())
        : 1;
    if (dose == null || dose == 0 || every == null || every < 1) return null;
    if (_timesError != null || _weekdaysError != null || _endError != null) {
      return null;
    }
    return ScheduleVersion(
      effectiveFrom: effectiveFrom,
      times: _times,
      kind: _kind,
      weekdays: _kind == RepeatKind.weekdays ? _weekdays : const {},
      everyDays: every,
      startDate: _start,
      endDate: _end,
      dose: dose,
      paused: _original?.paused ?? false,
    );
  }

  Centi? get _initialStock {
    final size = parseCenti(_packSize.text);
    final packs = parseCenti(_packs.text);
    return size == null || packs == null ? null : size * packs ~/ 100;
  }

  bool _scheduleChanged(ScheduleVersion? draft) =>
      _editing &&
      draft != null &&
      (_original == null || !draft.sameRuleAs(_original!));

  DateTime _effectiveFrom(DateTime now) => !_editing
      ? floorMinute(now)
      : _fromTomorrow
      ? addDays(dateOnly(now), 1)
      : nextMinute(now);

  Future<void> _save() async {
    setState(() => _submitted = true);
    final valid = _form.currentState!.validate();
    final draft = _draft(_effectiveFrom(DateTime.now()));
    if (!valid || draft == null) {
      // Seção fechada com erro abre sozinha, para o erro não ficar escondido.
      setState(() {
        _openSchedule |= _scheduleHasError;
        _openStock |= _stockError != null;
      });
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final target = !valid ? _firstInvalid() : _scheduleKey.currentContext;
      if (target != null && target.mounted) {
        await Scrollable.ensureVisible(
          target,
          alignment: .15,
          duration: motion(context),
        );
      }
      return;
    }
    final store = StoreScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final medicine = Medicine(
      id: widget.medicine?.id ?? 0,
      profileId: _profileId,
      name: _name.text.trim(),
      strength: _strength.text.trim(),
      unit: _unit,
      notes: _notes.text.trim(),
      doctor: _doctor.text.trim(),
      purpose: _purpose.text.trim(),
      trackStock: _trackStock,
      packSize: parseCenti(_packSize.text) ?? 0,
      leadDays: int.tryParse(_lead.text.trim()) ?? 5,
      category: _category,
      // Encerrar é feito na lista. Salvar o cadastro não reativa nem encerra.
      archived: widget.medicine?.archived ?? false,
    );
    setState(() => _saving = true);
    final saved = await guard(context, () async {
      final int id;
      if (_editing) {
        id = widget.medicine!.id;
        await store.updateMedicine(
          medicine,
          newVersion: _scheduleChanged(draft) ? draft : null,
          setStock: _asksStock ? _initialStock : null,
        );
      } else {
        id = await store.addMedicine(medicine, draft, _initialStock ?? 0);
      }
      if (_dropReceipt) await store.removeReceiptOf(id);
      final receipt = _newReceipt;
      if (receipt != null) await store.attachReceiptTo(id, receipt);
    });
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _dirty = false;
    });
    if (!saved) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('${medicine.name} salvo')));
    if (!_editing && store.permissions?.notifications == false) {
      // O pedido faz mais sentido logo depois de criar o primeiro alarme.
      await store.alarms.requestNotifications();
      await store.refresh();
    }
  }

  BuildContext? _firstInvalid() {
    BuildContext? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is FormFieldState && state.hasError) {
          found = element;
          return;
        }
      }
      element.visitChildren(visit);
    }

    _form.currentContext?.visitChildElements(visit);
    return found;
  }

  Future<void> _pickTime({int? replacing}) async {
    final initial = replacing ?? 8 * 60;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
      helpText: 'Horário da dose',
      // No mostrador de 24 horas, 8 e 20 ficam quase no mesmo ponto. Digitar
      // evita trocar a manhã pela noite.
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (picked == null) return;
    _update(() {
      _times = {
        ..._times.where((t) => t != replacing),
        picked.hour * 60 + picked.minute,
      }.toList()..sort();
    });
  }

  Future<void> _chooseEveryHours() async {
    final first = formatMinutes(_times.isEmpty ? 8 * 60 : _times.first);
    final hours = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Repetir a partir das $first', style: Theme.of(sheet).textTheme.titleLarge),
            ),
            for (final h in const [6, 8, 12])
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text('A cada $h horas'),
                subtitle: Text('${24 ~/ h} vezes ao dia'),
                onTap: () => Navigator.pop(sheet, h),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (hours != null) _everyHours(hours);
  }

  void _everyHours(int hours) {
    final first = _times.isEmpty ? 8 * 60 : _times.first;
    _update(() {
      _times = [
        for (var i = 0; i < 24 ~/ hours; i++) (first + i * hours * 60) % 1440,
      ]..sort();
    });
  }

  Future<void> _pickDate({required bool end}) async {
    final today = dateOnly(DateTime.now());
    final first = end ? _start : (_start.isBefore(today) ? _start : today);
    final current = end ? (_end ?? _start) : _start;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: addDays(today, 3650),
    );
    if (picked == null) return;
    _update(() => end ? _end = picked : _start = picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final draft = _draft(_effectiveFrom(store.now));
    const gap = SizedBox(height: 16);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleLarge),
      ),
    );
    Widget error(String? text) => text == null || !_submitted
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          );

    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _saving) return;
        final navigator = Navigator.of(context);
        final leave = await confirm(
          context,
          title: 'Descartar alterações?',
          message: 'O que você preencheu não será salvo.',
          action: 'Descartar',
          cancel: 'Continuar editando',
        );
        if (leave) navigator.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_editing ? 'Editar remédio' : 'Novo remédio'),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              12 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Salvando…' : 'Salvar remédio'),
            ),
          ),
        ),
        body: Form(
          key: _form,
          autovalidateMode: _submitted
              ? AutovalidateMode.always
              : AutovalidateMode.disabled,
          child: LayoutBuilder(
            builder: (context, box) {
              final side = box.maxWidth > 672 ? (box.maxWidth - 640) / 2 : 16.0;
              final missing = _missingCount;
              final stockError = _submitted ? _stockError : null;
              final scheduleError = _submitted && _scheduleHasError;
              final m = widget.medicine;
              // Campos de seções fechadas continuam montados para a validação alcançá-los.
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(side, 8, side, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_submitted && missing > 0) ...[
                      Semantics(
                        liveRegion: true,
                        child: Sheet(
                          color: theme.colorScheme.errorContainer,
                          child: Text(
                            missing == 1
                                ? 'Falta 1 informação. Ela está marcada em vermelho.'
                                : 'Faltam $missing informações. Elas estão marcadas em vermelho.',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                      gap,
                    ],
                    if (widget.template case final template?) ...[
                      Sheet(
                        color: theme.colorScheme.primaryContainer,
                        child: Text(
                          'Copiado de ${template.sourceName}. Confira dose e horários '
                          'com a receita nova antes de salvar.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      gap,
                    ],
                    if (store.data.profiles.length > 1) ...[
                      Text('Para quem?', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final p in store.data.profiles)
                            ChoiceChip(
                              label: Text(p.name),
                              selected: p.id == _profileId,
                              onSelected: (_) =>
                                  _update(() => _profileId = p.id),
                            ),
                        ],
                      ),
                      gap,
                    ],
                    TextFormField(
                      controller: _name,
                      maxLength: 60,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Nome do remédio',
                        counterText: '',
                      ),
                      validator: (text) => (text ?? '').trim().isEmpty
                          ? 'Digite o nome do remédio.'
                          : null,
                    ),
                    gap,
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _dose,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Quanto tomar',
                            ),
                            validator: _positive,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<DoseUnit>(
                            initialValue: _unit,
                            isExpanded: true,
                            style: theme.textTheme.bodyLarge,
                            decoration: const InputDecoration(labelText: 'Tipo'),
                            items: [
                              for (final u in DoseUnit.values)
                                DropdownMenuItem(
                                  value: u,
                                  child: Text(
                                    u.singular[0].toUpperCase() +
                                        u.singular.substring(1),
                                  ),
                                ),
                            ],
                            onChanged: (u) => _update(() => _unit = u!),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                      child: Text(
                        _unit == DoseUnit.tablet
                            ? 'De cada vez. Para meio comprimido, digite 0,5'
                            : 'Quanto tomar de cada vez.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    KeyedSubtree(
                      key: _scheduleKey,
                      child: heading('Horários do alarme'),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final t in _times)
                          InputChip(
                            label: Text(formatMinutes(t)),
                            labelStyle: theme.textTheme.titleMedium,
                            tooltip: 'Alterar ${formatMinutes(t)}',
                            onPressed: () => _pickTime(replacing: t),
                            deleteButtonTooltipMessage:
                                'Remover ${formatMinutes(t)}',
                            onDeleted: () =>
                                _update(() => _times = [..._times]..remove(t)),
                          ),
                        OutlinedButton.icon(
                          onPressed: _pickTime,
                          icon: const Icon(Icons.add),
                          label: const Text('Adicionar horário'),
                        ),
                      ],
                    ),
                    error(_timesError),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: _chooseEveryHours,
                        child: const Text('Repetir a cada 6, 8 ou 12 horas'),
                      ),
                    ),
                    if (_scheduleChanged(draft)) _changeChoice(draft!, theme),
                    heading('Mais opções'),
                    Transform.translate(
                      offset: const Offset(0, -8),
                      child: Text(
                        'Opcional. Já vem preenchido com o mais comum.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FoldSection(
                      title: 'Dias e duração',
                      summary: scheduleError
                          ? 'Falta corrigir os dias ou as datas'
                          : scheduleSummary(
                              kind: _kind,
                              weekdays: _weekdays,
                              everyDays: int.tryParse(_every.text.trim()) ?? 1,
                              start: _start,
                              end: _end,
                              today: store.now,
                            ),
                      hasError: scheduleError,
                      open: _openSchedule,
                      onToggle: () =>
                          setState(() => _openSchedule = !_openSchedule),
                      children: _scheduleFields(theme, error),
                    ),
                    const SizedBox(height: 8),
                    FoldSection(
                      title: 'Estoque e compra',
                      summary: stockError ??
                          stockSummary(
                            on: _trackStock,
                            unit: _unit,
                            packSize: parseCenti(_packSize.text),
                            leadDays: int.tryParse(_lead.text.trim()),
                            balance: m != null && m.trackStock && !_asksStock
                                ? store.data.stock[m.id]
                                : null,
                          ),
                      hasError: stockError != null,
                      open: _openStock,
                      onToggle: () => setState(() => _openStock = !_openStock),
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Avisar quando precisar comprar'),
                          subtitle: const Text(
                            'O estoque diminui a cada dose marcada como tomada.',
                          ),
                          value: _trackStock,
                          onChanged: (on) => _update(() => _trackStock = on),
                        ),
                        if (_trackStock)
                          ..._stockFields(draft, theme, store.now),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FoldSection(
                      title: 'Detalhes',
                      summary: detailsSummary(
                        category: _category,
                        strength: _strength.text,
                        purpose: _purpose.text,
                        doctor: _doctor.text,
                        notes: _notes.text,
                        hasReceipt: _hasReceipt,
                      ),
                      open: _openDetails,
                      onToggle: () =>
                          setState(() => _openDetails = !_openDetails),
                      children: [
                        Text('Categoria (opcional)', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () async {
                            final picked = await pickCategory(context, current: _category);
                            if (picked != null && mounted) {
                              _update(() => _category = picked);
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            alignment: Alignment.centerLeft,
                            minimumSize: const Size.fromHeight(56),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _category.isEmpty ? 'Sem categoria' : _category,
                                  style: theme.textTheme.bodyLarge,
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                        if (_category == 'Antibiótico') ...[
                          const SizedBox(height: 12),
                          Sheet(
                            color: theme.colorScheme.tertiaryContainer,
                            child: Text(
                              _antibioticNote,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onTertiaryContainer,
                              ),
                            ),
                          ),
                        ],
                        gap,
                        TextFormField(
                          controller: _strength,
                          maxLength: 30,
                          decoration: const InputDecoration(
                            labelText: 'Concentração',
                            helperText: 'Como está na embalagem. Exemplo: 50 mg',
                            counterText: '',
                          ),
                        ),
                        gap,
                        TextFormField(
                          controller: _purpose,
                          maxLength: 80,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Para que serve',
                            helperText: 'Exemplo: pressão alta',
                            counterText: '',
                          ),
                        ),
                        gap,
                        TextFormField(
                          controller: _doctor,
                          maxLength: 60,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Médico que receitou',
                            counterText: '',
                          ),
                        ),
                        gap,
                        TextFormField(
                          controller: _notes,
                          maxLength: 200,
                          minLines: 2,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Instruções',
                            helperText:
                                'Aparecem no alarme. Exemplo: tomar depois do '
                                'almoço',
                          ),
                        ),
                        gap,
                        ReceiptSection(
                          hasReceipt: _hasReceipt,
                          saved: _newReceipt == null && _savedReceipt != null && !_dropReceipt,
                          onView: _viewReceipt,
                          onPick: ({required camera}) => _pickReceipt(camera: camera),
                          onRemove: _removeReceipt,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _scheduleFields(ThemeData theme, Widget Function(String?) error) {
    const gap = SizedBox(height: 16);
    return [
      Text('Dias', style: theme.textTheme.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (kind, label) in const [
            (RepeatKind.daily, 'Todos os dias'),
            (RepeatKind.weekdays, 'Dias da semana'),
            (RepeatKind.interval, 'Intervalo'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _kind == kind,
              onSelected: (_) => _update(() => _kind = kind),
            ),
        ],
      ),
      if (_kind == RepeatKind.weekdays) ...[
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(
                  weekdayShort[d - 1],
                  semanticsLabel: weekdayNames[d - 1],
                ),
                selected: _weekdays.contains(d),
                onSelected: (on) => _update(
                  () => on ? _weekdays.add(d) : _weekdays.remove(d),
                ),
              ),
          ],
        ),
        error(_weekdaysError),
      ],
      if (_kind == RepeatKind.interval) ...[
        gap,
        TextFormField(
          controller: _every,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Tomar a cada',
            suffixText: 'dias',
            helperText:
                'Contando da data de início. Digite 2 para dia sim, dia não.',
          ),
          validator: _integer(1, 365),
        ),
      ],
      gap,
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => _pickDate(end: false),
            icon: const Icon(Icons.event),
            label: Text('Início: ${formatDate(_start)}'),
          ),
          OutlinedButton.icon(
            onPressed: () => _pickDate(end: true),
            icon: const Icon(Icons.event_available),
            label: Text(
              _end == null ? 'Uso contínuo' : 'Término: ${formatDate(_end!)}',
            ),
          ),
          if (_end != null)
            TextButton(
              onPressed: () => _update(() => _end = null),
              child: const Text('Remover término'),
            ),
        ],
      ),
      error(_endError),
    ];
  }

  Widget _changeChoice(ScheduleVersion draft, ThemeData theme) {
    final next = slotsFor(
      [draft],
      draft.effectiveFrom,
      addDays(draft.effectiveFrom, 400),
    ).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Sheet(
        color: theme.colorScheme.tertiaryContainer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Quando a mudança começa a valer?',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: const Text('Amanhã'),
                  selected: _fromTomorrow,
                  onSelected: (_) => _update(() => _fromTomorrow = true),
                ),
                ChoiceChip(
                  label: const Text('Agora'),
                  selected: !_fromTomorrow,
                  onSelected: (_) => _update(() => _fromTomorrow = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              [
                if (_fromTomorrow)
                  'As doses de hoje não mudam.'
                else
                  'Confira se a próxima dose não repete uma que já foi tomada '
                      'hoje.',
                if (next != null)
                  'Primeira dose com a mudança: ${formatDayMonth(next.at)}, '
                      'às ${formatTime(next.at)}.',
              ].join(' '),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onTertiaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _stockFields(
    ScheduleVersion? draft,
    ThemeData theme,
    DateTime now,
  ) {
    const gap = SizedBox(height: 16);
    final stock = _initialStock;
    final lead = int.tryParse(_lead.text.trim());
    String? preview;
    if (_asksStock && stock != null && stock > 0) {
      preview = 'Total: ${formatDose(stock, _unit)}.';
      if (draft != null && lead != null) {
        final f = forecast([draft], const {}, stock, lead, now);
        preview += f.runsOutAt == null
            ? ' Dá para todas as doses previstas.'
            : f.shouldBuy
            ? ' Acaba em ${formatDayMonth(f.runsOutAt!)}. Já é hora de '
                  'comprar mais.'
            : ' Acaba em ${formatDayMonth(f.runsOutAt!)}. O aviso chega em '
                  '${formatDayMonth(f.remindOn!)}.';
      }
    }
    return [
      const SizedBox(height: 8),
      TextFormField(
        controller: _packSize,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Quantidade em cada ${_unit.pack}',
          suffixText: _unit.plural,
          helperText: _unit == DoseUnit.drop
              ? 'Em gotas. Veja na bula quantas gotas há em 1 ml.'
              : null,
        ),
        validator: _positive,
      ),
      if (_asksStock) ...[
        gap,
        TextFormField(
          controller: _packs,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: _unit.isBottle
                ? 'Quantos frascos você tem'
                : 'Quantas caixas você tem',
            helperText:
                'Se já começou a usar, salve e ajuste o total em Compras.',
          ),
          validator: _positive,
        ),
      ],
      gap,
      TextFormField(
        controller: _lead,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          labelText: 'Avisar com antecedência de',
          suffixText: 'dias',
          helperText: 'O lembrete chega às 9h e se repete a cada dia.',
        ),
        validator: _integer(1, 60),
      ),
      if (preview != null)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(preview, style: theme.textTheme.titleMedium),
        ),
    ];
  }
}

/// Seção que abre e fecha, com um resumo do que está escolhido. O conteúdo fechado
/// continua montado, para a validação do formulário alcançar os campos.
class FoldSection extends StatelessWidget {
  const FoldSection({
    super.key,
    required this.title,
    required this.summary,
    required this.open,
    required this.onToggle,
    required this.children,
    this.hasError = false,
  });

  final String title;
  final String summary;
  final bool open;
  final bool hasError;
  final VoidCallback onToggle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return Sheet(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onToggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 72),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: theme.textTheme.titleMedium),
                            const SizedBox(height: 2),
                            Text(
                              summary,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: hasError ? c.error : c.onSurfaceVariant,
                                fontWeight: hasError ? FontWeight.w600 : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (hasError) ...[
                        Icon(Icons.error_outline, color: c.error),
                        const SizedBox(width: 4),
                      ],
                      AnimatedRotation(
                        turns: open ? .5 : 0,
                        duration: motion(context),
                        child: const Icon(Icons.expand_more),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: motion(context),
            alignment: Alignment.topCenter,
            child: Visibility(
              visible: open,
              maintainState: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
