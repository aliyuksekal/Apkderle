import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/reminders.dart';

/// Kodda adıyla çağrılan Android kaynakları küçültmede silinmemeli.
void main() {
  test('Ezan sesleri koruma listesinde ve dosyası var', () {
    final keep = File(
      'android/app/src/main/res/raw/keep.xml',
    ).readAsStringSync();
    for (final raw in [
      ...ReminderScheduler.ezanOptions.values.map((e) => e.$2),
      ...ReminderScheduler.ezanOptions.keys.map(ReminderScheduler.sabahRaw),
    ]) {
      if (raw == null) continue;
      expect(keep, contains('@raw/$raw'), reason: raw);
      expect(
        File('android/app/src/main/res/raw/$raw.mp3').existsSync(),
        isTrue,
      );
    }
  });
}
