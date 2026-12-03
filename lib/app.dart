import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'domain/models.dart';
import 'domain/treatment.dart';
import 'state/app_store.dart';
import 'ui/alarm_screen.dart';
import 'ui/medicines_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/shopping_screen.dart';
import 'ui/theme.dart';
import 'ui/today_screen.dart';
import 'ui/welcome_screen.dart';
import 'domain/alarm_port.dart';

class RemediosApp extends StatefulWidget {
  const RemediosApp({super.key, required this.store, this.launch});
  final AppStore store;
  final AlarmIntent? launch;

  @override
  State<RemediosApp> createState() => _RemediosAppState();
}

class _RemediosAppState extends State<RemediosApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _tab = ValueNotifier(0);
  StreamSubscription<AlarmIntent>? _opened;
  Route<void>? _alarmRoute;
  ThemeMode _mode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _opened = widget.store.alarms.opened.listen(_open);
    _mode = _modeOf(widget.store.data.settings.theme);
    _hadPeople = widget.store.data.profiles.isNotEmpty;
    widget.store.addListener(_onStore);
    final launch = widget.launch;
    if (launch != null && !_isAlarm(launch)) _selectTab(launch);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    _opened?.cancel();
    _tab.dispose();
    super.dispose();
  }

  bool _hadPeople = false;

  void _onStore() {
    // Sem ninguém cadastrado, o app volta ao começo: as telas abertas por cima
    // esconderiam a tela de boas-vindas.
    final hasPeople = widget.store.data.profiles.isNotEmpty;
    if (_hadPeople && !hasPeople) {
      _navigator.currentState?.popUntil((r) => r.isFirst);
      _tab.value = 0;
    }
    _hadPeople = hasPeople;
    final mode = _modeOf(widget.store.data.settings.theme);
    if (mode != _mode) setState(() => _mode = mode);
  }

  static ThemeMode _modeOf(AppTheme t) => switch (t) {
    AppTheme.system => ThemeMode.system,
    AppTheme.light => ThemeMode.light,
    AppTheme.dark => ThemeMode.dark,
  };

  bool _isAlarm(AlarmIntent i) => i.kind == 'dose' || i.kind == 'test';

  void _selectTab(AlarmIntent i) => _tab.value = i.kind == 'buy' ? 2 : 0;

  Route<void> _buildAlarm(AlarmIntent intent) {
    final route = PageRouteBuilder<void>(
      // Sem transição: a tela anterior não pode aparecer sobre o bloqueio.
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => AlarmScreen(intent: intent),
    );
    _alarmRoute = route;
    route.popped.whenComplete(() {
      if (_alarmRoute == route) _alarmRoute = null;
    });
    return route;
  }

  void _open(AlarmIntent intent) {
    final nav = _navigator.currentState;
    if (nav == null) return;
    if (!_isAlarm(intent)) {
      nav.popUntil((r) => r.isFirst);
      _selectTab(intent);
      return;
    }
    // Uma repetição substitui a tela do alarme em vez de abrir outra.
    final previous = _alarmRoute;
    nav.push(_buildAlarm(intent));
    if (previous != null && previous.isActive) nav.removeRoute(previous);
  }

  @override
  Widget build(BuildContext context) => StoreScope(
    store: widget.store,
    child: MaterialApp(
      title: 'Remédios em Dia',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: _mode,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Horários sempre em 24 horas, como no resto do app.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute<void>(builder: (_) => _Home(tab: _tab)),
        if (widget.launch case final launch? when _isAlarm(launch))
          _buildAlarm(launch),
      ],
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => _Home(tab: _tab)),
    ),
  );
}

class _Home extends StatelessWidget {
  const _Home({required this.tab});
  final ValueNotifier<int> tab;

  static const _icons = [
    (Icons.today_outlined, Icons.today, 'Hoje'),
    (Icons.medication_outlined, Icons.medication, 'Remédios'),
    (Icons.shopping_bag_outlined, Icons.shopping_bag, 'Compras'),
    (Icons.settings_outlined, Icons.settings, 'Ajustes'),
  ];

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    if (store.data.profiles.isEmpty) return const WelcomeScreen();
    final toBuy = medicinesNeedingPurchase(store.data, store.now).length;

    final warn = alarmNeedsAttention(store.permissions);

    Widget icon(int index, IconData data) => index == 2 && toBuy > 0
        ? Badge(label: Text('$toBuy'), child: Icon(data))
        : index == 3 && warn
        ? Badge(child: Icon(data, semanticLabel: 'Falta uma permissão do alarme'))
        : Icon(data);

    return ValueListenableBuilder(
      valueListenable: tab,
      builder: (context, index, _) {
        final body = IndexedStack(
          index: index,
          children: const [
            TodayScreen(),
            MedicinesScreen(),
            ShoppingScreen(),
            SettingsScreen(),
          ],
        );
        final wide = MediaQuery.sizeOf(context).width >= 600;
        return PopScope(
          canPop: index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) tab.value = 0;
          },
          child: Scaffold(
            body: wide
                ? Row(
                    children: [
                      SafeArea(
                        right: false,
                        child: LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: box.maxHeight,
                              ),
                              child: IntrinsicHeight(
                                child: NavigationRail(
                                  selectedIndex: index,
                                  onDestinationSelected: (i) => tab.value = i,
                                  labelType: NavigationRailLabelType.all,
                                  destinations: [
                                    for (final (i, d) in _icons.indexed)
                                      NavigationRailDestination(
                                        icon: icon(i, d.$1),
                                        selectedIcon: icon(i, d.$2),
                                        label: Text(d.$3),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: body),
                    ],
                  )
                : body,
            bottomNavigationBar: wide
                ? null
                : NavigationBar(
                    selectedIndex: index,
                    onDestinationSelected: (i) => tab.value = i,
                    destinations: [
                      for (final (i, d) in _icons.indexed)
                        NavigationDestination(
                          icon: icon(i, d.$1),
                          selectedIcon: icon(i, d.$2),
                          label: d.$3,
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
