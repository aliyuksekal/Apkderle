import '../../core/i18n.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ads.dart';
import '../../core/esma.dart';
import '../../core/home_widget.dart';
import '../../core/native.dart';
import '../../core/place.dart';
import '../../core/reminders.dart';
import '../../main.dart' show adsReady, platformServices;
import '../app_scope.dart';
import 'pro_screens.dart';

import 'esma_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'qibla_screen.dart';
import 'zikr_screen.dart';

/// Dört ana sekme: Ana Sayfa, Zikirmatik, Kıble, Profil.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int index = 0;
  Timer? _timer;

  void go(int i) => setState(() => index = i);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tick();
      _background();
      _esma();
      if (platformServices) {
        NativeBridge.instance.onOpenScreen = _openScreen;
        NativeBridge.instance.takeOpenRequest().then((s) {
          if (s != null) _openScreen(s);
        });
      }
      context.scopeRead.premium.addListener(_background);
    });
  }

  void _openScreen(String screen) {
    if (!mounted || screen != 'premium') return;
    if (context.scopeRead.premium.isPremium) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PremiumScreen()));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tick();
      _background();
      _esma();
    }
  }

  bool _esmaBusy = false;

  /// Günün ilk açılışında Allah'ın isimlerinden biri (sırayla) 5 saniye.
  Future<void> _esma() async {
    if (!mounted || !platformServices || _esmaBusy) return;
    final s = context.scopeRead.settings;
    if (!s.dailyEsma) return;
    _esmaBusy = true;
    try {
      await EsmaScreen.maybeShow(
        context,
        () => Esma.takeToday(s.prefs, DateTime.now()),
      );
    } finally {
      _esmaBusy = false;
    }
  }

  /// Süresi çıkan vakitleri kaza sayacına işler (yalnızca Pro'da sayar).
  void _tick() {
    if (!mounted) return;
    final scope = context.scopeRead;
    final place = placeFromSettings(scope.settings);
    if (place == null) return;
    scope.log.processMissed(
      place: place,
      madhab: scope.settings.madhab,
      count: scope.premium.isPremium,
    );
  }

  /// Hatırlatmaları yeniden kur, aile paylaşımını tazele.
  void _background() {
    if (!mounted || !platformServices) return;
    final scope = context.scopeRead;
    _schedule(scope);
    WidgetSync.instance.attach(
      settings: scope.settings,
      zikr: scope.zikr,
      reminders: scope.reminders,
      isPremium: () => scope.premium.isPremium,
      premium: scope.premium,
    );
  }

  Future<void> _schedule(AppScope scope) async {
    final r = scope.reminders;
    if (scope.premium.isPremium && r.prayerOn && !r.permissionAsked) {
      await r.markPermissionAsked();
      await ReminderScheduler.instance.requestNotificationPermission();
    }
    await ReminderScheduler.instance.reschedule(
      r: scope.reminders,
      place: placeFromSettings(scope.settings),
      enabled: scope.premium.isPremium,
      trialEndUtc: scope.premium.trialEndUtc,
      hijriOffset: scope.settings.hijriOffset,
    );
    // Bildirimler yeniden kurulurken paneldeki vakit kartı da silinir.
    WidgetSync.instance.push();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([s, context.premium]),
      builder: (context, _) {
        if (s.nineMode && context.premium.isPremium) {
          return NineHome(
            onExit: () async {
              await s.setNineMode(false);
              go(3);
            },
          );
        }
        return _tabs(context);
      },
    );
  }

  Widget _tabs(BuildContext context) {
    final pages = [
      HomeScreen(onOpenTab: go),
      ZikrScreen(),
      QiblaScreen(active: index == 2),
      const ProfileScreen(),
    ];
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) go(0); // Geri tuşu önce ana sayfaya döner.
      },
      child: Scaffold(
        body: IndexedStack(index: index, children: pages),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([
                adsReady,
                context.premium,
                Ads.homeDismissed,
              ]),
              builder: (context, _) {
                final show =
                    adsReady.value &&
                    !context.premium.isPremium &&
                    Ads.tabsWithBanner.contains(index) &&
                    !(index == 0 && Ads.homeDismissed.value);
                if (!show) return const SizedBox.shrink();
                return BannerSlot(
                  // Ana sayfadaki reklam X ile bir sonraki açılışa kadar kapanır.
                  onClose: index == 0
                      ? () => Ads.homeDismissed.value = true
                      : null,
                );
              },
            ),
            _BottomBar(index: index, onTap: go),
          ],
        ),
      ),
    );
  }
}

/// Alt gezinme: büyük ikon + her zaman tek satıra sığan etiket.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  static List<(IconData, IconData, String)> get _items => [
    (Icons.home_outlined, Icons.home_rounded, tx('Ana Sayfa')),
    (
      Icons.radio_button_unchecked_rounded,
      Icons.adjust_rounded,
      tx('Zikirmatik'),
    ),
    (Icons.explore_outlined, Icons.explore_rounded, tx('Kıble')),
    (Icons.person_outline_rounded, Icons.person_rounded, tx('Profil')),
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return Material(
      color: dark ? cs.surfaceContainer : cs.surfaceContainerHigh,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 84,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: _items[i].$3,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: i == index
                                    ? cs.secondary
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                i == index ? _items[i].$2 : _items[i].$1,
                                size: 32,
                                color: i == index
                                    ? cs.onSecondary
                                    : cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _items[i].$3,
                                maxLines: 1,
                                style: Theme.of(context).textTheme.labelMedium!
                                    .copyWith(
                                      fontWeight: i == index
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
