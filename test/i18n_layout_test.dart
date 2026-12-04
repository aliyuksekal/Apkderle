import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/i18n.dart';
import 'package:flutter/material.dart';
import 'package:namaz_asistani/core/esma.dart';
import 'package:namaz_asistani/core/quran.dart';
import 'package:namaz_asistani/main.dart';
import 'package:namaz_asistani/ui/screens/esma_screen.dart';
import 'package:namaz_asistani/ui/screens/quran_screens.dart';
import 'package:namaz_asistani/ui/screens/tesbihat_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Her dilde ana ekranlar küçük telefonda, büyük yazıyla taşmadan açılmalı.
void main() {
  setUp(() {
    rootBundle.clear();
    final b = TestWidgetsFlutterBinding.ensureInitialized();
    b.platformDispatcher.views.first.physicalSize = const Size(1080, 2220);
    b.platformDispatcher.views.first.devicePixelRatio = 3;
    // Pusula akışı testte yok; sessiz bir akış ver.
    b.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('namaz/compass'),
      MockStreamHandler.inline(onListen: (_, _) {}),
    );
  });
  tearDown(() => I18n.setMap(AppLang.tr, const {}));

  for (final lang in AppLang.values) {
    testWidgets('${lang.code}: ekranlar taşmadan açılır', (tester) async {
      late NamazApp a;
      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({
          'app_lang': lang.code,
          'onboarding_done': true,
          'city_name': 'İzmir',
          'large_text': true,
        });
        final p = await SharedPreferences.getInstance();
        await I18n.load(lang);
        a = NamazApp.fromPrefs(p);
      });
      await tester.pumpWidget(a);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'ana sayfa');
      expect(find.text(tx('İmamla Kıl')), findsOneWidget);
      for (final tab in ['Zikirmatik', 'Kıble', 'Profil', 'Ana Sayfa']) {
        await tester.tap(find.text(tx(tab)).last);
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull, reason: tab);
      }
      // İmamla Kıl → vakit seçimi
      await tester.tap(find.text(tx('İmamla Kıl')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'imamla kıl');
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);

      // Kur'an: liste ve Bakara suresi
      await tester.runAsync(() async {
        resetQuranCache();
        await Quran.instance.ayahs(2);
      });
      nav.push(MaterialPageRoute<void>(builder: (_) => const QuranListScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'kuran listesi');
      final s = (await tester.runAsync(Quran.instance.surahs))!;
      nav.push(MaterialPageRoute<void>(builder: (_) => SurahScreen(surah: s[1])));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'bakara');
      expect(find.text(tx('Dinle')), findsOneWidget);

      // Tesbihat ekranı
      nav.push(MaterialPageRoute<void>(builder: (_) => const TesbihatScreen()));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull, reason: 'tesbihat');
      nav.pop();
      await tester.pump(const Duration(seconds: 3));

      // Günün Esması (en uzun isim)
      final e = (await tester.runAsync(() => Esma.at(84)))!;
      nav.push(MaterialPageRoute<void>(builder: (_) => EsmaScreen(esma: e)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: 'esma');
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
