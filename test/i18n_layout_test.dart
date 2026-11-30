import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/i18n.dart';
import 'package:namaz_asistani/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Her dilde ana ekranlar küçük telefonda, büyük yazıyla taşmadan açılmalı.
void main() {
  setUp(() {
    rootBundle.clear();
    final b = TestWidgetsFlutterBinding.ensureInitialized();
    b.platformDispatcher.views.first.physicalSize = const Size(1080, 2220);
    b.platformDispatcher.views.first.devicePixelRatio = 3;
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
    });
  }
}
