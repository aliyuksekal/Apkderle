import 'package:flutter/material.dart';

import '../../core/i18n.dart';
import '../../core/quran.dart';
import '../../core/settings.dart';
import '../app_scope.dart';

/// Sure listesi. En üstte "Kaldığınız yer".
class QuranListScreen extends StatefulWidget {
  const QuranListScreen({super.key});

  @override
  State<QuranListScreen> createState() => _QuranListScreenState();
}

class _QuranListScreenState extends State<QuranListScreen> {
  late final Future<List<Surah>> _list = Quran.instance.surahs();

  void _open(Surah s, {int ayah = 1}) => Navigator.of(context)
      .push(
        MaterialPageRoute(
          builder: (_) => SurahScreen(surah: s, startAyah: ayah),
        ),
      )
      .then((_) => setState(() {}));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(tx('Kur\'an-ı Kerim'))),
      body: FutureBuilder<List<Surah>>(
        future: _list,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final last = context.settingsRead.quranLast;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
            itemCount: list.length + (last == null ? 0 : 1),
            itemBuilder: (context, i) {
              if (last != null && i == 0) {
                final s = list[(last.$1 - 1).clamp(0, 113)];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(72),
                      backgroundColor: cs.secondary,
                      foregroundColor: cs.onSecondary,
                    ),
                    onPressed: () => _open(s, ayah: last.$2),
                    icon: const Icon(Icons.bookmark_rounded, size: 30),
                    label: Text(
                      tx('Kaldığınız yer: {0}, {1}. ayet', [s.title, last.$2]),
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }
              final s = list[i - (last == null ? 0 : 1)];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  minVerticalPadding: 12,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  leading: CircleAvatar(
                    radius: 24,
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    child: Text('${s.n}', style: t.titleMedium),
                  ),
                  title: Text(s.title, style: t.titleLarge),
                  subtitle: Text(
                    [
                      if (s.subtitle.isNotEmpty) s.subtitle,
                      tx('{0} ayet', [s.ayahs]),
                    ].join(' • '),
                    style: t.bodyLarge,
                  ),
                  trailing: Text(
                    s.arabic,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 22,
                    ),
                  ),
                  onTap: () => _open(s),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Bir sure: üstte dinleme düğmesi, altında ayetler (Arapça + meal).
class SurahScreen extends StatefulWidget {
  const SurahScreen({super.key, required this.surah, this.startAyah = 1});
  final Surah surah;
  final int startAyah;

  @override
  State<SurahScreen> createState() => _SurahScreenState();
}

class _SurahScreenState extends State<SurahScreen> {
  List<(String, String)>? _ayahs;
  QuranPlayer? _player;
  final _keys = <int, GlobalKey>{};
  final _scroll = ScrollController();
  late QuranMode _mode;
  int? _lastShown;

  AppSettings get _s => context.settingsRead;

  @override
  void initState() {
    super.initState();
    _mode = QuranMode.values.asNameMap()[_s.quranMode] ?? QuranMode.both;
    if (!Quran.hasMeal) _mode = QuranMode.arabic;
    Quran.instance.ayahs(widget.surah.n).then((a) {
      if (!mounted) return;
      setState(() {
        _ayahs = a;
        _player = QuranPlayer(
          surah: widget.surah,
          ayahs: a,
          speed: _s.readingSpeed.hocaRate,
          speechRate: _s.readingSpeed.speechRate,
        )..addListener(_onPlayer);
      });
      if (widget.startAyah > 1) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _jumpTo(widget.startAyah - 1),
        );
      }
    });
  }

  void _onPlayer() {
    final p = _player!;
    final c = p.current;
    if (c != null && c != _lastShown) {
      _lastShown = c;
      _s.setQuranLast(widget.surah.n, c + 1);
      _jumpTo(c);
    }
    setState(() {});
  }

  /// Ayeti ekranda görünür yap. Liste tembel kurulduğu için önce yaklaşık
  /// konuma kaydırılır, sonra tam yerine.
  void _jumpTo(int i) {
    final k = _keys[i]?.currentContext;
    if (k != null) {
      Scrollable.ensureVisible(
        k,
        alignment: 0.15,
        duration: const Duration(milliseconds: 400),
      );
      return;
    }
    if (!_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    final n = _ayahs?.length ?? 1;
    _scroll.jumpTo((max * i / n).clamp(0, max));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final k2 = _keys[i]?.currentContext;
      if (k2 != null) Scrollable.ensureVisible(k2, alignment: 0.15);
    });
  }

  @override
  void dispose() {
    _player?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _setMode(QuranMode m) {
    setState(() => _mode = m);
    _s.setQuranMode(m.name);
    if (_player?.playing ?? false) _player!.play(_player!.current ?? 0, m);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final ayahs = _ayahs;
    final p = _player;
    return Scaffold(
      appBar: AppBar(title: Text(widget.surah.title)),
      body: ayahs == null || p == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Material(
                  color: cs.surfaceContainerHigh,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Column(
                      children: [
                        if (Quran.hasMeal)
                          SegmentedButton<QuranMode>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: QuranMode.arabic,
                                label: Text(tx('Arapça')),
                              ),
                              ButtonSegment(
                                value: QuranMode.both,
                                label: Text(tx('Arapça + Meal')),
                              ),
                              ButtonSegment(
                                value: QuranMode.meal,
                                label: Text(tx('Meal')),
                              ),
                            ],
                            selected: {_mode},
                            onSelectionChanged: (v) => _setMode(v.first),
                          ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(64),
                            backgroundColor: p.playing
                                ? cs.error
                                : cs.secondary,
                            foregroundColor: p.playing
                                ? cs.onError
                                : cs.onSecondary,
                          ),
                          onPressed: () => p.playing
                              ? p.stop()
                              : p.play(_lastShown ?? 0, _mode),
                          icon: Icon(
                            p.playing
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                            size: 36,
                          ),
                          label: Text(
                            p.playing
                                ? tx('Durdur')
                                : (_lastShown ?? 0) > 0
                                ? tx('{0}. ayetten dinle', [_lastShown! + 1])
                                : tx('Dinle'),
                          ),
                        ),
                        if (p.problem != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              p.problem!,
                              textAlign: TextAlign.center,
                              style: t.bodyLarge!.copyWith(color: cs.error),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: ayahs.length + 1,
                    itemBuilder: (context, i) {
                      if (i == ayahs.length) return _credits(t);
                      final key = _keys.putIfAbsent(i, GlobalKey.new);
                      return _AyahCard(
                        key: key,
                        number: i + 1,
                        arabic: ayahs[i].$1,
                        meal: _mode == QuranMode.arabic ? '' : ayahs[i].$2,
                        showArabic: true,
                        active: p.playing && p.current == i,
                        onTap: () {
                          _lastShown = i;
                          p.play(i, _mode);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _credits(TextTheme t) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      [
        tx('Okuyan: Hafız Mahmud Halil el-Husarî'),
        if (Quran.hasMeal) tx('Meal: {0}', [Quran.mealCredit]),
        tx('Ayetin sesi ilk dinlemede indirilir, sonra internetsiz çalar.'),
      ].join('\n'),
      textAlign: TextAlign.center,
      style: t.bodyMedium,
    ),
  );
}

class _AyahCard extends StatelessWidget {
  const _AyahCard({
    super.key,
    required this.number,
    required this.arabic,
    required this.meal,
    required this.showArabic,
    required this.active,
    required this.onTap,
  });

  final int number;
  final String arabic;
  final String meal;
  final bool showArabic;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: active
            ? BorderSide(color: cs.secondary, width: 3)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: active ? cs.secondary : cs.primary,
                    foregroundColor: active ? cs.onSecondary : cs.onPrimary,
                    child: Text('$number', style: t.labelLarge),
                  ),
                  const Spacer(),
                  Icon(
                    active ? Icons.volume_up_rounded : Icons.play_arrow_rounded,
                    color: cs.secondary,
                    semanticLabel: tx('{0}. ayetten dinle', [number]),
                  ),
                ],
              ),
              if (showArabic) ...[
                const SizedBox(height: 6),
                Text(
                  arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: 'AmiriQuran',
                    fontSize: 30,
                    height: 2.0,
                    color: cs.onSurface,
                  ),
                ),
              ],
              if (meal.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(meal, style: t.bodyLarge!.copyWith(height: 1.45)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
