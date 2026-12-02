import 'package:flutter/material.dart';

import '../domain/format.dart';
import '../domain/models.dart';
import '../domain/schedule.dart';
import '../domain/treatment.dart';
import '../state/app_store.dart';
import 'theme.dart';
import 'widgets.dart';

typedef _Item = ({Medicine medicine, Profile profile, StockForecast forecast});

class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final items = <_Item>[
      for (final m in store.data.medicines)
        if (m.trackStock && !isEnded(m, store.data.versions[m.id] ?? const [], store.now))
          if (store.data.profile(m.profileId) case final profile?)
            (
              medicine: m,
              profile: profile,
              forecast: forecastFor(store.data, m, store.now),
            ),
    ];
    final far = DateTime(9999);
    items.sort(
      (a, b) =>
          (a.forecast.runsOutAt ?? far).compareTo(b.forecast.runsOutAt ?? far),
    );
    final untracked = [
      for (final m in store.data.medicines)
        if (!m.trackStock && !isEnded(m, store.data.versions[m.id] ?? const [], store.now))
          if (store.data.profile(m.profileId) case final profile?)
            (medicine: m, profile: profile),
    ];
    final buy = items.where((i) => i.forecast.shouldBuy).toList();
    final ok = items.where((i) => !i.forecast.shouldBuy).toList();

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 12),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleLarge),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Compras')),
      body: PageList(
        children: [
          if (items.isEmpty && untracked.isEmpty)
            const EmptyState(
              title: 'Nenhum remédio cadastrado',
              message:
                  'Depois de cadastrar um remédio, você pode pedir para ser '
                  'avisado antes de ele acabar.',
            ),
          if (buy.isNotEmpty) heading('Comprar agora'),
          for (final item in buy) _StockView(item: item),
          if (untracked.isNotEmpty) ...[
            heading('Sem aviso de compra'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Estes remédios não avisam quando estão acabando. Para ligar o '
                'aviso, basta dizer quantos vêm na caixa e quantos você tem.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            for (final u in untracked)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Sheet(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.medicine.fullName, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      PersonLabel(u.profile),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          showDragHandle: true,
                          builder: (_) => _StockAlertSheet(medicine: u.medicine),
                        ),
                        child: const Text('Ativar aviso de compra'),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (ok.isNotEmpty) heading('Com estoque'),
          for (final item in ok) _StockView(item: item),
        ],
      ),
    );
  }
}

class _StockView extends StatelessWidget {
  const _StockView({required this.item});
  final _Item item;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final (medicine: m, :profile, forecast: f) = item;
    final days = f.daysLeft;
    final status = store.isPaused(m)
        ? 'Alarmes pausados, sem previsão'
        : f.runsOutAt == null
        ? 'Dá para todas as doses previstas'
        : f.balance == 0
        ? 'Acabou'
        : days! <= 0
        ? 'Não cobre todas as doses de hoje'
        : days == 1
        ? 'Acaba amanhã'
        : 'Acaba em $days dias, em ${formatDayMonth(f.runsOutAt!)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Sheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.fullName, style: theme.textTheme.titleMedium),
            const SizedBox(height: 2),
            PersonLabel(profile),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (f.shouldBuy) ...[
                  Icon(Icons.shopping_bag, size: 22, color: c.tertiary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    status,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: f.shouldBuy ? c.tertiary : c.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              f.balance >= 200 || f.balance == 0
                  ? 'Restam ${formatDose(f.balance, m.unit)}'
                  : 'Resta ${formatDose(f.balance, m.unit)}',
              style: theme.textTheme.bodyMedium,
            ),
            if (_showsBlister(m, f)) ...[
              const SizedBox(height: 12),
              _Blister(
                medicine: m,
                balance: f.balance,
                color: personColor(context, profile.color),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (f.shouldBuy)
                  FilledButton(
                    onPressed: () => _editStock(context, m, purchase: true),
                    child: const Text('Registrar compra'),
                  )
                else
                  OutlinedButton(
                    onPressed: () => _editStock(context, m, purchase: true),
                    child: const Text('Registrar compra'),
                  ),
                TextButton(
                  onPressed: () => _editStock(context, m, purchase: false),
                  child: const Text('Ajustar total'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// A cartela só aparece quando cada alvéolo equivale a uma unidade real.
  static bool _showsBlister(Medicine m, StockForecast f) =>
      (m.unit == DoseUnit.tablet || m.unit == DoseUnit.capsule) &&
      m.packSize % 100 == 0 &&
      m.packSize > 0 &&
      m.packSize <= 6000 &&
      f.balance <= m.packSize;
}

class _Blister extends StatelessWidget {
  const _Blister({
    required this.medicine,
    required this.balance,
    required this.color,
  });
  final Medicine medicine;
  final Centi balance;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final total = medicine.packSize ~/ 100;
    final left = (balance / 100).ceil();
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          const gap = 6.0;
          final size = ((box.maxWidth - gap * 9) / 10).clamp(12.0, 26.0);
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < total; i++)
                if (i < total - left)
                  Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: c.outlineVariant, width: 1.5),
                    ),
                  )
                else
                  Pocket(unit: medicine.unit, color: color, size: size),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _editStock(
  BuildContext context,
  Medicine m, {
  required bool purchase,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _StockSheet(medicine: m, purchase: purchase),
);

class _StockSheet extends StatefulWidget {
  const _StockSheet({required this.medicine, required this.purchase});
  final Medicine medicine;
  final bool purchase;

  @override
  State<_StockSheet> createState() => _StockSheetState();
}

class _StockSheetState extends State<_StockSheet> {
  late final TextEditingController _amount;
  late final TextEditingController _size;
  String? _amountError;
  String? _sizeError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.medicine;
    final balance = StoreScope.read(context).data.stock[m.id] ?? 0;
    _amount = TextEditingController(
      text: widget.purchase ? '1' : formatNumber(balance < 0 ? 0 : balance),
    );
    _size = TextEditingController(
      text: m.packSize > 0 ? formatNumber(m.packSize) : '',
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _size.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final m = widget.medicine;
    final amount = parseCenti(_amount.text);
    final size = parseCenti(_size.text);
    const message = 'Digite um número maior que zero.';
    setState(() {
      _amountError = widget.purchase
          ? (amount == null || amount == 0 ? message : null)
          : (amount == null ? 'Digite zero ou um número maior.' : null);
      _sizeError = widget.purchase && (size == null || size == 0)
          ? message
          : null;
    });
    if (_amountError != null || _sizeError != null) return;

    final store = StoreScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    final total = widget.purchase ? amount! * size! ~/ 100 : amount!;
    final saved = await guard(
      context,
      () => widget.purchase
          ? store.addPurchase(m.id, total)
          : store.setStock(m.id, total),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.purchase
              ? 'Compra registrada: ${formatDose(total, m.unit)}'
              : 'Total ajustado para ${formatDose(total, m.unit)}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final m = widget.medicine;
    const keyboard = TextInputType.numberWithOptions(decimal: true);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.purchase ? 'Registrar compra' : 'Ajustar total',
            style: theme.textTheme.titleLarge,
          ),
          Text(m.fullName, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 20),
          TextField(
            controller: _amount,
            keyboardType: keyboard,
            decoration: InputDecoration(
              labelText: !widget.purchase
                  ? 'Quantidade que você tem agora'
                  : m.unit.isBottle
                  ? 'Quantos frascos comprou'
                  : 'Quantas caixas comprou',
              suffixText: widget.purchase ? m.unit.packs : m.unit.plural,
              errorText: _amountError,
            ),
          ),
          if (widget.purchase) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _size,
              keyboardType: keyboard,
              decoration: InputDecoration(
                labelText: 'Quantidade em cada ${m.unit.pack}',
                suffixText: m.unit.plural,
                errorText: _sizeError,
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(widget.purchase ? 'Registrar compra' : 'Ajustar total'),
          ),
        ],
      ),
    );
  }
}

/// Liga o aviso de compra de um remédio já cadastrado.
class _StockAlertSheet extends StatefulWidget {
  const _StockAlertSheet({required this.medicine});
  final Medicine medicine;

  @override
  State<_StockAlertSheet> createState() => _StockAlertSheetState();
}

class _StockAlertSheetState extends State<_StockAlertSheet> {
  final _size = TextEditingController();
  final _packs = TextEditingController(text: '1');
  final _lead = TextEditingController(text: '5');
  String? _sizeError;
  String? _packsError;
  String? _leadError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_size, _packs, _lead]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _size.dispose();
    _packs.dispose();
    _lead.dispose();
    super.dispose();
  }

  Centi? get _total {
    final size = parseCenti(_size.text);
    final packs = parseCenti(_packs.text);
    return size == null || packs == null || size == 0 || packs == 0 ? null : size * packs ~/ 100;
  }

  Future<void> _save() async {
    final size = parseCenti(_size.text);
    final lead = int.tryParse(_lead.text.trim());
    const positive = 'Digite um número maior que zero.';
    setState(() {
      _sizeError = size == null || size == 0 ? positive : null;
      final packs = parseCenti(_packs.text);
      _packsError = packs == null || packs == 0 ? positive : null;
      _leadError = lead == null || lead < 1 || lead > 60 ? 'Digite um número inteiro de 1 a 60.' : null;
    });
    if (_sizeError != null || _packsError != null || _leadError != null) return;

    final store = StoreScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final m = widget.medicine;
    setState(() => _saving = true);
    final saved = await guard(
      context,
      () => store.updateMedicine(
        m.withStockAlert(packSize: size!, leadDays: lead!),
        setStock: _total,
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('Aviso de compra ligado para ${m.name}')));
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final theme = Theme.of(context);
    final m = widget.medicine;
    const keyboard = TextInputType.numberWithOptions(decimal: true);
    final total = _total;
    final lead = int.tryParse(_lead.text.trim());
    String? preview;
    if (total != null && lead != null && lead >= 1) {
      final f = forecast(store.data.versions[m.id] ?? const [], {
        for (final r in store.data.records)
          if (r.medicineId == m.id) slotKey(r.scheduledAt),
      }, total, lead, store.now);
      preview = f.runsOutAt == null
          ? 'Dá para todas as doses previstas.'
          : f.shouldBuy
          ? 'Acaba em ${formatDayMonth(f.runsOutAt!)}. Já é hora de comprar mais.'
          : 'Acaba em ${formatDayMonth(f.runsOutAt!)}. O aviso chega em '
                '${formatDayMonth(f.remindOn!)}, às 9h.';
    }
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Aviso de compra', style: theme.textTheme.titleLarge),
          Text(m.fullName, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 20),
          TextField(
            controller: _size,
            keyboardType: keyboard,
            decoration: InputDecoration(
              labelText: 'Quantidade em cada ${m.unit.pack}',
              suffixText: m.unit.plural,
              errorText: _sizeError,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _packs,
            keyboardType: keyboard,
            decoration: InputDecoration(
              labelText: m.unit.isBottle ? 'Quantos frascos você tem' : 'Quantas caixas você tem',
              helperText: 'Se uma já está aberta, ajuste o total depois, em Compras.',
              errorText: _packsError,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _lead,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Avisar com antecedência de',
              suffixText: 'dias',
              errorText: _leadError,
            ),
          ),
          if (preview != null) ...[
            const SizedBox(height: 16),
            Text(preview, style: theme.textTheme.titleMedium),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Ativar aviso'),
          ),
        ],
      ),
    );
  }
}
