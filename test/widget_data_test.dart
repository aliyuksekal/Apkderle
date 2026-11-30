import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/home_widget.dart';
import 'package:namaz_asistani/core/place.dart';
import 'package:namaz_asistani/core/prayer_times.dart';
import 'package:namaz_asistani/core/reminders.dart';
import 'package:namaz_asistani/core/zikr.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Widget verisi: sıralı gelecek vakitler, zikir, ilaç', () async {
    final p = await SharedPreferences.getInstance();
    final z = ZikrCounter(p);
    await z.increment();
    final now = DateTime.utc(2026, 11, 30, 9);
    final d = buildWidgetData(
      place: const Place('İzmir', 38.42, 27.14, Duration(hours: 3)),
      zikr: z,
      medicines: [
        Medicine(id: 'a', name: 'Tansiyon', times: ['08:00', '20:00']),
      ],
      nowUtc: now,
    );
    final prayers = (d['prayers']! as List).cast<Map<String, Object?>>();
    expect(prayers.length, greaterThanOrEqualTo(30)); // 7 gün × 5 vakit
    final ts = prayers.map((e) => e['t'] as int).toList();
    expect(ts.first, greaterThan(now.millisecondsSinceEpoch));
    expect([...ts]..sort(), ts);
    expect((d['zikr']! as Map)['count'], 1);
    final meds = (d['meds']! as List).cast<Map<String, Object?>>();
    expect(meds, isNotEmpty);
    expect(meds.first['name'], 'Tansiyon');
  });

  test('Bildirim sayısı telefon sınırını (500) aşmaz', () async {
    final r = ReminderSettings(await SharedPreferences.getInstance());
    r.medicines = [
      for (var i = 0; i < 20; i++)
        Medicine(
          id: '$i',
          name: 'İlaç $i',
          times: ['06:00', '09:00', '12:00', '15:00', '18:00', '21:00'],
        ),
    ];
    final list = planNotifications(
      r: r,
      place: const Place('İzmir', 38.42, 27.14, Duration(hours: 3)),
      nowUtc: DateTime.utc(2026, 11, 30, 9),
    );
    expect(list.length, kMaxPlannedNotifications);
    expect(list.map((e) => e.id).toSet().length, list.length);
    // En yakın bildirimler korunur.
    final sorted = [...list]..sort((a, b) => a.atUtc.compareTo(b.atUtc));
    expect(list.first.atUtc, sorted.first.atUtc);
  });

  test('Kuzey şehirlerinde yazın vakit hesabı çökmez', () {
    for (final c in [(59.94, 30.31), (69.65, 18.96), (52.52, 13.40)]) {
      for (final m in [1, 6, 7, 12]) {
        final t = PrayerTimes.calculate(
          latitude: c.$1,
          longitude: c.$2,
          date: DateTime.utc(2026, m, 21),
          utcOffset: const Duration(hours: 2),
        );
        for (final p in PrayerName.values) {
          expect(t[p].year, 2026, reason: '$c $m $p');
        }
      }
    }
  });
}
