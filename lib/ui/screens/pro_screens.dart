import '../../core/home_widget.dart';
import '../../core/hijri.dart';
import 'quran_screens.dart';
import '../../core/i18n.dart';
import 'package:flutter/material.dart';

import '../../core/place.dart';
import '../../core/prayer_log.dart';
import '../../core/prayer_times.dart';
import '../../core/reminders.dart';
import '../../core/settings.dart';
import '../app_scope.dart';
import '../widgets.dart';
import '../../core/audio.dart';
import '../../core/native.dart';
import 'dua_screens.dart' show SpeakerButton;
import 'guide_screens.dart';
import 'profile_screen.dart' show PremiumScreen;
import 'zikr_screen.dart';

/// Pro özelliği açmak için: Pro ise sayfayı, değilse Pro ekranını aç.
void openPro(BuildContext context, Widget page) {
  final owned = context.premium.isPremium;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => owned ? page : PremiumScreen(fromGuide: false),
    ),
  );
}

/// Bugünün yerel (konum saati) tarih anahtarı ve vakitleri.
({String day, PrayerTimes? times, DateTime now}) todayInfo(Place? place) {
  if (place == null) {
    final n = DateTime.now();
    return (day: PrayerLog.dayKey(n), times: null, now: n);
  }
  final now = place.nowLocal();
  final t = PrayerTimes.calculate(
    latitude: place.lat,
    longitude: place.lng,
    date: now,
    utcOffset: place.utcOffset,
  );
  return (day: PrayerLog.dayKey(now), times: t, now: now);
}

// ---------------------------------------------------------------------------
// Bugün kıldıklarım (ücretsiz)

class TodayMarksCard extends StatelessWidget {
  const TodayMarksCard({super.key, this.big = false});

  /// Büyüklerimiz Modu'nda daha büyük.
  final bool big;

  @override
  Widget build(BuildContext context) {
    final log = context.log;
    final s = context.settings;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([log, s]),
      builder: (context, _) {
        final info = todayInfo(placeFromSettings(s));
        return Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(tx('Bugün kıldıklarım'), style: t.titleLarge),
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = big ? 2 : (c.maxWidth > 560 ? 5 : 3);
                    const gap = 8.0;
                    final w = (c.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final f in Farz.values)
                          SizedBox(
                            width: w,
                            child: _MarkButton(
                              farz: f,
                              marked: log.isMarked(info.day, f),
                              started:
                                  info.times == null ||
                                  !info.times![f.start].isAfter(info.now),
                              big: big,
                              onTap: () => log.setMarked(
                                info.day,
                                f,
                                !log.isMarked(info.day, f),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MarkButton extends StatelessWidget {
  const _MarkButton({
    required this.farz,
    required this.marked,
    required this.started,
    required this.onTap,
    this.big = false,
  });

  final Farz farz;
  final bool marked;
  final bool started;
  final bool big;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final fg = marked ? cs.onPrimary : cs.onSurface;
    return Semantics(
      button: true,
      checked: marked,
      label:
          '${farz.label}${marked ? tx(', kılındı') : (started ? tx(', kılmadım') : tx(', vakti henüz girmedi'))}',
      excludeSemantics: true,
      child: Material(
        color: marked ? cs.primary : cs.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: started || marked ? onTap : null,
          child: Container(
            constraints: BoxConstraints(minHeight: big ? 96 : 70),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: marked ? cs.secondary : cs.outlineVariant,
                width: marked ? 3 : 1.5,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  marked
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: big ? 40 : 30,
                  color: marked
                      ? cs.secondary
                      : fg.withValues(alpha: started ? 1 : .35),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    farz.label,
                    style: (big ? t.headlineSmall : t.titleMedium)!.copyWith(
                      color: fg.withValues(alpha: started || marked ? 1 : .45),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kaza Namazı Otomatik Sayacı (Pro)

class KazaScreen extends StatelessWidget {
  const KazaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final log = context.log;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tx('Kaza Sayacı'))),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: log,
          builder: (context, _) {
            final hanefi = context.settings.madhab == Madhab.hanefi;
            final keys = kKazaKeys.where((k) => k != 'vitir' || hanefi);
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    children: [
                      Text(
                        tx('Toplam kaza borcu'),
                        style: t.titleMedium!.copyWith(color: cs.onPrimary),
                      ),
                      Text(
                        '${log.kazaTotal}',
                        style: t.displaySmall!.copyWith(
                          color: cs.secondary,
                          fontSize: 54,
                        ),
                      ),
                      Text(
                        'vakit',
                        style: t.titleMedium!.copyWith(color: cs.onPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                NoticeBox(
                  icon: Icons.autorenew_rounded,
                  text: tx(
                    'Otomatik sayım açık: Bir vaktin süresi çıktığında Ana Sayfa\'daki "Bugün kıldıklarım" bölümünde işaretlenmemişse kazaya eklenir. Sonradan "kıldım" derseniz geri düşülür.',
                  ),
                ),
                const SizedBox(height: 12),
                for (final k in keys)
                  Card(
                    color: cs.surfaceContainerHigh,
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(kazaLabel(k), style: t.titleLarge),
                                Text(
                                  tx('{0} kaza', [log.kaza[k]]),
                                  style: t.headlineSmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: tx('{0} kazası ekle', [kazaLabel(k)]),
                            iconSize: 30,
                            onPressed: () => log.addOne(k),
                            icon: const Icon(Icons.add_rounded),
                          ),
                          const SizedBox(width: 4),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(110, 64),
                            ),
                            onPressed: (log.kaza[k] ?? 0) > 0
                                ? () => log.payOne(k)
                                : null,
                            child: Text(tx('Kıldım')),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _addDebt(context, hanefi),
                  icon: const Icon(Icons.history_rounded),
                  label: Text(tx('Geçmiş borcu hesapla')),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: () async {
                    if (await confirmDialog(
                      context,
                      title: tx('Sayaçlar sıfırlansın mı?'),
                      message: tx('Tüm kaza sayıları 0 olacak.'),
                      yes: tx('Sıfırla'),
                    )) {
                      await log.resetKaza();
                    }
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: Text(tx('Sayaçları sıfırla')),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _addDebt(BuildContext context, bool hanefi) async {
    final years = TextEditingController();
    final months = TextEditingController();
    final r = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx('Geçmiş borç')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tx(
                  'Namaz kılmadığınız süreyi yazın. Her vakte bu kadar gün eklenir{0}.',
                  [hanefi ? tx(' (vitir dahil)') : ''],
                ),
                style: Theme.of(c).textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: years,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tx('Yıl')),
                style: Theme.of(c).textTheme.titleLarge,
              ),
              TextField(
                controller: months,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tx('Ay')),
                style: Theme.of(c).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(c),
            child: Text(tx('Vazgeç')),
          ),
          FilledButton(
            onPressed: () {
              final y = int.tryParse(years.text.trim()) ?? 0;
              final m = int.tryParse(months.text.trim()) ?? 0;
              Navigator.pop(c, (y * 365 + m * 30).clamp(0, 365 * 80));
            },
            child: Text(tx('Ekle')),
          ),
        ],
      ),
    );
    if (r != null && r > 0 && context.mounted) {
      await context.log.addDebtDays(r, includeVitir: hanefi);
    }
  }
}

// ---------------------------------------------------------------------------
// Namaz + İlaç Hatırlatma (Pro)

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key, this.medicinesOnly = false});

  /// true: yalnızca ilaç ekleme / alarm ekranı ("İlaçlarım").
  final bool medicinesOnly;

  Future<void> _apply(BuildContext context) async {
    final scope = context.scopeRead;
    await scope.reminders.save();
    await ReminderScheduler.instance.reschedule(
      r: scope.reminders,
      place: placeFromSettings(scope.settings),
      enabled: scope.premium.isPremium,
      trialEndUtc: scope.premium.trialEndUtc,
      hijriOffset: scope.settings.hijriOffset,
    );
    WidgetSync.instance.push();
  }

  @override
  Widget build(BuildContext context) {
    final r = context.reminders;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(medicinesOnly ? tx('İlaçlarım') : tx('Hatırlatmalar')),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: r,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!medicinesOnly)
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(
                          Icons.notifications_active_rounded,
                          size: 32,
                        ),
                        title: Text(tx('Namaz vakti bildirimi')),
                        value: r.prayerOn,
                        onChanged: (v) async {
                          r.prayerOn = v;
                          if (v) {
                            await ReminderScheduler.instance
                                .requestPermissions();
                          }
                          if (context.mounted) await _apply(context);
                        },
                      ),
                      if (r.prayerOn) ...[
                        for (final p in PrayerName.values)
                          CheckboxListTile(
                            value: r.prayers.contains(p),
                            title: Text(
                              p.isPrayer ? p.label : tx('Güneş (doğuş)'),
                            ),
                            controlAffinity: ListTileControlAffinity.leading,
                            onChanged: (v) {
                              v! ? r.prayers.add(p) : r.prayers.remove(p);
                              _apply(context);
                            },
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(tx('Ne zaman?'), style: t.titleMedium),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final m in const [0, 10, 15, 30])
                                    ChoiceChip(
                                      label: Text(
                                        m == 0
                                            ? tx('Vakit girince')
                                            : tx('{0} dk önce', [m]),
                                        style: t.titleSmall,
                                      ),
                                      selected: r.minutesBefore == m,
                                      onSelected: (_) {
                                        r.minutesBefore = m;
                                        _apply(context);
                                      },
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              if (r.prayerOn && !medicinesOnly) ...[
                const SizedBox(height: 12),
                _EzanPicker(r: r, onChanged: () => _apply(context)),
              ],
              if (!medicinesOnly) ...[
                const SizedBox(height: 12),
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Icons.nightlight_round, size: 32),
                        title: Text(tx('Kandil ve bayram hatırlatması')),
                        subtitle: Text(tx('Mübarek gün ve geceler')),
                        value: r.holyOn,
                        onChanged: (v) {
                          r.holyOn = v;
                          _apply(context);
                        },
                      ),
                      SwitchListTile(
                        secondary: const Icon(
                          Icons.free_breakfast_rounded,
                          size: 32,
                        ),
                        title: Text(tx('Sahur hatırlatması')),
                        subtitle: Text(tx('Yalnızca Ramazan\'da')),
                        value: r.sahurOn,
                        onChanged: (v) {
                          r.sahurOn = v;
                          _apply(context);
                        },
                      ),
                      if (r.sahurOn)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final m in const [30, 45, 60, 90])
                                ChoiceChip(
                                  label: Text(
                                    tx('İmsaktan {0} dk önce', [m]),
                                    style: t.titleSmall,
                                  ),
                                  selected: r.sahurMinutes == m,
                                  onSelected: (_) {
                                    r.sahurMinutes = m;
                                    _apply(context);
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (!medicinesOnly) ...[
                const SizedBox(height: 12),
                _NotificationCheck(r: r),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  const Icon(Icons.medication_rounded, size: 32),
                  const SizedBox(width: 8),
                  Text(tx('İlaçlarım'), style: t.titleLarge),
                ],
              ),
              const SizedBox(height: 6),
              if (r.medicines.isEmpty)
                Text(
                  tx(
                    'Henüz ilaç eklenmedi. İlaç adları yalnızca bu telefonda saklanır.',
                  ),
                  style: t.bodyMedium,
                ),
              for (final m in r.medicines)
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  child: ListTile(
                    minTileHeight: 72,
                    title: Text(m.name),
                    subtitle: Text(m.times.join('  •  ')),
                    trailing: IconButton(
                      tooltip: tx('{0} sil', [m.name]),
                      iconSize: 30,
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
                        if (await confirmDialog(
                          context,
                          title: tx('İlaç silinsin mi?'),
                          message: tx('{0} hatırlatmaları kaldırılacak.', [
                            m.name,
                          ]),
                          yes: tx('Sil'),
                        )) {
                          r.medicines.remove(m);
                          if (context.mounted) await _apply(context);
                        }
                      },
                    ),
                    onTap: () => _editMedicine(context, m),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(68),
                ),
                onPressed: () => _editMedicine(context, null),
                icon: const Icon(Icons.add_rounded, size: 30),
                label: Text(tx('İlaç Ekle')),
              ),
              if (medicinesOnly) ...[
                const SizedBox(height: 14),
                _NotificationCheck(r: r),
              ],
              const SizedBox(height: 14),
              NoticeBox(
                text: tx(
                  'Hatırlatmalar 14 gün ileriye kurulur ve uygulamayı her açtığınızda yenilenir. Bazı telefonlarda pil tasarrufu ayarından bu uygulamaya izin vermeniz gerekebilir.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editMedicine(BuildContext context, Medicine? m) async {
    final r = context.scopeRead.reminders;
    final name = TextEditingController(text: m?.name ?? '');
    final times = [...?m?.times];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(m == null ? tx('İlaç ekle') : tx('İlacı düzenle')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  autofocus: m == null,
                  textCapitalization: TextCapitalization.sentences,
                  style: Theme.of(c).textTheme.titleLarge,
                  decoration: InputDecoration(
                    labelText: tx('İlaç adı (ör. Tansiyon ilacı)'),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tm in times)
                      InputChip(
                        label: Text(
                          tm,
                          style: Theme.of(c).textTheme.titleMedium,
                        ),
                        onDeleted: () => set(() => times.remove(tm)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: c,
                      initialTime: const TimeOfDay(hour: 9, minute: 0),
                      builder: (c, child) => MediaQuery(
                        data: MediaQuery.of(
                          c,
                        ).copyWith(alwaysUse24HourFormat: true),
                        child: child!,
                      ),
                    );
                    if (picked != null) {
                      final s =
                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                      if (!times.contains(s)) set(() => (times..add(s)).sort());
                    }
                  },
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(tx('Saat ekle')),
                ),
              ],
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tx('Vazgeç')),
            ),
            FilledButton(
              onPressed: name.text.trim().isEmpty || times.isEmpty
                  ? null
                  : () => Navigator.pop(c, true),
              child: Text(tx('Kaydet')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    if (m == null) {
      r.medicines.add(
        Medicine(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: name.text.trim(),
          times: times,
        ),
      );
    } else {
      m.name = name.text.trim();
      m.times = times;
    }
    await ReminderScheduler.instance.requestPermissions();
    if (context.mounted) await _apply(context);
  }
}

// ---------------------------------------------------------------------------
// Büyüklerimiz Modu (Pro): sade ve çok büyük ana ekran

class NineHome extends StatelessWidget {
  const NineHome({super.key, required this.onExit});

  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final s = context.settings;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(
          (mq.textScaler.scale(1) * 1.2).clamp(1.0, 2.4),
        ),
      ),
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: s,
            builder: (context, _) {
              final place = placeFromSettings(s);
              String headline = tx('Şehrinizi seçin');
              String sub = '';
              String hijri = '';
              if (place != null) {
                final now = place.nowLocal();
                final today = PrayerTimes.calculate(
                  latitude: place.lat,
                  longitude: place.lng,
                  date: now,
                  utcOffset: place.utcOffset,
                );
                final tomorrow = PrayerTimes.calculate(
                  latitude: place.lat,
                  longitude: place.lng,
                  date: now.add(const Duration(days: 1)),
                  utcOffset: place.utcOffset,
                );
                final n = findNextPrayer(
                  today: today,
                  tomorrow: tomorrow,
                  nowLocal: now,
                );
                final ram = isRamadanOn(n.time, offset: s.hijriOffset);
                headline =
                    '${n.name.dativeR(ram)} ${formatRemaining(n.remaining)}';
                sub = '${place.name} • ${n.name.labelR(ram)} ${hhmm(n.time)}';
                final h = HDate.of(now, offset: s.hijriOffset);
                final holy = holyDayOn(now, offset: s.hijriOffset);
                hijri = [h.text, ?holy?.kind.todayLine].join('\n');
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              headline,
                              style: t.headlineLarge!.copyWith(
                                color: cs.secondary,
                              ),
                            ),
                          ),
                          if (sub.isNotEmpty)
                            Text(
                              sub,
                              textAlign: TextAlign.center,
                              style: t.titleLarge!.copyWith(
                                color: cs.onPrimary,
                              ),
                            ),
                          if (hijri.isNotEmpty)
                            Text(
                              hijri,
                              textAlign: TextAlign.center,
                              style: t.titleMedium!.copyWith(
                                color: cs.secondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const TodayMarksCard(big: true),
                  const SizedBox(height: 16),
                  BigActionButton(
                    icon: Icons.mosque_rounded,
                    label: tx('İmamla Kıl'),
                    gold: true,
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const GuideSelectScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BigActionButton(
                    icon: Icons.adjust_rounded,
                    label: tx('Zikirmatik'),
                    onPressed: () => Navigator.of(
                      context,
                    ).push(MaterialPageRoute(builder: (_) => ZikrScreen())),
                  ),
                  const SizedBox(height: 12),
                  BigActionButton(
                    icon: Icons.menu_book_rounded,
                    label: tx('Kur\'an-ı Kerim'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const QuranListScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Center(
                    child: TextButton.icon(
                      onPressed: onExit,
                      icon: const Icon(Icons.settings_rounded),
                      label: Text(tx('Ayarlar ve normal görünüm')),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Vakit bildiriminde çalacak ses (uygulama içinde, internetsiz).
class _EzanPicker extends StatefulWidget {
  const _EzanPicker({required this.r, required this.onChanged});
  final ReminderSettings r;
  final VoidCallback onChanged;

  @override
  State<_EzanPicker> createState() => _EzanPickerState();
}

class _EzanPickerState extends State<_EzanPicker> {
  String? playing;

  Future<void> _preview(String key, String raw) async {
    if (playing == key) {
      await AssetAudio.instance.stop();
      setState(() => playing = null);
      return;
    }
    NativeBridge.instance;
    setState(() => playing = key);
    await AssetAudio.instance.play(['raw:$raw']);
    if (mounted && playing == key) setState(() => playing = null);
  }

  @override
  void dispose() {
    if (playing != null) AssetAudio.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Card(
      color: cs.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tx('Vakit girince çalacak ses'), style: t.titleLarge),
            const SizedBox(height: 6),
            for (final e in ReminderScheduler.ezanOptions.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: ChoiceButton(
                        label: e.value.$1,
                        selected: widget.r.ezanSound == e.key,
                        onTap: () {
                          widget.r.ezanSound = e.key;
                          widget.onChanged();
                        },
                      ),
                    ),
                    if (e.value.$2 != null) ...[
                      const SizedBox(width: 10),
                      SpeakerButton(
                        playing: playing == e.key,
                        enabled: true,
                        label: e.value.$1,
                        onPressed: () => _preview(e.key, e.value.$2!),
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 6),
            Text(
              tx(
                'Ezan tam çalar; susturmak için bildirimi kaydırın. İlaç hatırlatmaları ezanla değil, kısa bildirim sesiyle gelir.',
              ),
              style: t.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// Bildirimlerin gerçekten çalıştığını denetleme.
class _NotificationCheck extends StatefulWidget {
  const _NotificationCheck({required this.r});
  final ReminderSettings r;

  @override
  State<_NotificationCheck> createState() => _NotificationCheckState();
}

class _NotificationCheckState extends State<_NotificationCheck> {
  String? msg;

  Future<void> _run(Future<String?> Function() f, String ok) async {
    await ReminderScheduler.instance.requestPermissions();
    final m = await f();
    if (mounted) setState(() => msg = m ?? ok);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tx('Bildirimler çalışıyor mu?'), style: t.titleLarge),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => _run(
                () => ReminderScheduler.instance.showTest(widget.r),
                tx('Deneme bildirimi gönderildi.'),
              ),
              icon: const Icon(Icons.notifications_rounded),
              label: Text(tx('Şimdi deneme bildirimi')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _run(
                () => ReminderScheduler.instance.scheduleTest(widget.r),
                tx('1 dakika sonra bildirim gelecek. Ekranı kapatıp bekleyin.'),
              ),
              icon: const Icon(Icons.timer_rounded),
              label: Text(tx('1 dakika sonra dene')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: NativeBridge.instance.openBatterySettings,
              icon: const Icon(Icons.battery_saver_rounded),
              label: Text(tx('Pil tasarrufunu kapat')),
            ),
            if (msg != null) ...[
              const SizedBox(height: 10),
              NoticeBox(text: msg!),
            ],
            const SizedBox(height: 8),
            Text(
              tx(
                'Xiaomi, Oppo, Huawei gibi telefonlarda "Pil tasarrufunu kapat" ile bu uygulamaya "Kısıtlama yok" seçin; yoksa bildirimler gecikebilir.',
              ),
              style: t.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
