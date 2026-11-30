import '../../core/i18n.dart';
import 'package:flutter/material.dart';

import '../../core/native.dart';
import '../../core/place.dart';
import '../../core/prayer_times.dart';
import '../../core/settings.dart';
import '../../core/vibration_patterns.dart';
import '../app_scope.dart';
import '../widgets.dart';
import 'city_picker_screen.dart';
import 'language_screen.dart';
import 'pro_screens.dart';
import 'voice_screen.dart';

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
                    ListTile(
                      leading: const Icon(
                        Icons.record_voice_over_rounded,
                        size: 32,
                      ),
                      title: Text(tx('Hoca Sesi')),
                      subtitle: Text(
                        s.ttsVoice.isEmpty ? tx('Otomatik') : tx('Seçili ses'),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        size: 32,
                      ),
                      onTap: () => _push(context, const VoiceScreen()),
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
        Icons.notifications_active_rounded,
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
      (
        Icons.all_inclusive_rounded,
        tx('Tek seferlik ödeme'),
        tx('Abonelik yok. Aynı Google hesabıyla yeni telefonda da geçerli.'),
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
                size: 80,
                color: cs.secondary,
              ),
              Text(
                store.isPremium ? tx('Pro Paket Etkin') : tx('Pro Paket'),
                textAlign: TextAlign.center,
                style: t.headlineMedium,
              ),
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
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(p.$1, size: 36, color: cs.secondary),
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
              const SizedBox(height: 16),
              if (store.isPremium)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(72),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.check_rounded, size: 32),
                  label: Text(tx('Tamam')),
                )
              else ...[
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(80),
                    backgroundColor: cs.secondary,
                    foregroundColor: cs.onSecondary,
                    textStyle: t.headlineSmall,
                  ),
                  onPressed: store.busy ? null : store.buy,
                  child: store.busy
                      ? const SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Text(
                          store.product == null
                              ? tx('Pro Paketi Satın Al')
                              : tx('Pro Paketi Al — {0}', [
                                  store.product!.price,
                                ]),
                          textAlign: TextAlign.center,
                        ),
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
            Text(tx('Namaz Asistanı'), style: t.headlineMedium),
            p(tx('Sürüm {0}', ['0.5.0'])),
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
