import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namaz_asistani/core/i18n.dart';
import 'package:namaz_asistani/core/place.dart';
import 'package:namaz_asistani/core/premium.dart';
import 'package:namaz_asistani/core/reminders.dart';
import 'package:namaz_asistani/main.dart';
import 'package:namaz_asistani/ui/screens/profile_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlanOffer monthly() => PlanOffer.fromPhases(
  basePlanId: 'aylik',
  offerId: 'deneme',
  offerToken: 't1',
  phases: [
    (
      period: 'P1W',
      micros: 0,
      formatted: 'Ücretsiz',
      cycles: 1,
      infinite: false,
    ),
    (
      period: 'P1M',
      micros: 19990000,
      formatted: '₺19,99',
      cycles: 1,
      infinite: false,
    ),
    (
      period: 'P1M',
      micros: 39990000,
      formatted: '₺39,99',
      cycles: 0,
      infinite: true,
    ),
  ],
);

PlanOffer yearly() => PlanOffer.fromPhases(
  basePlanId: 'yillik',
  offerId: 'deneme',
  offerToken: 't2',
  phases: [
    (
      period: 'P7D',
      micros: 0,
      formatted: 'Ücretsiz',
      cycles: 1,
      infinite: false,
    ),
    (
      period: 'P1Y',
      micros: 399990000,
      formatted: '₺399,99',
      cycles: 0,
      infinite: true,
    ),
  ],
);

void main() {
  setUp(() {
    rootBundle.clear();
    I18n.setMap(AppLang.tr, const {});
    final b = TestWidgetsFlutterBinding.ensureInitialized();
    b.platformDispatcher.views.first.physicalSize = const Size(1080, 2220);
    b.platformDispatcher.views.first.devicePixelRatio = 3;
  });

  test('Teklif aşamaları: 7 gün deneme, ilk ay indirimi, normal fiyat', () {
    final m = monthly();
    expect(m.trialDays, 7);
    expect(m.introPrice, '₺19,99');
    expect(m.price, '₺39,99');
    expect(m.yearly, isFalse);
    expect(m.perDay, closeTo(1.33, 0.01));
    final y = yearly();
    expect(y.trialDays, 7);
    expect(y.introPrice, isNull);
    expect(y.yearly, isTrue);
  });

  test('Deneme bitmeden bir gün önce hatırlatma planlanır', () async {
    SharedPreferences.setMockInitialValues({});
    final r = ReminderSettings(await SharedPreferences.getInstance())
      ..prayerOn = false;
    final now = DateTime.utc(2026, 12, 1, 9);
    final list = planNotifications(
      r: r,
      place: const Place('İzmir', 38.42, 27.14, Duration(hours: 3)),
      nowUtc: now,
      trialEndUtc: now.add(const Duration(days: 7)),
    );
    final n = list.singleWhere((e) => e.id == 9000);
    expect(n.atUtc, now.add(const Duration(days: 6)));
    expect(n.title, 'Ücretsiz deneme yarın bitiyor');
  });

  testWidgets('Pro ekranı: yıllık ve aylık plan, deneme ve iptal bilgisi', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'onboarding_done': true,
      'app_lang': 'tr',
    });
    final p = await SharedPreferences.getInstance();
    final app = NamazApp.fromPrefs(p);
    app.premium.debugSetPlans(m: monthly(), y: yearly());
    await tester.pumpWidget(app);
    await tester.pump();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.text('Aylık'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Yıllık'), findsOneWidget);
    expect(find.text('Aylık'), findsOneWidget);
    expect(find.text('Aylığa göre 2 ay bedava'), findsOneWidget);
    expect(find.text('7 gün ücretsiz dene'), findsNWidgets(2));
    expect(
      find.text('Sonra ilk ay ₺19,99, ardından ayda ₺39,99'),
      findsOneWidget,
    );
    expect(find.textContaining('bir simitten ucuz'), findsNWidgets(2));
    await tester.scrollUntilVisible(
      find.textContaining('İstediğiniz zaman Google Play'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  });
}
