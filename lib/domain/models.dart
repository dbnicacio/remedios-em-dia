import 'receipt_rules.dart';

/// Quantidades são inteiros em centésimos (50 = 0,5) para que a soma do
/// estoque nunca acumule erro de ponto flutuante.
typedef Centi = int;

enum DoseUnit {
  tablet('comprimido', 'comprimidos'),
  capsule('cápsula', 'cápsulas'),
  ml('ml', 'ml'),
  drop('gota', 'gotas'),
  puff('jato', 'jatos'),
  application('aplicação', 'aplicações'),
  sachet('sachê', 'sachês');

  const DoseUnit(this.singular, this.plural);
  final String singular;
  final String plural;

  bool get isBottle => this == ml || this == drop || this == puff;
  String get pack => isBottle ? 'frasco' : 'caixa';
  String get packs => isBottle ? 'frascos' : 'caixas';
}

enum RepeatKind { daily, weekdays, interval }

/// Como o alarme aparece. Igual ao protótipo.
enum AlarmFormat { full, loud, simple }

/// Som do alarme. [vibrate] não toca nada, só vibra.
enum AlarmSound { bell, beep, melody, vibrate }

enum AppTheme { system, light, dark }

class AppSettings {
  const AppSettings({
    this.format = AlarmFormat.full,
    this.sound = AlarmSound.bell,
    this.theme = AppTheme.system,
  });

  final AlarmFormat format;
  final AlarmSound sound;
  final AppTheme theme;

  AppSettings copyWith({AlarmFormat? format, AlarmSound? sound, AppTheme? theme}) =>
      AppSettings(
        format: format ?? this.format,
        sound: sound ?? this.sound,
        theme: theme ?? this.theme,
      );
}

enum DoseStatus { taken, skipped }

/// Quem toma o remédio. O tipo é escolhido no cadastro e não muda.
enum ProfileKind { person, pet }

class Profile {
  const Profile({
    required this.id,
    required this.name,
    required this.color,
    this.kind = ProfileKind.person,
  });
  final ProfileKind kind;
  final int id;
  final String name;

  /// Posição na paleta de perfis, não um valor de cor.
  final int color;
}

class Medicine {
  const Medicine({
    this.id = 0,
    required this.profileId,
    required this.name,
    this.strength = '',
    this.unit = DoseUnit.tablet,
    this.notes = '',
    this.doctor = '',
    this.purpose = '',
    this.trackStock = true,
    this.packSize = 0,
    this.leadDays = 5,
    this.category = '',
    this.archived = false,
  });

  final int id;
  final int profileId;
  final String name;
  final String strength;
  final DoseUnit unit;
  final String notes;

  /// Quem receitou e para quê. Opcionais, mostrados só na lista de remédios.
  final String doctor;
  final String purpose;
  final bool trackStock;
  final Centi packSize;
  final int leadDays;

  /// Tipo do remédio (Antibiótico, Antidepressivo...). Vazio quando não há.
  final String category;

  /// Encerrado à mão. O término por data é calculado a partir dos horários.
  final bool archived;

  String get fullName => strength.isEmpty ? name : '$name $strength';

  /// Cópia com alguns campos trocados. Mantém o que não foi informado.
  Medicine copyWith({
    int? id,
    int? profileId,
    String? name,
    String? strength,
    DoseUnit? unit,
    String? notes,
    String? doctor,
    String? purpose,
    bool? trackStock,
    Centi? packSize,
    int? leadDays,
    String? category,
    bool? archived,
  }) => Medicine(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    name: name ?? this.name,
    strength: strength ?? this.strength,
    unit: unit ?? this.unit,
    notes: notes ?? this.notes,
    doctor: doctor ?? this.doctor,
    purpose: purpose ?? this.purpose,
    trackStock: trackStock ?? this.trackStock,
    packSize: packSize ?? this.packSize,
    leadDays: leadDays ?? this.leadDays,
    category: category ?? this.category,
    archived: archived ?? this.archived,
  );

  /// O mesmo remédio, agora com aviso de compra.
  Medicine withStockAlert({required Centi packSize, required int leadDays}) =>
      copyWith(trackStock: true, packSize: packSize, leadDays: leadDays);
}

/// Os horários são versionados: uma edição cria uma versão nova e nunca
/// reescreve doses passadas.
class ScheduleVersion {
  const ScheduleVersion({
    this.medicineId = 0,
    required this.effectiveFrom,
    required this.times,
    this.kind = RepeatKind.daily,
    this.weekdays = const {},
    this.everyDays = 1,
    required this.startDate,
    this.endDate,
    required this.dose,
    this.paused = false,
  });

  final int medicineId;
  final DateTime effectiveFrom;

  /// Minutos desde a meia-noite, em ordem crescente.
  final List<int> times;
  final RepeatKind kind;

  /// 1 = segunda ... 7 = domingo (igual a [DateTime.weekday]).
  final Set<int> weekdays;
  final int everyDays;
  final DateTime startDate;

  /// Último dia do tratamento, inclusive.
  final DateTime? endDate;
  final Centi dose;
  final bool paused;

  ScheduleVersion copyWith({DateTime? effectiveFrom, bool? paused}) =>
      ScheduleVersion(
        medicineId: medicineId,
        effectiveFrom: effectiveFrom ?? this.effectiveFrom,
        times: times,
        kind: kind,
        weekdays: weekdays,
        everyDays: everyDays,
        startDate: startDate,
        endDate: endDate,
        dose: dose,
        paused: paused ?? this.paused,
      );

  bool sameRuleAs(ScheduleVersion o) =>
      times.join(',') == o.times.join(',') &&
      kind == o.kind &&
      (kind != RepeatKind.weekdays ||
          (weekdays.length == o.weekdays.length &&
              weekdays.containsAll(o.weekdays))) &&
      (kind != RepeatKind.interval || everyDays == o.everyDays) &&
      startDate == o.startDate &&
      endDate == o.endDate &&
      dose == o.dose;
}

class DoseRecord {
  const DoseRecord({
    required this.medicineId,
    required this.scheduledAt,
    required this.status,
    required this.dose,
    required this.recordedAt,
  });
  final int medicineId;
  final DateTime scheduledAt;
  final DoseStatus status;
  final Centi dose;
  final DateTime recordedAt;
}

class Snooze {
  const Snooze(this.profileId, this.slot, this.until);
  final int profileId;
  final DateTime slot;
  final DateTime until;
}

/// Uma dose prevista, com o registro quando ele já existe.
class DoseEntry {
  const DoseEntry({
    required this.medicine,
    required this.at,
    required this.dose,
    this.record,
  });
  final Medicine medicine;
  final DateTime at;
  final Centi dose;
  final DoseRecord? record;

  bool get pending => record == null;
}

/// Doses da mesma pessoa no mesmo horário: elas tocam em um único alarme.
class DoseGroup {
  const DoseGroup(this.profile, this.at, this.entries);
  final Profile profile;
  final DateTime at;
  final List<DoseEntry> entries;

  List<DoseEntry> get pending => entries.where((e) => e.pending).toList();
}

/// Fotografia dos dados, usada tanto pela tela quanto pelo alarme em segundo
/// plano.
class Snapshot {
  const Snapshot({
    this.profiles = const [],
    this.medicines = const [],
    this.versions = const {},
    this.records = const [],
    this.stock = const {},
    this.snoozes = const [],
    this.settings = const AppSettings(),
    this.categories = const [],
    this.receipts = const {},
  });

  final List<Profile> profiles;
  final List<Medicine> medicines;

  /// Categorias criadas pela pessoa. As comuns ficam em [commonCategories].
  final List<String> categories;

  /// Receita de cada remédio, por ID do remédio.
  final Map<int, Receipt> receipts;

  /// Por remédio, em ordem crescente de [ScheduleVersion.effectiveFrom].
  final Map<int, List<ScheduleVersion>> versions;
  final List<DoseRecord> records;
  final Map<int, Centi> stock;
  final List<Snooze> snoozes;
  final AppSettings settings;

  Profile? profile(int id) {
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return null;
  }

  Medicine? medicine(int id) {
    for (final m in medicines) {
      if (m.id == id) return m;
    }
    return null;
  }
}
