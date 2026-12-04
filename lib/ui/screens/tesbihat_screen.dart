import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/audio.dart';
import '../../core/i18n.dart';
import '../../core/native.dart';
import '../../core/quran.dart';
import '../../core/settings.dart';
import '../../core/vibration_patterns.dart';
import '../app_scope.dart';

/// Namazdan sonra tesbihat: hocanın sesiyle sırayla okunur, sayılar ekranda
/// büyük görünür. Kullanıcının dokunması gerekmez.
class TesbihatItem {
  const TesbihatItem(this.text, this.meaning, this.audio, this.count);
  final String text;
  final String meaning;
  final String audio;
  final int count;
}

List<TesbihatItem> tesbihatItems() => [
  TesbihatItem(
    tx('Estağfirullah'),
    tx('Allah\'tan bağışlanma dilerim.'),
    'content/audio/hoca/tesbihat_estagfirullah.mp3',
    3,
  ),
  TesbihatItem(
    tx(
      'Allâhümme entesselâm ve minkesselâm, tebârekte yâ zel-celâli vel-ikrâm',
    ),
    tx(
      'Allah\'ım! Sen selamsın, selamet sendendir. Ey celal ve ikram sahibi, sen ne yücesin.',
    ),
    'content/audio/hoca/tesbihat_entesselam.mp3',
    1,
  ),
  TesbihatItem(
    tx('Âyetü\'l-Kürsî'),
    tx('Bakara Suresi, 255. ayet'),
    'content/audio/husary/002255.mp3',
    1,
  ),
  TesbihatItem(
    tx('Sübhânallah'),
    tx('Allah her türlü eksiklikten uzaktır.'),
    'content/audio/hoca/tesbihat_subhanallah.mp3',
    33,
  ),
  TesbihatItem(
    tx('Elhamdülillah'),
    tx('Hamd Allah\'a mahsustur.'),
    'content/audio/hoca/tesbihat_elhamdulillah.mp3',
    33,
  ),
  TesbihatItem(
    tx('Allâhu Ekber'),
    tx('Allah en büyüktür.'),
    'content/audio/hoca/tesbihat_allahuekber.mp3',
    33,
  ),
  TesbihatItem(
    tx(
      'Lâ ilâhe illallâhu vahdehû lâ şerîke leh, lehül-mülkü ve lehül-hamdü ve hüve alâ külli şey\'in kadîr',
    ),
    tx(
      'Allah\'tan başka ilah yoktur; O tektir, ortağı yoktur. Mülk O\'nundur, hamd O\'na mahsustur. O her şeye kadirdir.',
    ),
    'content/audio/hoca/tesbihat_tevhid.mp3',
    1,
  ),
];

class TesbihatScreen extends StatefulWidget {
  const TesbihatScreen({super.key});

  @override
  State<TesbihatScreen> createState() => _TesbihatScreenState();
}

class _TesbihatScreenState extends State<TesbihatScreen> {
  final items = tesbihatItems();
  int step = 0;
  int count = 0;
  bool finished = false;
  bool _stopped = false;
  String? _ayetulKursi;

  int get _total => items.fold(0, (a, b) => a + b.count);
  int get _doneCount => items.take(step).fold(0, (a, b) => a + b.count) + count;

  @override
  void initState() {
    super.initState();
    Quran.instance.ayahs(2).then((a) {
      if (mounted) setState(() => _ayetulKursi = a[254].$1);
    });
    NativeBridge.instance.keepScreenOn(true); // yöntem işleyicisini de kurar
    _run();
  }

  Future<void> _run() async {
    final s = context.settingsRead;
    final rate = s.readingSpeed.hocaRate;
    await Future<void>.delayed(const Duration(milliseconds: 800));
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      if (_stopped || !mounted) return;
      setState(() {
        step = i;
        count = 0;
      });
      for (var c = 1; c <= it.count; c++) {
        if (_stopped || !mounted) return;
        setState(() => count = c);
        // Sayılan kısa kelimeler doğal hızında okunur; hızlandırınca
        // "Sübhânallah" gibi kısa kayıtlar bozuk duyuluyor.
        final ok = await AssetAudio.instance.play([
          it.audio,
        ], speed: it.count > 1 ? 1.0 : rate);
        if (!ok) {
          // Ses yoksa (sessiz telefon vb.) sayım yine ilerlesin.
          await Future<void>.delayed(const Duration(milliseconds: 900));
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (it.count > 1 && s.vibrationOn) {
        NativeBridge.instance.vibrate(Signal.transition);
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (!mounted || _stopped) return;
    if (s.vibrationOn) NativeBridge.instance.vibrate(Signal.done);
    setState(() => finished = true);
  }

  void _stop() {
    _stopped = true;
    AssetAudio.instance.stop();
  }

  @override
  void dispose() {
    _stop();
    NativeBridge.instance.keepScreenOn(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final it = items[step];
    return Scaffold(
      backgroundColor: cs.primary,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                tx('Tesbihat'),
                style: t.titleLarge!.copyWith(color: cs.onPrimary),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: finished ? 1 : _doneCount / _total,
                  minHeight: 12,
                  color: cs.secondary,
                  backgroundColor: cs.onPrimary.withValues(alpha: .2),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: finished ? _end(t, cs) : _current(it, t, cs),
                  ),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(72),
                  backgroundColor: finished ? cs.secondary : cs.surface,
                  foregroundColor: finished ? cs.onSecondary : cs.onSurface,
                ),
                onPressed: () {
                  _stop();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                },
                icon: Icon(
                  finished ? Icons.home_rounded : Icons.stop_circle_rounded,
                  size: 34,
                ),
                label: Text(finished ? tx('Ana Sayfaya Dön') : tx('Durdur')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _current(TesbihatItem it, TextTheme t, ColorScheme cs) {
    final kursi = it.audio.endsWith('002255.mp3') ? _ayetulKursi : null;
    return Column(
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            it.text,
            textAlign: TextAlign.center,
            style: t.displaySmall!.copyWith(
              color: cs.onPrimary,
              fontSize: it.text.length > 40 ? 28 : 44,
            ),
          ),
        ),
        if (kursi != null) ...[
          const SizedBox(height: 12),
          Text(
            kursi,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 24,
              height: 2,
              color: cs.onPrimary,
            ),
          ),
        ],
        if (it.count > 1) ...[
          const SizedBox(height: 16),
          Text(
            '$count / ${it.count}',
            style: t.displayLarge!.copyWith(
              color: cs.secondary,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          it.meaning,
          textAlign: TextAlign.center,
          style: t.titleLarge!.copyWith(color: cs.onPrimary, height: 1.4),
        ),
      ],
    );
  }

  Widget _end(TextTheme t, ColorScheme cs) => Column(
    children: [
      Icon(Icons.front_hand_rounded, size: 110, color: cs.secondary),
      const SizedBox(height: 16),
      Text(
        tx('Tesbihat bitti'),
        textAlign: TextAlign.center,
        style: t.headlineLarge!.copyWith(color: cs.onPrimary),
      ),
      const SizedBox(height: 8),
      Text(
        tx('Ellerinizi açıp dua edebilirsiniz.'),
        textAlign: TextAlign.center,
        style: t.headlineSmall!.copyWith(color: cs.onPrimary),
      ),
    ],
  );
}
