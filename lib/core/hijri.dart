import 'package:hijri/hijri_calendar.dart';

import 'i18n.dart';

/// Hicri tarih (Ümmü'l-Kurâ takvimi). Ülkeden ülkeye bir gün fark olabileceği
/// için kullanıcı ayarlardan ±1–2 gün düzeltebilir.
class HDate {
  const HDate(this.year, this.month, this.day);
  final int year;
  final int month;
  final int day;

  /// [date] yerel takvim günü (yalnızca yıl/ay/gün kullanılır).
  factory HDate.of(DateTime date, {int offset = 0}) {
    final d = DateTime.utc(date.year, date.month, date.day + offset);
    try {
      final h = HijriCalendar.fromDate(d);
      return HDate(h.hYear, h.hMonth, h.hDay);
    } catch (_) {
      // Tablo dışı (1356–1500) — olmaz ama güvenli dönüş.
      return const HDate(0, 0, 0);
    }
  }

  bool get valid => year > 0;

  String get monthName => hijriMonthName(month);

  /// "10 Cemaziyelahir 1448"
  String get text => valid ? '$day $monthName $year' : '';

  bool get isRamadan => month == 9;

  @override
  String toString() => '$year-$month-$day';
}

/// Hicri günün Miladi karşılığı (UTC tarih, saat 00:00).
DateTime? gregorianOf(int y, int m, int d, {int offset = 0}) {
  try {
    final g = HijriCalendar().hijriToGregorian(y, m, d);
    return DateTime.utc(g.year, g.month, g.day - offset);
  } catch (_) {
    return null;
  }
}

int hijriMonthLength(int y, int m) {
  try {
    return HijriCalendar().getDaysInMonth(y, m);
  } catch (_) {
    return 30;
  }
}

String hijriMonthName(int m) => switch (m) {
  1 => tx('Muharrem'),
  2 => tx('Safer'),
  3 => tx('Rebiülevvel'),
  4 => tx('Rebiülahir'),
  5 => tx('Cemaziyelevvel'),
  6 => tx('Cemaziyelahir'),
  7 => tx('Recep'),
  8 => tx('Şaban'),
  9 => tx('Ramazan'),
  10 => tx('Şevval'),
  11 => tx('Zilkade'),
  12 => tx('Zilhicce'),
  _ => '',
};

/// Mübarek gün ve geceler.
enum HolyKind {
  hijriNewYear,
  ashura,
  mawlid,
  threeMonths,
  raghaib,
  miraj,
  barat,
  ramadanStart,
  qadr,
  eidFitrEve,
  eidFitr,
  eidAdhaEve,
  eidAdha,
}

extension HolyKindX on HolyKind {
  /// Gece mi (o günün akşamından itibaren)? Değilse gündüz.
  bool get night => const {
    HolyKind.mawlid,
    HolyKind.raghaib,
    HolyKind.miraj,
    HolyKind.barat,
    HolyKind.qadr,
    HolyKind.ramadanStart,
  }.contains(this);

  String get label => switch (this) {
    HolyKind.hijriNewYear => tx('Hicri Yılbaşı'),
    HolyKind.ashura => tx('Aşure Günü'),
    HolyKind.mawlid => tx('Mevlid Kandili'),
    HolyKind.threeMonths => tx('Üç Ayların Başlangıcı'),
    HolyKind.raghaib => tx('Regaib Kandili'),
    HolyKind.miraj => tx('Miraç Kandili'),
    HolyKind.barat => tx('Berat Kandili'),
    HolyKind.ramadanStart => tx('İlk Teravih ve Sahur'),
    HolyKind.qadr => tx('Kadir Gecesi'),
    HolyKind.eidFitrEve => tx('Ramazan Bayramı Arifesi'),
    HolyKind.eidFitr => tx('Ramazan Bayramı'),
    HolyKind.eidAdhaEve => tx('Kurban Bayramı Arifesi'),
    HolyKind.eidAdha => tx('Kurban Bayramı'),
  };

  /// Ana sayfada / bildirimde kısa satır.
  String get todayLine =>
      night ? tx('Bu gece {0}', [label]) : tx('Bugün {0}', [label]);

  /// Bildirim gövdesi.
  String get greeting => switch (this) {
    HolyKind.mawlid ||
    HolyKind.raghaib ||
    HolyKind.miraj ||
    HolyKind.barat => tx('Kandiliniz mübarek olsun.'),
    HolyKind.qadr => tx('Kadir Gecemiz mübarek olsun.'),
    HolyKind.ramadanStart => tx('Hayırlı Ramazanlar.'),
    HolyKind.eidFitr ||
    HolyKind.eidAdha ||
    HolyKind.eidFitrEve ||
    HolyKind.eidAdhaEve => tx('Bayramınız mübarek olsun.'),
    HolyKind.hijriNewYear ||
    HolyKind.threeMonths ||
    HolyKind.ashura => tx('Hayırlı olsun.'),
  };
}

class HolyDay {
  const HolyDay(this.kind, this.date);
  final HolyKind kind;

  /// Miladi gün (UTC 00:00). Gece olanlarda bu günün akşamı.
  final DateTime date;
}

/// [fromDate]–[toDate] arasındaki mübarek gün ve geceler (Miladi gün olarak).
List<HolyDay> holyDays(DateTime fromDate, DateTime toDate, {int offset = 0}) {
  final from = DateTime.utc(fromDate.year, fromDate.month, fromDate.day);
  final to = DateTime.utc(toDate.year, toDate.month, toDate.day);
  final h0 = HDate.of(from, offset: offset);
  if (!h0.valid) return const [];
  final out = <HolyDay>[];
  void add(HolyKind k, int y, int m, int d) {
    final g = gregorianOf(y, m, d, offset: offset);
    if (g != null && !g.isBefore(from) && !g.isAfter(to)) {
      out.add(HolyDay(k, g));
    }
  }

  for (var y = h0.year; y <= h0.year + 1; y++) {
    add(HolyKind.hijriNewYear, y, 1, 1);
    add(HolyKind.ashura, y, 1, 10);
    add(HolyKind.mawlid, y, 3, 11);
    add(HolyKind.threeMonths, y, 7, 1);
    // Regaib: Recep'in ilk cuma gecesi (perşembeyi cumaya bağlayan gece).
    final r1 = gregorianOf(y, 7, 1, offset: offset);
    if (r1 != null) {
      var f = r1;
      while (f.weekday != DateTime.friday) {
        f = f.add(const Duration(days: 1));
      }
      final thu = f.subtract(const Duration(days: 1));
      if (!thu.isBefore(from) && !thu.isAfter(to)) {
        out.add(HolyDay(HolyKind.raghaib, thu));
      }
    }
    add(HolyKind.miraj, y, 7, 26);
    add(HolyKind.barat, y, 8, 14);
    add(HolyKind.ramadanStart, y, 8, hijriMonthLength(y, 8));
    add(HolyKind.qadr, y, 9, 26);
    add(HolyKind.eidFitrEve, y, 9, hijriMonthLength(y, 9));
    add(HolyKind.eidFitr, y, 10, 1);
    add(HolyKind.eidAdhaEve, y, 12, 9);
    add(HolyKind.eidAdha, y, 12, 10);
  }
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
}

/// O güne denk gelen mübarek gün/gece (yoksa null).
HolyDay? holyDayOn(DateTime date, {int offset = 0}) {
  final l = holyDays(date, date, offset: offset);
  return l.isEmpty ? null : l.first;
}

/// O yerel gün Ramazan mı?
bool isRamadanOn(DateTime localDate, {int offset = 0}) =>
    HDate.of(localDate, offset: offset).isRamadan;
