import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'hijri.dart';
import 'i18n.dart';
import 'place.dart';
import 'prayer_times.dart';
import 'reminders.dart';
import 'settings.dart';
import 'zikr.dart';

/// Ana ekran widget'ının verisi. Widget (Kotlin: PrayerWidget) bu veriden
/// sonraki vakte canlı geri sayım, zikir sayacı ve ilaç hatırlatması gösterir;
/// uygulama kapalıyken de kendi kendine bir sonraki vakte geçer.
Map<String, Object?> buildWidgetData({
  required Place? place,
  required ZikrCounter zikr,
  required List<Medicine> medicines,
  required DateTime nowUtc,
  bool showPromo = false,
  int days = 7,
  int hijriOffset = 0,
  bool statusCard = false,
}) {
  final prayers = <Map<String, Object?>>[];
  final hijri = <Map<String, Object?>>[];
  if (place != null) {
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
      final ram = isRamadanOn(date, offset: hijriOffset);
      for (final p in PrayerName.values.where((p) => p.isPrayer)) {
        final at = t[p].subtract(place.utcOffset);
        if (!at.isAfter(nowUtc)) continue;
        prayers.add({
          't': at.millisecondsSinceEpoch,
          'until': p.dativeR(ram),
          'name': p.labelR(ram),
          'hm': hhmm(t[p]),
        });
      }
      // Hicri gün (gece yarısından itibaren) ve varsa mübarek gün/gece.
      final h = HDate.of(date, offset: hijriOffset);
      final holy = holyDayOn(date, offset: hijriOffset);
      hijri.add({
        't': date.subtract(place.utcOffset).millisecondsSinceEpoch,
        'text': [h.text, ?holy?.kind.todayLine].join(' • '),
      });
    }
  }
  final meds = <Map<String, Object?>>[];
  final localNow = nowUtc.toLocal();
  for (final m in medicines) {
    for (final hm in m.times) {
      final parts = hm.split(':');
      final h = int.tryParse(parts.first) ?? 0;
      final min = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      // Dünden başla: vakti az önce gelen ilaç da "şimdi" olarak görünsün.
      for (var d = -1; d < days; d++) {
        final at = DateTime(
          localNow.year,
          localNow.month,
          localNow.day + d,
          h,
          min,
        ).toUtc();
        if (at.isBefore(nowUtc.subtract(const Duration(hours: 1)))) continue;
        meds.add({'t': at.millisecondsSinceEpoch, 'name': m.name, 'hm': hm});
      }
    }
  }
  meds.sort((a, b) => (a['t'] as int).compareTo(b['t'] as int));
  return {
    'place': place?.name,
    'prayers': prayers,
    'meds': meds.take(60).toList(),
    'zikr': {'name': tx(zikr.name), 'count': zikr.count, 'target': zikr.target},
    'rtl': I18n.lang.rtl,
    'hijri': hijri,
    // Bildirim panelinde sürekli duran vakit kartı.
    'card': statusCard,
    // Pro olmayanlarda küçük, sabit tanıtım satırı (reklam değil).
    'promo': showPromo ? tx('⭐ Sesli İmam Pro — 7 gün ücretsiz dene') : null,
    'labels': {
      'app': tx('Sesli İmam'),
      'zikr': tx('Zikir'),
      'med': tx('Sıradaki ilaç'),
      'medDue': tx('İlaç vakti!'),
      'at': tx('Vakit {0}'),
      'open': tx('Şehir seçmek için uygulamayı açın'),
      'card': tx('Vakit kartı'),
    },
  };
}

/// Ayarlar, zikir ve hatırlatmalar değişince widget'ı günceller.
class WidgetSync {
  WidgetSync._();
  static final instance = WidgetSync._();
  static const _ch = MethodChannel('namaz/native');

  AppSettings? _s;
  ZikrCounter? _z;
  ReminderSettings? _r;
  bool Function()? _premium;
  Timer? _debounce;

  void attach({
    required AppSettings settings,
    required ZikrCounter zikr,
    required ReminderSettings reminders,
    required bool Function() isPremium,
    Listenable? premium,
  }) {
    if (identical(_s, settings)) {
      push(); // dil değişince ekran yeniden kurulur; dinleyiciler zaten var
      return;
    }
    _s = settings;
    _z = zikr;
    _r = reminders;
    _premium = isPremium;
    for (final l in [settings, zikr, reminders, ?premium]) {
      l.addListener(push);
    }
    push();
  }

  /// Kısa bir gecikmeyle gönderir (zikirde her dokunuşta yığılmasın).
  void push() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _send);
  }

  Future<void> _send() async {
    final s = _s, z = _z, r = _r;
    if (s == null || z == null || r == null) return;
    final data = buildWidgetData(
      place: placeFromSettings(s),
      zikr: z,
      medicines: (_premium?.call() ?? false) ? r.medicines : const [],
      nowUtc: DateTime.now().toUtc(),
      showPromo: !(_premium?.call() ?? false),
      hijriOffset: s.hijriOffset,
      statusCard: s.statusCard,
    );
    try {
      await _ch.invokeMethod('widgetUpdate', {'json': jsonEncode(data)});
    } on MissingPluginException {
      // test ortamı
    } on PlatformException catch (e) {
      debugPrint('widget: $e');
    }
  }
}
