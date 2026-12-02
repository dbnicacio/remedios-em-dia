import 'dart:async';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/repository.dart';
import '../domain/alarm_port.dart';
import '../domain/models.dart';
import '../domain/ports.dart';
import '../domain/schedule.dart';

const _portName = 'remedios/changed';
const _actionTaken = 'taken';
const _actionSnooze = 'snooze';

/// Fora da faixa gerada pelo banco, para o reagendamento não apagar o teste.
const _testId = 2000000000;
const _previewId = 2000000001;

/// Responde a "Tomei" e "Adiar" sem abrir o app, mesmo com ele fechado.
@pragma('vm:entry-point')
Future<void> onBackgroundAction(NotificationResponse response) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  final intent = AlarmIntent.parse(response.payload);
  if (intent == null || intent.kind != 'dose') return;

  // O banco não é fechado: no Android, a conexão é compartilhada com o app.
  final repo = await Repository.open();
  final alarms = AlarmService(repo);
  final slot = intent.slot!;
  if (response.actionId == _actionTaken) {
    await repo.record(
      intent.profileId,
      slot,
      intent.medicineIds,
      DoseStatus.taken,
    );
  } else if (response.actionId == _actionSnooze) {
    await repo.snooze(
      intent.profileId,
      slot,
      DateTime.now().add(snoozeDuration),
    );
  } else {
    return;
  }
  IsolateNameServer.lookupPortByName(_portName)?.send(null);
  await alarms.silence(intent.profileId, slot);
  await alarms.sync();
}

class AlarmService implements AlarmScheduler {
  AlarmService(this._repo) {
    if (!_timeZonesReady) {
      tzdata.initializeTimeZones();
      _timeZonesReady = true;
    }
  }

  static bool _timeZonesReady = false;
  static const _device = MethodChannel('remedios/device');

  final AppRepository _repo;
  final _plugin = FlutterLocalNotificationsPlugin();
  final _opened = StreamController<AlarmIntent>.broadcast();
  final _changed = StreamController<void>.broadcast();
  Future<void> _queue = Future.value();

  @override
  Stream<AlarmIntent> get opened => _opened.stream;

  /// Avisa que uma ação da notificação alterou o banco.
  @override
  Stream<void> get changed => _changed.stream;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Prepara o app e devolve o alarme que o abriu, se houver.
  @override
  Future<AlarmIntent?> init() async {
    final port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_portName);
    IsolateNameServer.registerPortWithName(port.sendPort, _portName);
    port.listen((_) => _changed.add(null));

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_pill'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final intent = AlarmIntent.parse(response.payload);
        if (intent != null) _opened.add(intent);
      },
      onDidReceiveBackgroundNotificationResponse: onBackgroundAction,
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return null;
    return AlarmIntent.parse(launch!.notificationResponse?.payload);
  }

  @override
  Future<AlarmPermissions> permissions() async => AlarmPermissions(
    notifications: await _android?.areNotificationsEnabled() ?? false,
    exact: await _android?.canScheduleExactNotifications() ?? false,
    fullScreen: await _device.invokeMethod<bool>('canUseFullScreen') ?? false,
  );

  @override
  Future<void> requestNotifications() async {
    final granted = await _android?.requestNotificationsPermission() ?? false;
    // Depois de uma recusa, o Android pode não mostrar mais o pedido.
    if (!granted) await _plugin.openAppNotificationSettings();
  }

  @override
  Future<void> requestExact() async => _android?.requestExactAlarmsPermission();

  @override
  Future<void> requestFullScreen() async =>
      _android?.requestFullScreenIntentPermission();

  /// Fecha a tela do alarme. Devolve true se o celular estava bloqueado.
  @override
  Future<bool> finishAlarmScreen() async =>
      await _device.invokeMethod<bool>('alarmFinished') ?? false;

  /// Iguala os alarmes do Android ao plano, alterando só as diferenças.
  @override
  Future<void> sync() => _enqueue(() async {
    final snap = await _repo.load();
    final plan = planAlarms(snap, DateTime.now());
    final ids = await _repo.alarmIds(plan.map((a) => a.key));
    final wanted = {for (final a in plan) ids[a.key]!: a};
    final pending = {
      for (final p in await _plugin.pendingNotificationRequests())
        if (p.id != _testId) p.id: p,
    };
    final now = DateTime.now();
    for (final MapEntry(key: id, value: request) in pending.entries) {
      if (wanted.containsKey(id)) continue;
      // Já tocou: deixa a notificação onde está, até a pessoa responder.
      if (alarmAlreadyRang(request.payload ?? '', now)) continue;
      await _plugin.cancel(id: id);
    }
    for (final MapEntry(key: id, value: alarm) in wanted.entries) {
      final current = pending[id];
      final same =
          current != null &&
          current.title == alarm.title &&
          current.body == alarm.body &&
          current.payload == alarm.payload;
      // O horário pode ter passado enquanto os anteriores eram agendados.
      if (!same && alarm.at.isAfter(DateTime.now())) {
        await _schedule(id, alarm, snap.settings);
      }
    }
    await _repo.pruneAlarmIds(DateTime.now());
  });

  /// Para o som da dose. Também cancela as repetições, então quem chama deve
  /// executar [sync] em seguida.
  @override
  Future<void> silence(int profileId, DateTime slot) => _cancelKeys([
    for (var stage = 0; stage < doseStages; stage++)
      doseAlarmKey(profileId, slot, stage),
  ]);

  @override
  Future<void> clearBuyReminder(int medicineId) => _cancelKeys([
    for (var n = 0; n < buyDays; n++) buyAlarmKey(medicineId, n),
  ]);

  /// Usado depois de excluir dados. Quem chama deve executar [sync] em seguida.
  @override
  Future<void> clearAll() => _enqueue(_plugin.cancelAll);

  @override
  Future<void> cancelTest() => _plugin.cancel(id: _testId);

  @override
  Future<void> scheduleTest() async {
    final settings = (await _repo.load()).settings;
    await _schedule(
      _testId,
      PlannedAlarm(
        key: 'test',
        kind: AlarmKind.ring,
        at: DateTime.now().add(const Duration(seconds: 10)),
        title: 'Teste de alarme',
        body: 'É assim que o aviso aparece na hora do remédio.',
        payload: jsonEncode({'k': 'test'}),
        timeout: const Duration(minutes: 1),
      ),
      settings,
    );
  }

  Future<void> _cancelKeys(List<String> keys) => _enqueue(() async {
    final ids = await _repo.alarmIds(keys);
    for (final id in ids.values) {
      await _plugin.cancel(id: id);
    }
  });

  Future<void> _enqueue(Future<void> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.catchError((Object _) {});
    return result;
  }

  Future<void> _schedule(int id, PlannedAlarm alarm, AppSettings settings) => _plugin.zonedSchedule(
    id: id,
    title: alarm.title,
    body: alarm.body,
    payload: alarm.payload,
    // O instante é absoluto, então UTC não muda o horário local do alarme.
    scheduledDate: tz.TZDateTime.from(alarm.at, tz.UTC),
    notificationDetails: NotificationDetails(android: _details(alarm, settings)),
    androidScheduleMode: alarm.kind == AlarmKind.ring
        ? AndroidScheduleMode.alarmClock
        : AndroidScheduleMode.exactAllowWhileIdle,
  );

  /// Os canais fixam som e importância na primeira criação, por isso cada
  /// combinação de formato e som tem o seu.
  static String _channel(AppSettings s) => 'dose_${s.format.name}_${s.sound.name}_v1';

  static String? _rawSound(AlarmSound sound) => switch (sound) {
    AlarmSound.bell => 'alarm_bell',
    AlarmSound.beep => 'alarm_beep',
    AlarmSound.melody => 'alarm_melody',
    AlarmSound.vibrate => null,
  };

  AndroidNotificationDetails _ringDetails(
    Duration? timeout,
    StyleInformation style,
    List<AndroidNotificationAction> actions,
    AppSettings s,
  ) {
    final raw = _rawSound(s.sound);
    final loop = s.format != AlarmFormat.simple;
    return AndroidNotificationDetails(
      _channel(s),
      'Alarme de remédio (${s.format.name}, ${s.sound.name})',
      channelDescription: 'Toca na hora de cada dose',
      icon: 'ic_stat_pill',
      color: const Color(0xFF43269B),
      importance: s.format == AlarmFormat.simple ? Importance.high : Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      // Privada: na tela de bloqueio aparece só "notificação oculta", sem nome de remédio.
      visibility: NotificationVisibility.private,
      // Só o formato de tela cheia ocupa a tela com o celular bloqueado.
      fullScreenIntent: s.format == AlarmFormat.full,
      autoCancel: false,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: raw != null,
      sound: raw == null ? null : RawResourceAndroidNotificationSound(raw),
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 700, 500, 700, 500]),
      // FLAG_INSISTENT: repete o som até alguém responder. No formato simples, toca uma vez.
      additionalFlags: loop ? Int32List.fromList([4]) : null,
      timeoutAfter: timeout?.inMilliseconds,
      styleInformation: style,
      actions: actions,
    );
  }

  /// Toca o som escolhido uma vez, para a pessoa ouvir antes de salvar.
  @override
  Future<void> previewSound(AppSettings s) async {
    await _plugin.show(
      id: _previewId,
      title: 'Prévia do alarme',
      body: 'Assim o alarme toca na hora do remédio.',
      notificationDetails: NotificationDetails(
        android: _ringDetails(const Duration(seconds: 4), BigTextStyleInformation(''), const [], s),
      ),
    );
  }

  @override
  Future<void> stopPreview() => _plugin.cancel(id: _previewId);

  AndroidNotificationDetails _details(PlannedAlarm alarm, AppSettings settings) {
    final style = BigTextStyleInformation(alarm.body);
    const color = Color(0xFF43269B);
    final isTest = alarm.key == 'test';
    final actions = isTest
        ? const <AndroidNotificationAction>[]
        : const [
            AndroidNotificationAction(_actionTaken, 'Tomei'),
            AndroidNotificationAction(_actionSnooze, 'Adiar 10 min'),
          ];
    return switch (alarm.kind) {
      AlarmKind.ring => _ringDetails(alarm.timeout, style, actions, settings),
      AlarmKind.missed => AndroidNotificationDetails(
        'dose_missed_v1',
        'Dose sem registro',
        channelDescription: 'Aviso silencioso depois das repetições do alarme',
        icon: 'ic_stat_pill',
        color: color,
        importance: Importance.low,
        priority: Priority.low,
        visibility: NotificationVisibility.public,
        autoCancel: false,
        styleInformation: style,
        actions: actions,
      ),
      AlarmKind.buy || AlarmKind.reopen => AndroidNotificationDetails(
        'reminders_v1',
        'Compras e avisos do app',
        channelDescription: 'Lembra de comprar e de renovar os alarmes',
        icon: 'ic_stat_pill',
        color: color,
        importance: Importance.high,
        priority: Priority.high,
        visibility: NotificationVisibility.private,
        styleInformation: style,
      ),
    };
  }
}
