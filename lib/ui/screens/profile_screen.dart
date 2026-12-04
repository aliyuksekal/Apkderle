import '../../core/hijri.dart';
import '../../core/i18n.dart';
import 'package:flutter/material.dart';

import '../../core/native.dart';
import '../../core/place.dart';
import '../../core/prayer_times.dart';
import '../../core/premium.dart';
import '../../core/settings.dart';
import '../../core/vibration_patterns.dart';
import '../app_scope.dart';
import '../widgets.dart';
import 'city_picker_screen.dart';
import 'language_screen.dart';
import 'pro_screens.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.settings;
    return Scaffold(
      appBar: AppBar(title: Text(tx('Profil / Ayarlar'))),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) {
            final place = placeFromSettings(s);
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                _Card(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.location_on_rounded, size: 34),
                      title: Text(tx('Şehir Seçimi')),
                      subtitle: Text(place?.name ?? tx('Seçilmedi')),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, const CityPickerScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _PremiumTile(onTap: () => _push(context, PremiumScreen())),
                const SizedBox(height: 12),
                _Card(
                  children: [
                    _sectionTitle(context, tx('Pro Özellikler')),
                    _proTile(
                      context,
                      Icons.medication_rounded,
                      tx('İlaçlarım'),
                      tx('İlaç ekle, saatinde alarm kur'),
                      const RemindersScreen(medicinesOnly: true),
                    ),
                    _proTile(
                      context,
                      Icons.notifications_active_rounded,
                      tx('Namaz + İlaç Hatırlatma'),
                      tx('Vakit ve ilaç saatinde bildirim'),
                      const RemindersScreen(),
                    ),
                    _proTile(
                      context,
                      Icons.calculate_rounded,
                      tx('Kaza Namazı Sayacı'),
                      tx('Kılınmayan vakitler otomatik sayılır'),
                      const KazaScreen(),
                    ),
                    SwitchListTile(
                      secondary: Icon(
                        context.premium.isPremium
                            ? Icons.elderly_rounded
                            : Icons.lock_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Büyüklerimiz Modu')),
                      subtitle: Text(
                        tx(
                          'Çok büyük yazı, sade ana ekran; dokunulan her şey sesli okunur',
                        ),
                      ),
                      value: s.nineMode && context.premium.isPremium,
                      onChanged: (v) {
                        if (!context.premium.isPremium) {
                          _push(context, PremiumScreen());
                          return;
                        }
                        s.setNineMode(v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Card(
                  children: [
                    _sectionTitle(context, tx('Kolay Kullanım')),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.text_increase_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Büyük Yazı ve Kolay Kullanım')),
                      value: s.largeText,
                      onChanged: s.setLargeText,
                    ),
                    ListTile(
                      leading: const Icon(Icons.language_rounded, size: 32),
                      title: Text(
                        I18n.lang == AppLang.tr
                            ? 'Dil'
                            : '${tx('Dil')} / Language',
                      ),
                      subtitle: Text(s.appLang.nativeName),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, const LanguageScreen()),
                    ),
                    ListTile(
                      leading: const Icon(Icons.dark_mode_rounded, size: 32),
                      title: Text(tx('Görünüm')),
                      subtitle: Text(switch (s.themeMode) {
                        ThemeMode.system => tx('Telefona göre'),
                        ThemeMode.light => tx('Açık'),
                        ThemeMode.dark => tx('Koyu'),
                      }),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _choose<ThemeMode>(
                        context,
                        title: tx('Görünüm'),
                        values: ThemeMode.values,
                        current: s.themeMode,
                        label: (m) => switch (m) {
                          ThemeMode.system => tx('Telefona göre'),
                          ThemeMode.light => tx('Açık'),
                          ThemeMode.dark => tx('Koyu'),
                        },
                        onPick: s.setThemeMode,
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.notifications_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Bildirim panelinde vakit kartı')),
                      subtitle: Text(
                        tx('Kalan süre, hicri tarih ve ilaç saati'),
                      ),
                      value: s.statusCard,
                      onChanged: (v) async {
                        if (v) {
                          await NativeBridge.instance
                              .requestNotificationPermission();
                        }
                        await s.setStatusCard(v);
                      },
                    ),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.auto_awesome_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Günün Esması')),
                      subtitle: Text(
                        tx('Her gün ilk açılışta Allah\'ın bir ismi'),
                      ),
                      value: s.dailyEsma,
                      onChanged: s.setDailyEsma,
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.adjust_rounded, size: 32),
                      title: Text(tx('Namazdan sonra tesbihat')),
                      value: s.tesbihatAfter,
                      onChanged: s.setTesbihatAfter,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.calendar_month_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Hicri tarih düzeltmesi')),
                      subtitle: Text(
                        '${HDate.of(DateTime.now(), offset: s.hijriOffset).text}'
                        '${s.hijriOffset == 0 ? '' : ' (${s.hijriOffset > 0 ? '+' : ''}${s.hijriOffset})'}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: tx('Bir gün geri'),
                            iconSize: 30,
                            onPressed: () =>
                                s.setHijriOffset(s.hijriOffset - 1),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            tooltip: tx('Bir gün ileri'),
                            iconSize: 30,
                            onPressed: () =>
                                s.setHijriOffset(s.hijriOffset + 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Card(
                  children: [
                    _sectionTitle(context, tx('Ses ve Titreşim')),
                    ListTile(
                      leading: const Icon(Icons.speed_rounded, size: 32),
                      title: Text(tx('Okuma Hızı')),
                      subtitle: Text(s.readingSpeed.label),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _choose<ReadingSpeed>(
                        context,
                        title: tx('Okuma Hızı'),
                        values: ReadingSpeed.values,
                        current: s.readingSpeed,
                        label: (v) => v.label,
                        onPick: s.setReadingSpeed,
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.vibration_rounded, size: 32),
                      title: Text(tx('Titreşim')),
                      value: s.vibrationOn,
                      onChanged: s.setVibration,
                    ),
                    ListTile(
                      leading: const Icon(Icons.touch_app_rounded, size: 32),
                      title: Text(tx('Titreşim Dilini Dene')),
                      subtitle: Text(tx('Rükû, secde, oturma, bitiş')),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, VibrationTestScreen()),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_up_rounded, size: 32),
                      title: Text(tx('Sesli Geri Bildirim')),
                      subtitle: Text(tx('Zikirmatik dokunuş sesi')),
                      value: s.soundFeedback,
                      onChanged: s.setSoundFeedback,
                    ),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.screen_lock_portrait_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Ekran kararsa ses devam etsin')),
                      subtitle: Text(
                        tx(
                          'Rehber sırasında kalıcı bir bildirim görünür. Bazı telefonlarda pil tasarrufu ayarından bu uygulamaya izin vermeniz gerekebilir.',
                        ),
                      ),
                      isThreeLine: true,
                      value: s.keepAudioScreenOff,
                      onChanged: s.setKeepAudioScreenOff,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.record_voice_over_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Ekran okuyucu zikir sayısını söylesin')),
                      subtitle: Text(switch (s.zikrAnnounce) {
                        ZikrAnnounce.everyTap => tx('Her dokunuşta'),
                        ZikrAnnounce.everyTen => tx('Her 10 zikirde'),
                        ZikrAnnounce.off => tx('Kapalı'),
                      }),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _choose<ZikrAnnounce>(
                        context,
                        title: tx('Zikir sayısını söyleme'),
                        values: ZikrAnnounce.values,
                        current: s.zikrAnnounce,
                        label: (v) => switch (v) {
                          ZikrAnnounce.everyTap => tx('Her dokunuşta'),
                          ZikrAnnounce.everyTen => tx('Her 10 zikirde'),
                          ZikrAnnounce.off => tx('Kapalı'),
                        },
                        onPick: s.setZikrAnnounce,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Card(
                  children: [
                    _sectionTitle(context, tx('Namaz Rehberi')),
                    ListTile(
                      leading: const Icon(Icons.menu_book_rounded, size: 32),
                      title: Text(tx('Mezhep ve Sure Tercihleri')),
                      subtitle: Text(
                        tx('{0} • {1} sure', [
                          s.madhab.label,
                          s.knownSurahs.length,
                        ]),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, MadhabSurahScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Card(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.info_rounded, size: 32),
                      title: Text(tx('Uygulama Hakkında')),
                      subtitle: Text(tx('Gizlilik, izinler, kaynaklar')),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, const AboutScreen()),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static void _push(BuildContext context, Widget w) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  static Widget _proTile(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
    Widget page, {
    bool lockedOpens = false,
  }) {
    final pro = context.premium.isPremium;
    return ListTile(
      leading: Icon(pro || lockedOpens ? icon : Icons.lock_rounded, size: 32),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right_rounded, size: 32),
      onTap: () => pro || lockedOpens
          ? _push(context, page)
          : _push(context, PremiumScreen()),
    );
  }

  static Widget _sectionTitle(BuildContext context, String t) => Container(
    alignment: Alignment.centerLeft,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    child: Semantics(
      header: true,
      child: Text(t, style: Theme.of(context).textTheme.titleLarge),
    ),
  );

  static Future<void> _choose<T>(
    BuildContext context, {
    required String title,
    required List<T> values,
    required T current,
    required String Function(T) label,
    required Future<void> Function(T) onPick,
  }) async {
    final v = await showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(title, style: Theme.of(c).textTheme.headlineSmall),
            const SizedBox(height: 12),
            for (final x in values) ...[
              ChoiceButton(
                label: label(x),
                selected: x == current,
                onTap: () => Navigator.pop(c, x),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
    if (v != null) await onPick(v);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
}

class _PremiumTile extends StatelessWidget {
  const _PremiumTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.secondary,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Icon(
                Icons.workspace_premium_rounded,
                size: 40,
                color: cs.onSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.premium.isPremium
                          ? tx('Pro Paket etkin')
                          : tx('Pro Pakete Geç'),
                      style: Theme.of(context).textTheme.headlineSmall!
                          .copyWith(color: cs.onSecondary),
                    ),
                    Text(
                      context.premium.isPremium
                          ? tx('Allah razı olsun, destek için teşekkürler')
                          : tx('Sanal imam, hatırlatma, kaza sayacı…'),
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium!.copyWith(color: cs.onSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 32,
                color: cs.onSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class VibrationTestScreen extends StatelessWidget {
  const VibrationTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final signals = [Signal.ruku, Signal.secde, Signal.transition, Signal.done];
    return Scaffold(
      appBar: AppBar(title: Text(tx('Titreşim Dili'))),
      body: SafeArea(
        child: FutureBuilder<bool>(
          future: NativeBridge.instance.hasVibrator(),
          builder: (context, snap) => ListView(
            padding: EdgeInsets.all(16),
            children: [
              if (snap.data == false)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: NoticeBox(
                    warning: true,
                    text: tx(
                      'Bu telefonda titreşim motoru bulunamadı. Rehberde geçişler ekranda büyük yazıyla gösterilir.',
                    ),
                  ),
                ),
              if (!context.settings.vibrationOn)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: NoticeBox(
                    warning: true,
                    text: tx(
                      'Titreşim ayarlardan kapalı. Deneme yine de çalışır.',
                    ),
                  ),
                ),
              for (final s in signals) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: Size.fromHeight(76),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () =>
                      NativeBridge.instance.vibrate(s, strong: true),
                  icon: Icon(Icons.vibration_rounded, size: 32),
                  label: Text(s.label),
                ),
                SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class MadhabSurahScreen extends StatelessWidget {
  const MadhabSurahScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.settings;
    return Scaffold(
      appBar: AppBar(title: Text(tx('Mezhep ve Sureler'))),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) => ListView(
            padding: EdgeInsets.all(16),
            children: [
              Text(
                tx('Mezhebiniz'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              SizedBox(height: 10),
              for (final m in Madhab.values) ...[
                ChoiceButton(
                  label: m.label,
                  selected: s.madhab == m,
                  onTap: () => s.setMadhab(m),
                ),
                SizedBox(height: 10),
              ],
              SizedBox(height: 14),
              Text(
                tx('Bildiğiniz sureler'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                tx('Rehber yalnızca seçtiğiniz sureleri kullanır.'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              for (final x in kSelectableSurahs)
                CheckboxListTile(
                  value: s.knownSurahs.contains(x),
                  onChanged: x == 'Fatiha'
                      ? null
                      : (v) {
                          final l = [...s.knownSurahs];
                          v! ? l.add(x) : l.remove(x);
                          s.setKnownSurahs(l);
                        },
                  title: Text(tx(x)),
                  subtitle: x == 'Fatiha'
                      ? Text(tx('Her namazda okunur'))
                      : null,
                  controlAffinity: ListTileControlAffinity.leading,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key, this.fromGuide = false});

  /// "İmamla Kıl"a basılarak gelindiyse üstte açıklama gösterilir.
  final bool fromGuide;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final store = context.premium;
    final perks = [
      (
        Icons.mosque_rounded,
        tx('Sanal İmam (Eller Serbest)'),
        tx(
          'Hafız Husarî Fatiha ve sureleri okur; rükû, secde ve oturuşlarda titreşimle yönlendirir. Ekran kararsa da devam eder.',
        ),
      ),
      (
        Icons.medication_rounded,
        tx('Namaz + İlaç Hatırlatma'),
        tx('Vakit girince ve ilaç saatinde bildirim.'),
      ),
      (
        Icons.calculate_rounded,
        tx('Kaza Namazı Otomatik Sayacı'),
        tx(
          'Kılınmayan vakitler kendiliğinden kazaya yazılır; geçmiş borç hesaplanır.',
        ),
      ),
      (
        Icons.elderly_rounded,
        tx('Büyüklerimiz Modu'),
        tx(
          'Çok büyük yazı, yalnızca en gerekli düğmeler; dokunulan her şey sesli okunur.',
        ),
      ),
      (
        Icons.block_rounded,
        tx('Reklamsız kullanım'),
        tx('Hiçbir ekranda reklam görünmez.'),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(tx('Pro Paket'))),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Icon(
                store.isPremium
                    ? Icons.verified_rounded
                    : Icons.workspace_premium_rounded,
                size: 72,
                color: cs.secondary,
              ),
              Text(
                store.isPremium ? tx('Pro Paket Etkin') : tx('Pro Paket'),
                textAlign: TextAlign.center,
                style: t.headlineMedium,
              ),
              if (!store.isPremium) ...[
                const SizedBox(height: 6),
                Text(
                  tx(
                    'Annenize, babanıza hediye edin; namazlarını kendi başlarına kılsınlar.',
                  ),
                  textAlign: TextAlign.center,
                  style: t.titleMedium,
                ),
              ],
              if (fromGuide && !store.isPremium) ...[
                const SizedBox(height: 12),
                NoticeBox(
                  icon: Icons.lock_rounded,
                  text: tx(
                    'İmamla Kıl (sanal imam) Pro pakete dahildir. Vakitler, zikirmatik, kıble, sesli dualar ve günlük namaz işaretleme ücretsizdir.',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              for (final p in perks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(p.$1, size: 34, color: cs.secondary),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.$2, style: t.titleLarge),
                            Text(p.$3, style: t.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              if (store.isPremium) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(72),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.check_rounded, size: 32),
                  label: Text(tx('Tamam')),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: NativeBridge.instance.openSubscriptions,
                  icon: const Icon(Icons.manage_accounts_rounded),
                  label: Text(tx('Aboneliği yönet / iptal et')),
                ),
              ] else ...[
                if (store.monthly == null && store.yearly == null)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(76),
                      backgroundColor: cs.secondary,
                      foregroundColor: cs.onSecondary,
                      textStyle: t.headlineSmall,
                    ),
                    onPressed: store.busy ? null : () => store.buy(null),
                    child: Text(tx('Pro Paketi Satın Al')),
                  ),
                if (store.yearly != null)
                  _PlanCard(
                    plan: store.yearly!,
                    monthly: store.monthly,
                    busy: store.busy,
                    highlight: true,
                    onBuy: () => store.buy(store.yearly),
                  ),
                if (store.monthly != null) ...[
                  const SizedBox(height: 12),
                  _PlanCard(
                    plan: store.monthly!,
                    busy: store.busy,
                    onBuy: () => store.buy(store.monthly),
                  ),
                ],
                const SizedBox(height: 12),
                NoticeBox(
                  icon: Icons.verified_user_rounded,
                  text: tx(
                    'İstediğiniz zaman Google Play\'den iptal edebilirsiniz. Ücretsiz deneme bitmeden iptal ederseniz hiç ücret alınmaz; deneme bitmeden bir gün önce size bildirimle hatırlatırız.',
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tx(
                    'Google Play aile paylaşımıyla bir abonelik ailenizde 6 kişiye kadar geçerli.',
                  ),
                  textAlign: TextAlign.center,
                  style: t.bodyMedium,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: store.busy ? null : store.restore,
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(tx('Satın Alımı Geri Yükle')),
                ),
              ],
              if (store.message != null) ...[
                const SizedBox(height: 14),
                NoticeBox(text: store.message!),
              ],
              const SizedBox(height: 14),
              Text(
                tx('Ödeme Google Play üzerinden yapılır.'),
                textAlign: TextAlign.center,
                style: t.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bir abonelik seçeneği: fiyat, deneme, ilk ay indirimi, günlük maliyet.
class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.busy,
    required this.onBuy,
    this.monthly,
    this.highlight = false,
  });

  final PlanOffer plan;
  final PlanOffer? monthly;
  final bool busy;
  final bool highlight;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final symbol = plan.price.replaceAll(RegExp(r'[\d.,\s\u00a0]'), '');
    final perDay = plan.perDay.toStringAsFixed(2);
    final perDayText =
        I18n.lang == AppLang.tr ||
            I18n.lang == AppLang.de ||
            I18n.lang == AppLang.fr ||
            I18n.lang == AppLang.ru
        ? perDay.replaceAll('.', ',')
        : perDay;
    final then = plan.yearly
        ? tx('Sonra yılda {0}', [plan.price])
        : plan.introPrice != null
        ? tx('Sonra ilk ay {0}, ardından ayda {1}', [
            plan.introPrice,
            plan.price,
          ])
        : tx('Sonra ayda {0}', [plan.price]);
    int? freeMonths;
    final m = monthly;
    if (plan.yearly && m != null && m.priceMicros > 0) {
      final f = (12 - plan.priceMicros / m.priceMicros).round();
      if (f >= 1) freeMonths = f;
    }
    return Card(
      color: highlight ? cs.secondaryContainer : cs.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: highlight ? cs.secondary : cs.outlineVariant,
          width: highlight ? 2.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              plan.yearly ? tx('Yıllık') : tx('Aylık'),
              style: t.headlineSmall,
            ),
            if (freeMonths != null)
              Text(
                tx('Aylığa göre {0} ay bedava', [freeMonths]),
                style: t.titleMedium!.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 4),
            if (plan.trialDays > 0)
              Text(
                tx('İlk {0} gün ücretsiz', [plan.trialDays]),
                style: t.titleLarge,
              ),
            Text(then, style: t.titleMedium),
            Text(
              tx('Günde {0}{1} — bir simitten ucuz', [perDayText, symbol]),
              style: t.bodyMedium,
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                backgroundColor: highlight ? cs.secondary : null,
                foregroundColor: highlight ? cs.onSecondary : null,
                textStyle: t.titleLarge,
              ),
              onPressed: busy ? null : onBuy,
              child: busy
                  ? const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    )
                  : Text(
                      plan.trialDays > 0
                          ? tx('{0} gün ücretsiz dene', [plan.trialDays])
                          : tx('Abone ol'),
                      textAlign: TextAlign.center,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget h(String s) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Semantics(header: true, child: Text(s, style: t.titleLarge)),
    );
    Widget p(String s) => Text(s, style: t.bodyLarge);
    return Scaffold(
      appBar: AppBar(title: Text(tx('Hakkında'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(tx('Sesli İmam'), style: t.headlineMedium),
            p(tx('Sürüm {0}', ['0.8.1'])),
            h(tx('Namaz vakitleri')),
            p(kMethodDescription),
            h(tx('Namaz rehberi')),
            p(
              tx(
                'Rehber bir öğrenme ve eşlik aracıdır; cemaat imamının yerine geçmez. Namaz akışları, niyetler ve okunuşlar uygulamanın imamı tarafından hazırlanıp kontrol edilmiştir.',
              ),
            ),
            h(tx('Gizlilik')),
            p(
              tx(
                'Hesap açmanız gerekmez. Ayarlarınız, zikir sayılarınız ve konumunuz yalnızca telefonunuzda saklanır; hiçbir sunucuya gönderilmez.',
              ),
            ),
            h(tx('Reklam')),
            p(
              tx(
                'Kıble + Dua ve Profil ekranlarının en altında küçük bir reklam alanı (Google AdMob) vardır; Pro Paket ile kalkar. Vakit ekranında, zikirmatikte ve namaz rehberinde reklam gösterilmez. Reklam hizmeti cihazın reklam kimliğini kullanabilir.',
              ),
            ),
            h(tx('Sesli dualar')),
            p(
              tx(
                'Sûreler ve Kur\'an\'dan dualar: Hafız Mahmud Halil el-Husarî (EveryAyah.com). Niyetler, tekbirler, tesbihler ve namaz duaları: uygulamanın hocalarının kendi sesi. Arapça metin: Tanzil. Meal: Diyanet İşleri Başkanlığı. Ses dosyaları uygulamanın içindedir, internetsiz çalışır.',
              ),
            ),
            h(tx('İzinler')),
            p(
              tx(
                '• İnternet: reklam alanı ve Google Play satın alma için.\n• Konum: yalnızca "Konumumu Kullan" derseniz, vakit ve kıble hesabı için.\n• Bildirim: namaz rehberi sırasında "Durdur" düğmeli kalıcı bildirim için.\n• Titreşim: zikir ve rehber işaretleri için.\n• Ön plan hizmeti: ekran kararınca rehberin devam etmesi için.',
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: NativeBridge.instance.openAppSettings,
              icon: const Icon(Icons.settings_applications_rounded),
              label: Text(tx('Telefon izin ayarlarını aç')),
            ),
          ],
        ),
      ),
    );
  }
}
