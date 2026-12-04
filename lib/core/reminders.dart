import 'i18n.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'hijri.dart';
import 'place.dart';
import 'prayer_times.dart';

class Medicine {
  Medicine({required this.id, required this.name, required this.times});

  factory Medicine.fromJson(Map<String, dynamic> j) => Medicine(
    id: j['id'] as String,
    name: j['name'] as String,
    times: (j['times'] as List).cast<String>(),
  );

  final String id;
  String name;

  /// "HH:mm" (telefon saatine göre, her gün)
  List<String> times;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'times': times};
}

/// Namaz vakti ve ilaç hatırlatma ayarları (cihazda saklanır).
class ReminderSettings extends ChangeNotifier {
  ReminderSettings(this._p) {
    _load();
  }

  final SharedPreferences _p;
  static const _k = 'reminders_v1';

  /// Bildirim gelecek vakitler.
  Set<PrayerName> prayers = {
    PrayerName.imsak,
    PrayerName.ogle,
    PrayerName.ikindi,
    PrayerName.aksam,
    PrayerName.yatsi,
  };
  bool prayerOn = true;

  /// Vakitten kaç dakika önce (0 = vakit girince).
  int minutesBefore = 0;

  List<Medicine> medicines = [];

  /// Vakit bildirimi sesi: 'ezan3' (Muhsin Kara), 'ezan1', 'ezan2' ya da
  /// 'bildirim'.
  String ezanSound = 'ezan3';

  /// Kandil, bayram ve mübarek gün hatırlatmaları.
  bool holyOn = true;

  /// Ramazan'da sahur hatırlatması (imsaktan [sahurMinutes] dk önce).
  bool sahurOn = true;
  int sahurMinutes = 45;

  void _load() {
    final raw = _p.getString(_k);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      prayerOn = m['prayerOn'] as bool? ?? true;
      minutesBefore = m['minutesBefore'] as int? ?? 0;
      ezanSound = m['ezanSound'] as String? ?? 'ezan3';
      holyOn = m['holyOn'] as bool? ?? true;
      sahurOn = m['sahurOn'] as bool? ?? true;
      sahurMinutes = m['sahurMinutes'] as int? ?? 45;
      // Yeni ezan (Muhsin Kara) bir kez herkese varsayılan yapılır.
      if (m['ezanV3'] != true) ezanSound = 'ezan3';
      prayers = ((m['prayers'] as List?) ?? const [])
          .map((e) => PrayerName.values.byName(e as String))
          .toSet();
      medicines = ((m['medicines'] as List?) ?? [])
          .map((e) => Medicine.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {}
  }

  /// İzin bir kez, ilk açılışta istensin.
  bool get permissionAsked => _p.getBool('notif_asked') ?? false;
  Future<void> markPermissionAsked() => _p.setBool('notif_asked', true);

  Future<void> save() async {
    await _p.setString(
      _k,
      jsonEncode({
        'prayerOn': prayerOn,
        'minutesBefore': minutesBefore,
        'ezanSound': ezanSound,
        'ezanV3': true,
        'holyOn': holyOn,
        'sahurOn': sahurOn,
        'sahurMinutes': sahurMinutes,
        'prayers': prayers.map((e) => e.name).toList(),
        'medicines': medicines.map((e) => e.toJson()).toList(),
      }),
    );
    notifyListeners();
  }
}

/// Planlanacak tek bildirim (test edilebilir saf veri).
class PlannedNotification {
  PlannedNotification(this.id, this.atUtc, this.title, this.body, this.channel);
  final int id;
  final DateTime atUtc;
  final String title;
  final String body;
  final String channel;
}

/// Telefonların çoğu bir uygulamaya en fazla 500 bekleyen alarm izin verir
/// (Samsung'da aşılırsa planlama tamamen çöker). Pay bırakarak sınırla.
const int kMaxPlannedNotifications = 240;

/// Önümüzdeki [days] gün için bildirim listesini üretir (en yakından başlayarak
/// en fazla [kMaxPlannedNotifications] tane).
List<PlannedNotification> planNotifications({
  required ReminderSettings r,
  required Place? place,
  required DateTime nowUtc,
  DateTime? trialEndUtc,
  int days = 14,
  int hijriOffset = 0,
}) {
  final out = <PlannedNotification>[];
  // Ücretsiz deneme bitmeden bir gün önce dürüst hatırlatma.
  if (trialEndUtc != null) {
    final at = trialEndUtc.subtract(const Duration(days: 1));
    if (at.isAfter(nowUtc)) {
      out.add(
        PlannedNotification(
          9000,
          at,
          tx('Ücretsiz deneme yarın bitiyor'),
          tx(
            'Devam etmek istemezseniz Google Play > Abonelikler bölümünden iptal edebilirsiniz.',
          ),
          'ilac',
        ),
      );
    }
  }
  if (r.prayerOn && place != null) {
    final localNow = place.nowLocal(nowUtc);
    for (var d = 0; d < days; d++) {
      final date = DateTime.utc(
        localNow.year,
        localNow.month,
        localNow.day + d,
      );
      final t = PrayerTimes.calculate(
        latitude: place.lat,
        longitude: place.lng,
        date: date,
        utcOffset: place.utcOffset,
      );
      for (final p in PrayerName.values) {
        if (!r.prayers.contains(p)) continue;
        // Yerel temsil → gerçek UTC an
        final at = t[p]
            .subtract(place.utcOffset)
            .subtract(Duration(minutes: r.minutesBefore));
        if (!at.isAfter(nowUtc)) continue;
        final ram = isRamadanOn(date, offset: hijriOffset);
        final title = ram && p == PrayerName.aksam && r.minutesBefore == 0
            ? tx('İftar vakti — Allah kabul etsin')
            : p.isPrayer
            ? (r.minutesBefore == 0
                  ? tx('{0} vakti girdi', [p.labelR(ram)])
                  : tx('{0} vaktine {1} dk var', [
                      p.labelR(ram),
                      r.minutesBefore,
                    ]))
            : (r.minutesBefore == 0
                  ? tx('Güneş doğdu')
                  : tx('Güneş doğuşuna {0} dk var', [r.minutesBefore]));
        out.add(
          PlannedNotification(
            d * 10 + p.index,
            at,
            title,
            '${place.name} • ${hhmm(t[p])}',
            p == PrayerName.imsak ? 'vakit_sabah' : 'vakit',
          ),
        );
      }
    }
  }
  // Ramazan'da sahur, kandil ve bayramlar.
  if (place != null) {
    final localNow = place.nowLocal(nowUtc);
    final first = DateTime.utc(localNow.year, localNow.month, localNow.day);
    if (r.sahurOn) {
      for (var d = 0; d < days; d++) {
        final date = first.add(Duration(days: d));
        if (!isRamadanOn(date, offset: hijriOffset)) continue;
        final t = PrayerTimes.calculate(
          latitude: place.lat,
          longitude: place.lng,
          date: date,
          utcOffset: place.utcOffset,
        );
        final at = t[PrayerName.imsak]
            .subtract(place.utcOffset)
            .subtract(Duration(minutes: r.sahurMinutes));
        if (!at.isAfter(nowUtc)) continue;
        out.add(
          PlannedNotification(
            6000 + d,
            at,
            tx('Sahur vakti'),
            tx('İmsaka {0} dk var • {1}', [
              r.sahurMinutes,
              hhmm(t[PrayerName.imsak]),
            ]),
            'vakit_bildirim',
          ),
        );
      }
    }
    if (r.holyOn) {
      final holy = holyDays(
        first,
        first.add(Duration(days: days)),
        offset: hijriOffset,
      );
      for (var i = 0; i < holy.length; i++) {
        final h = holy[i];
        // Gecelerde öğleden önce, günlerde sabah haber ver.
        final at = h.date
            .add(Duration(hours: h.kind.night ? 10 : 8))
            .subtract(place.utcOffset);
        if (!at.isAfter(nowUtc)) continue;
        out.add(
          PlannedNotification(
            5000 + i,
            at,
            h.kind.todayLine,
            h.kind.greeting,
            'vakit_bildirim',
          ),
        );
      }
    }
  }
  final localNow = nowUtc.toLocal();
  for (var mi = 0; mi < r.medicines.length && mi < 20; mi++) {
    final m = r.medicines[mi];
    for (var ti = 0; ti < m.times.length && ti < 6; ti++) {
      final parts = m.times[ti].split(':');
      final h = int.parse(parts[0]), min = int.parse(parts[1]);
      for (var d = 0; d < days; d++) {
        final at = DateTime(
          localNow.year,
          localNow.month,
          localNow.day + d,
          h,
          min,
        ).toUtc();
        if (!at.isAfter(nowUtc)) continue;
        out.add(
          PlannedNotification(
            1000 + mi * 200 + ti * 30 + d,
            at,
            tx('İlaç vakti'),
            '${m.name} • ${m.times[ti]}',
            'ilac',
          ),
        );
      }
    }
  }
  out.sort((a, b) => a.atUtc.compareTo(b.atUtc));
  return out.length > kMaxPlannedNotifications
      ? out.sublist(0, kMaxPlannedNotifications)
      : out;
}

/// Android bildirimlerini planlar. Uygulama her açıldığında ve ayar
/// değiştiğinde yeniden kurulur (14 gün ileriye).
class ReminderScheduler {
  ReminderScheduler._();
  static final instance = ReminderScheduler._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Ezan seçenekleri: kanal kimliği, ad, res/raw dosyası.
  static Map<String, (String, String?)> get ezanOptions => {
    'ezan3': (tx('Ezan — Muhsin Kara'), 'ezan3'),
    'ezan1': (tx('Ezan 1'), 'ezan1'),
    'ezan2': (tx('Ezan 2'), 'ezan2'),
    'bildirim': (tx('Kısa bildirim sesi'), null),
  };

  static String vakitChannel(String sound) => 'vakit_$sound';

  /// Sabah vakti için ayrı kayıt (es-salâtü hayrun mine'n-nevm ile).
  static String? sabahRaw(String key) => key == 'ezan3' ? 'ezan3_sabah' : null;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_guide'),
      ),
    );
    final a = _android;
    for (final e in ezanOptions.entries) {
      final raw = e.value.$2;
      await a?.createNotificationChannel(
        AndroidNotificationChannel(
          vakitChannel(e.key),
          tx('Namaz vakti — {0}', [e.value.$1]),
          description: tx('Vakit girince hatırlatma'),
          importance: Importance.max,
          sound: raw == null ? null : RawResourceAndroidNotificationSound(raw),
          audioAttributesUsage: raw == null
              ? AudioAttributesUsage.notification
              : AudioAttributesUsage.alarm,
        ),
      );
    }
    for (final key in ezanOptions.keys) {
      final raw = sabahRaw(key);
      if (raw == null) continue;
      await a?.createNotificationChannel(
        AndroidNotificationChannel(
          vakitChannel(raw),
          tx('Sabah ezanı — {0}', [ezanOptions[key]!.$1]),
          description: tx('Vakit girince hatırlatma'),
          importance: Importance.max,
          sound: RawResourceAndroidNotificationSound(raw),
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    }
    await a?.createNotificationChannel(
      AndroidNotificationChannel(
        'ilac',
        tx('İlaç hatırlatma'),
        description: tx('İlaç saatleri'),
        importance: Importance.max,
      ),
    );
    _ready = true;
  }

  NotificationDetails _details(String channel, ReminderSettings r) {
    // Sahur, kandil ve bayram: ezan değil, kısa bildirim sesi.
    if (channel == 'vakit_bildirim') {
      return NotificationDetails(
        android: AndroidNotificationDetails(
          channel,
          tx('Namaz vakti — {0}', [ezanOptions['bildirim']!.$1]),
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
        ),
      );
    }
    final isVakit = channel.startsWith('vakit');
    final sabah = channel == 'vakit_sabah' ? sabahRaw(r.ezanSound) : null;
    final sound = sabah ?? ezanOptions[r.ezanSound]?.$2;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        isVakit ? vakitChannel(sabah ?? r.ezanSound) : 'ilac',
        isVakit
            ? tx('Namaz vakti — {0}', [ezanOptions[r.ezanSound]?.$1 ?? ''])
            : tx('İlaç hatırlatma'),
        importance: Importance.max,
        priority: Priority.max,
        category: isVakit
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        sound: isVakit && sound != null
            ? RawResourceAndroidNotificationSound(sound)
            : null,
        audioAttributesUsage: isVakit && sound != null
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        visibility: NotificationVisibility.public,
      ),
    );
  }

  /// Hemen bir deneme bildirimi gösterir (ses ve izin kontrolü için).
  Future<String?> showTest(ReminderSettings r) async {
    try {
      await _init();
      if (await _android?.areNotificationsEnabled() == false) {
        return tx('Bildirim izni kapalı. Telefon ayarlarından açın.');
      }
      await _plugin.show(
        id: 9999,
        title: tx('Deneme: Öğle vakti girdi'),
        body: tx('Bildirimler çalışıyor.'),
        notificationDetails: _details('vakit', r),
      );
      return null;
    } catch (e) {
      return tx('Bildirim gösterilemedi: {0}', [e]);
    }
  }

  /// 1 dakika sonrasına deneme bildirimi kurar (zamanlama kontrolü için).
  Future<String?> scheduleTest(ReminderSettings r) async {
    try {
      await _init();
      final exact = await _android?.canScheduleExactNotifications() ?? false;
      await _plugin.zonedSchedule(
        id: 9998,
        scheduledDate: tz.TZDateTime.from(
          DateTime.now().toUtc().add(const Duration(minutes: 1)),
          tz.UTC,
        ),
        title: tx('Deneme: 1 dakika doldu'),
        body: tx('Zamanlı bildirimler çalışıyor.'),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: _details('vakit', r),
      );
      return exact
          ? null
          : tx(
              'Tam zamanlı alarm izni kapalı; bildirim birkaç dakika gecikebilir.',
            );
    } catch (e) {
      return tx('Bildirim kurulamadı: {0}', [e]);
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Bildirim ve tam zamanlı alarm izinlerini ister.
  /// Yalnızca bildirim izni (uygulama içi pencere; ayarlara atmaz).
  Future<void> requestNotificationPermission() async {
    try {
      await _init();
      await _android?.requestNotificationsPermission();
    } catch (_) {}
  }

  /// Bildirim + tam zamanlı alarm izni. Alarm izni telefon ayarlarını açar;
  /// yalnızca kullanıcı Hatırlatmalar ekranında istediğinde çağrılır.
  Future<void> requestPermissions() async {
    try {
      await _init();
      await _android?.requestNotificationsPermission();
      if (await _android?.canScheduleExactNotifications() == false) {
        await _android?.requestExactAlarmsPermission();
      }
    } catch (_) {}
  }

  Future<void> reschedule({
    required ReminderSettings r,
    required Place? place,
    required bool enabled,
    DateTime? trialEndUtc,
    int hijriOffset = 0,
  }) async {
    try {
      await _init();
      await _plugin.cancelAll();
      if (!enabled) return;
      final exact = await _android?.canScheduleExactNotifications() ?? false;
      final mode = exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      for (final n in planNotifications(
        r: r,
        place: place,
        nowUtc: DateTime.now().toUtc(),
        trialEndUtc: trialEndUtc,
        hijriOffset: hijriOffset,
      )) {
        await _plugin.zonedSchedule(
          id: n.id,
          scheduledDate: tz.TZDateTime.from(n.atUtc, tz.UTC),
          title: n.title,
          body: n.body,
          androidScheduleMode: mode,
          notificationDetails: _details(n.channel, r),
        );
      }
    } catch (e) {
      debugPrint('Bildirim planlanamadı: $e');
    }
  }
}
