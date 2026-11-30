import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';

/// Abonelikte tek bir seçenek (aylık ya da yıllık), Play'den gelen en iyi
/// teklifiyle (ücretsiz deneme, ilk ay indirimi, geri dönüş indirimi).
class PlanOffer {
  const PlanOffer({
    required this.basePlanId,
    required this.offerToken,
    required this.price,
    required this.priceMicros,
    required this.period,
    this.offerId,
    this.trialDays = 0,
    this.introPrice,
    this.introCycles = 0,
    this.details,
  });

  final String basePlanId;
  final String? offerId;
  final String offerToken;

  /// Normal (sürekli) fiyat, ör. "₺39,99".
  final String price;
  final int priceMicros;

  /// ISO süre: P1M (aylık) ya da P1Y (yıllık).
  final String period;

  /// Ücretsiz deneme günü (0 = yok).
  final int trialDays;

  /// İndirimli ilk dönem fiyatı (ör. ilk ay ₺19,99) ve kaç dönem sürdüğü.
  final String? introPrice;
  final int introCycles;

  final ProductDetails? details;

  bool get yearly => period.endsWith('Y');

  /// Günlük maliyet (₺, yaklaşık) — "bir simitten ucuz" mesajı için.
  double get perDay => priceMicros / 1e6 / (yearly ? 365 : 30);

  /// Play'in fiyat aşamalarından teklif bilgisini çıkarır.
  static PlanOffer fromPhases({
    required String basePlanId,
    required String? offerId,
    required String offerToken,
    required List<
      ({String period, int micros, String formatted, int cycles, bool infinite})
    >
    phases,
    ProductDetails? details,
  }) {
    var trial = 0;
    String? intro;
    var introCycles = 0;
    var last = phases.last;
    for (final p in phases) {
      if (p.infinite) {
        last = p;
      } else if (p.micros == 0) {
        trial += _days(p.period) * (p.cycles == 0 ? 1 : p.cycles);
      } else {
        intro = p.formatted;
        introCycles = p.cycles;
      }
    }
    return PlanOffer(
      basePlanId: basePlanId,
      offerId: offerId,
      offerToken: offerToken,
      price: last.formatted,
      priceMicros: last.micros,
      period: last.period,
      trialDays: trial,
      introPrice: intro,
      introCycles: introCycles,
      details: details,
    );
  }

  static int _days(String iso) {
    final m = RegExp(r'P(\d+)([DWMY])').firstMatch(iso);
    if (m == null) return 0;
    final n = int.parse(m.group(1)!);
    return switch (m.group(2)) {
      'D' => n,
      'W' => n * 7,
      'M' => n * 30,
      _ => n * 365,
    };
  }
}

/// Pro: Google Play aboneliği (aylık / yıllık, 7 gün ücretsiz deneme).
/// Açtıkları: İmamla Kıl, ilaç hatırlatma, kaza sayacı, Büyüklerimiz Modu,
/// reklamsız kullanım.
///
/// Play Console > Para kazanma > Abonelikler:
///   Abonelik kimliği [subscriptionId], temel planlar [monthlyPlan] ve
///   [yearlyPlan]. Teklifler (deneme, ilk ay indirimi, geri dönüş) Play
///   Console'da tanımlanır; uygulama kullanıcının hak ettiği en iyi teklifi
///   kendisi seçer.
class PremiumStore extends ChangeNotifier {
  PremiumStore(this._p);

  static const subscriptionId = 'sesli_imam_pro';
  static const monthlyPlan = 'aylik';
  static const yearlyPlan = 'yillik';

  /// Eski tek seferlik ürün (satın alan olursa geçerli kalsın).
  static const legacyProductId = 'namaz_premium';

  static const _kPremium = 'premium_owned';
  static const _kSource = 'premium_source'; // 'sub' | 'lifetime'
  static const _kTrialEnd = 'trial_end_ms';

  /// Ücretsiz deneme ne zaman bitiyor (hatırlatma bildirimi için).
  DateTime? get trialEndUtc {
    final ms = _p.getInt(_kTrialEnd);
    return ms == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  int _pendingTrialDays = 0;

  final SharedPreferences _p;
  InAppPurchase? _iap;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  PlanOffer? monthly;
  PlanOffer? yearly;
  bool storeAvailable = false;
  bool busy = false;
  String? message;
  bool _sawActiveSub = false;

  /// GitHub'daki deneme APK'sı `--dart-define=PRO_TEST=true` ile derlenir:
  /// Pro özellikleri satın almadan denenebilir. Play'e giden AAB'de kapalı.
  static const proTest = bool.fromEnvironment('PRO_TEST');

  bool get isPremium => proTest || (_p.getBool(_kPremium) ?? false);

  /// Uygulama açılışında çağrılır (testlerde çağrılmaz).
  Future<void> connect() async {
    try {
      final iap = _iap = InAppPurchase.instance;
      _sub = iap.purchaseStream.listen(_onPurchases, onError: (_) {});
      storeAvailable = await iap.isAvailable();
      if (storeAvailable) {
        final r = await iap.queryProductDetails({subscriptionId});
        _pickOffers(r.productDetails);
        notifyListeners();
        // Etkin abonelik var mı? (yeni telefon, yeniden kurulum, iptal)
        _sawActiveSub = false;
        await iap.restorePurchases();
        // Play etkin abonelikleri birkaç saniye içinde gönderir. Hiç gelmezse
        // ve Pro abonelikten geldiyse, abonelik bitmiş demektir.
        Timer(const Duration(seconds: 12), _expireIfNoSub);
      }
    } catch (_) {
      storeAvailable = false;
    }
    notifyListeners();
  }

  void _pickOffers(List<ProductDetails> all) {
    final best = <String, PlanOffer>{};
    for (final d in all) {
      if (d is! GooglePlayProductDetails) continue;
      final idx = d.subscriptionIndex;
      final offers = d.productDetails.subscriptionOfferDetails;
      if (idx == null || offers == null || idx >= offers.length) continue;
      final o = offers[idx];
      final plan = PlanOffer.fromPhases(
        basePlanId: o.basePlanId,
        offerId: o.offerId,
        offerToken: o.offerIdToken,
        phases: [
          for (final p in o.pricingPhases)
            (
              period: p.billingPeriod,
              micros: p.priceAmountMicros,
              formatted: p.formattedPrice,
              cycles: p.billingCycleCount,
              infinite: p.recurrenceMode == RecurrenceMode.infiniteRecurring,
            ),
        ],
        details: d,
      );
      // Kullanıcının hak ettiği teklifler gelir; en avantajlısını seç
      // (önce uzun deneme, sonra indirim).
      final cur = best[o.basePlanId];
      if (cur == null || _score(plan) > _score(cur)) best[o.basePlanId] = plan;
    }
    monthly = best[monthlyPlan];
    yearly = best[yearlyPlan];
  }

  static int _score(PlanOffer p) =>
      p.trialDays * 10 +
      (p.introPrice != null ? 5 : 0) +
      (p.offerId != null ? 1 : 0);

  Future<void> buy(PlanOffer? plan) async {
    final iap = _iap;
    final d = plan?.details;
    if (iap == null || !storeAvailable || plan == null || d == null) {
      message = tx(
        'Google Play mağazasına bağlanılamadı. İnternetinizi kontrol edin; uygulama Google Play\'den yüklenmiş olmalıdır.',
      );
      notifyListeners();
      return;
    }
    busy = true;
    message = null;
    _pendingTrialDays = plan.trialDays;
    notifyListeners();
    try {
      await iap.buyNonConsumable(
        purchaseParam: GooglePlayPurchaseParam(
          productDetails: d,
          offerToken: plan.offerToken,
        ),
      );
    } catch (_) {
      busy = false;
      message = tx('Satın alma başlatılamadı. Lütfen tekrar deneyin.');
      notifyListeners();
    }
  }

  Future<void> restore() async {
    final iap = _iap;
    if (iap == null || !storeAvailable) {
      message = tx('Google Play mağazasına bağlanılamadı.');
      notifyListeners();
      return;
    }
    busy = true;
    message = null;
    notifyListeners();
    await iap.restorePurchases();
    // Geri yüklenecek satın alma yoksa akış hiçbir şey göndermeyebilir.
    await Future<void>.delayed(const Duration(seconds: 3));
    if (busy) {
      busy = false;
      message = isPremium
          ? tx('Pro Paket etkin.')
          : tx('Bu Google hesabında Pro Paket satın alımı bulunamadı.');
      notifyListeners();
    }
  }

  Future<void> _expireIfNoSub() async {
    if (!storeAvailable || _sawActiveSub) return;
    if (_p.getString(_kSource) == 'sub' && (_p.getBool(_kPremium) ?? false)) {
      await _p.setBool(_kPremium, false);
      notifyListeners();
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    for (final pd in list) {
      final isSub = pd.productID == subscriptionId;
      if (!isSub && pd.productID != legacyProductId) continue;
      switch (pd.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (isSub) _sawActiveSub = true;
          if (pd.status == PurchaseStatus.purchased &&
              isSub &&
              _pendingTrialDays > 0) {
            await _p.setInt(
              _kTrialEnd,
              DateTime.now()
                  .toUtc()
                  .add(Duration(days: _pendingTrialDays))
                  .millisecondsSinceEpoch,
            );
            _pendingTrialDays = 0;
          }
          await _p.setBool(_kPremium, true);
          // Ömür boyu (eski ürün) varsa abonelik bitince kapanmasın.
          if (!isSub || _p.getString(_kSource) != 'lifetime') {
            await _p.setString(_kSource, isSub ? 'sub' : 'lifetime');
          }
          busy = false;
          message = tx('Pro Paket etkin. Allah razı olsun!');
        case PurchaseStatus.pending:
          message = tx(
            'Ödeme onay bekliyor. Onaylanınca Pro Paket otomatik açılır.',
          );
        case PurchaseStatus.error:
          busy = false;
          message = tx('Ödeme tamamlanamadı. Hesabınızdan para çekilmedi.');
        case PurchaseStatus.canceled:
          busy = false;
          message = null;
      }
      if (pd.pendingCompletePurchase) {
        await _iap?.completePurchase(pd);
      }
    }
    notifyListeners();
  }

  /// Google Play'deki abonelik yönetimi (iptal / değiştirme).
  static String manageUrl(String packageName) =>
      'https://play.google.com/store/account/subscriptions?sku=$subscriptionId&package=$packageName';

  /// Sadece testler ve geliştirme için.
  @visibleForTesting
  Future<void> debugSetPremium(bool v, {String source = 'sub'}) async {
    await _p.setBool(_kPremium, v);
    await _p.setString(_kSource, source);
    notifyListeners();
  }

  @visibleForTesting
  void debugSetPlans({PlanOffer? m, PlanOffer? y}) {
    monthly = m;
    yearly = y;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
