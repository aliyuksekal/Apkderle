import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/esma.dart';
import 'package:namaz_asistani/core/home_widget.dart';
import 'package:namaz_asistani/core/i18n.dart';
import 'package:namaz_asistani/core/place.dart';
import 'package:namaz_asistani/core/quran.dart';
import 'package:namaz_asistani/core/zikr.dart';
import 'package:namaz_asistani/ui/screens/tesbihat_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    I18n.setMap(AppLang.tr, const {});
    resetQuranCache();
  });

  test('Kur\'an: 114 sure, 6236 ayet, her dilde eksiksiz', () async {
    final s = await Quran.instance.surahs();
    expect(s.length, 114);
    expect(s.fold<int>(0, (a, b) => a + b.ayahs), 6236);
    for (final f in Directory('content/quran').listSync().whereType<File>()) {
      if (!f.path.endsWith('.txt')) continue;
      final lines = const LineSplitter().convert(f.readAsStringSync());
      expect(lines.length, 6236, reason: f.path);
      expect(lines.where((l) => l.trim().isEmpty), isEmpty, reason: f.path);
    }
    // Her uygulama dili (Arapça hariç) için meal dosyası var.
    for (final l in AppLang.values.where((l) => l != AppLang.ar)) {
      expect(File('content/quran/${l.code}.txt').existsSync(), isTrue);
    }
    final bakara = await Quran.instance.ayahs(2);
    expect(bakara.length, 286);
    expect(bakara[254].$1, contains('ٱلۡحَيُّ ٱلۡقَيُّومُ'));
    expect(bakara[254].$2, contains('Allah'));
    expect(s[35].title, 'Yâsîn');
  });

  test('Ses dosyası adı', () {
    expect(QuranAudioFiles.key(2, 255), '002255');
    expect(QuranAudioFiles.key(114, 6), '114006');
  });

  test('Esmaü\'l-Hüsnâ: 99 isim, her dilde ad ve anlam', () async {
    final data = jsonDecode(File('content/esma.json').readAsStringSync()) as List;
    expect(data.length, 99);
    for (final e in data.cast<Map<String, dynamic>>()) {
      expect((e['ar'] as String).isNotEmpty, isTrue);
      expect((e['arM'] as String).isNotEmpty, isTrue);
      for (final l in AppLang.values.where((l) => l != AppLang.ar)) {
        final v = (e[l.code] as List).cast<String>();
        expect(v[1].isNotEmpty, isTrue, reason: '${l.code} ${e['ar']}');
        if (l != AppLang.ur) expect(v[0].isNotEmpty, isTrue);
      }
    }
    final first = await Esma.at(0);
    expect(first.name, 'Allah');
    final r = await Esma.at(1);
    expect(r.name, 'Er-Rahmân');
  });

  test('Günün Esması günde bir kez, sırayla', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    expect(await Esma.takeToday(p, DateTime(2026, 12, 1, 9)), 0);
    expect(await Esma.takeToday(p, DateTime(2026, 12, 1, 22)), isNull);
    expect(await Esma.takeToday(p, DateTime(2026, 12, 2, 7)), 1);
    await p.setInt('esma_index', 98);
    expect(await Esma.takeToday(p, DateTime(2026, 12, 3, 7)), 0);
  });

  test('Tesbihat ses dosyaları uygulamada', () {
    for (final it in tesbihatItems()) {
      expect(File(it.audio).existsSync(), isTrue, reason: it.audio);
    }
    expect(tesbihatItems().fold<int>(0, (a, b) => a + b.count), 105);
  });

  test('Widget/kart verisi: hicri tarih, Ramazan\'da iftar', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await SharedPreferences.getInstance();
    const izmir = Place('İzmir', 38.42, 27.14, Duration(hours: 3));
    final d = buildWidgetData(
      place: izmir,
      zikr: ZikrCounter(p),
      medicines: const [],
      nowUtc: DateTime.utc(2027, 2, 10, 6),
      statusCard: true,
    );
    expect(d['card'], isTrue);
    final hijri = (d['hijri'] as List).cast<Map<String, Object?>>();
    expect(hijri.first['text'], contains('Ramazan'));
    final prayers = (d['prayers'] as List).cast<Map<String, Object?>>();
    expect(prayers.any((p) => p['until'] == "İftar'a"), isTrue);
  });
}
