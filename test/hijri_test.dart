import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/hijri.dart';

void main() {
  String f(List<HolyDay> l, HolyKind k, [int i = 0]) {
    final d = l.where((h) => h.kind == k).elementAt(i).date;
    return '${d.year}-${d.month}-${d.day}';
  }

  test('mübarek günler 2026-2027', () {
    final l = holyDays(DateTime(2026, 1, 1), DateTime(2027, 3, 31));
    expect(f(l, HolyKind.eidFitr), '2026-3-20');
    expect(f(l, HolyKind.eidAdha), '2026-5-27');
    expect(f(l, HolyKind.threeMonths), '2026-12-10');
    // Regaib: Recep'in ilk cuma gecesi → perşembe.
    expect(f(l, HolyKind.raghaib), '2026-12-10');
    expect(DateTime(2026, 12, 10).weekday, DateTime.thursday);
    expect(f(l, HolyKind.barat, 1), '2027-1-22');
    expect(f(l, HolyKind.ramadanStart, 1), '2027-2-7');
    expect(f(l, HolyKind.eidFitr, 1), '2027-3-9');
  });

  test('hicri tarih ve düzeltme', () {
    expect(HDate.of(DateTime(2026, 12, 1)).text, '21 Cemaziyelahir 1448');
    expect(HDate.of(DateTime(2026, 12, 1), offset: -1).day, 20);
    expect(HDate.of(DateTime(2027, 2, 8)).isRamadan, true);
    expect(holyDayOn(DateTime(2027, 1, 22))?.kind, HolyKind.barat);
  });
}
