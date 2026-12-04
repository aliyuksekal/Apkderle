import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'audio.dart';
import 'i18n.dart';
import 'native.dart';
import 'speech.dart';

/// Kur'an-ı Kerim: Arapça metin ve meal uygulamanın içinde (internetsiz);
/// Hafız Mahmud Halil el-Husarî'nin ayet ayet kaydı ilk dinlemede indirilir
/// ve telefonda saklanır (sonra internetsiz çalar).
class Surah {
  Surah(this.n, this.arabic, this.latin, this.ayahs, this.names);

  factory Surah.fromJson(Map<String, dynamic> j) => Surah(
    j['n'] as int,
    j['ar'] as String,
    j['lat'] as String,
    j['ayahs'] as int,
    {
      for (final e in j.entries)
        if (e.value is String && !const {'ar', 'lat'}.contains(e.key))
          e.key: e.value as String,
    },
  );

  final int n;
  final String arabic;
  final String latin;
  final int ayahs;

  /// Dile göre sure adı / anlamı (tr: Türkçe adı; diğerleri: anlamı).
  final Map<String, String> names;

  /// Listede büyük yazılan ad.
  String get title => switch (I18n.lang) {
    AppLang.tr => names['tr'] ?? latin,
    AppLang.ar || AppLang.ur => arabic,
    _ => latin,
  };

  /// Altına küçük yazılan anlam (yoksa boş).
  String get subtitle {
    final l = I18n.lang;
    if (l == AppLang.tr || l == AppLang.ar) return '';
    return names[l.code] ?? '';
  }
}

class Quran {
  Quran._();
  static final instance = Quran._();

  List<Surah>? _surahs;
  final _texts = <String, List<String>>{};
  List<int>? _starts;

  Future<List<Surah>> surahs() async {
    if (_surahs != null) return _surahs!;
    final raw = await rootBundle.loadString('content/quran/surahs.json');
    final list = (jsonDecode(raw) as List)
        .map((e) => Surah.fromJson(e as Map<String, dynamic>))
        .toList();
    final starts = <int>[];
    var acc = 0;
    for (final s in list) {
      starts.add(acc);
      acc += s.ayahs;
    }
    _starts = starts;
    return _surahs = list;
  }

  /// Bu dilde meal var mı? (Arapça'da metnin kendisi okunur.)
  static bool get hasMeal => I18n.lang != AppLang.ar;

  /// Mealin kime ait olduğu (lisans gereği gösterilir).
  static String get mealCredit => switch (I18n.lang) {
    AppLang.tr => 'Diyanet İşleri Başkanlığı',
    AppLang.en => 'Rowwad Translation Center',
    AppLang.id => 'Kementerian Agama RI',
    AppLang.ms => 'Abdullah Muhammad Basmeih',
    AppLang.ur => 'فتح محمد جالندھری',
    AppLang.bn => 'মুহিউদ্দীন খান',
    AppLang.de => 'Frank Bubenheim & Nadeem Elyas',
    AppLang.fr => 'Muhammad Hamidullah',
    AppLang.ru => 'Эльмир Кулиев',
    AppLang.uz => 'Alouddin Mansur',
    AppLang.uzCyrl => 'Алоуддин Мансур',
    AppLang.ar => '',
  };

  Future<List<String>> _lines(String code) async {
    final c = _texts[code];
    if (c != null) return c;
    final raw = await rootBundle.loadString('content/quran/$code.txt');
    final l = const LineSplitter().convert(raw);
    return _texts[code] = l;
  }

  /// Bir surenin ayetleri: (Arapça, meal). Meal yoksa boş metin.
  Future<List<(String, String)>> ayahs(int surah) async {
    final list = await surahs();
    final start = _starts![surah - 1];
    final count = list[surah - 1].ayahs;
    final ar = await _lines('ar');
    final meal = hasMeal ? await _lines(I18n.lang.code) : const <String>[];
    return [
      for (var i = 0; i < count; i++)
        (ar[start + i], meal.isEmpty ? '' : meal[start + i]),
    ];
  }
}

/// Ayet ses dosyası: uygulamada varsa oradan, yoksa indirilir.
class QuranAudioFiles {
  QuranAudioFiles._();
  static final instance = QuranAudioFiles._();

  static const _base = 'https://everyayah.com/data/Husary_64kbps/';
  Set<String>? _bundled;
  Directory? _dir;
  final _pending = <String, Future<String?>>{};

  static String key(int s, int a) =>
      '${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}';

  Future<Set<String>> _assets() async {
    if (_bundled != null) return _bundled!;
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      return _bundled = m
          .listAssets()
          .where((a) => a.startsWith('content/audio/husary/'))
          .toSet();
    } catch (_) {
      return _bundled = {};
    }
  }

  Future<Directory> _folder() async {
    if (_dir != null) return _dir!;
    final d = Directory(
      '${(await getApplicationSupportDirectory()).path}/quran',
    );
    await d.create(recursive: true);
    return _dir = d;
  }

  /// Çalınabilir yol (asset yolu ya da dosya yolu). İnternet yoksa null.
  Future<String?> path(int s, int a) async {
    final k = key(s, a);
    final asset = 'content/audio/husary/$k.mp3';
    if ((await _assets()).contains(asset)) return asset;
    final f = File('${(await _folder()).path}/$k.mp3');
    if (await f.exists()) return f.path;
    return _pending[k] ??= _download(
      k,
      f,
    ).whenComplete(() => _pending.remove(k));
  }

  Future<String?> _download(String k, File f) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse('$_base$k.mp3'));
      final res = await req.close().timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) return null;
      final part = File('${f.path}.part');
      final sink = part.openWrite();
      await res.timeout(const Duration(seconds: 60)).pipe(sink);
      if (await part.length() < 1000) {
        await part.delete();
        return null;
      }
      await part.rename(f.path);
      return f.path;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Telefonda kaplanan yer (MB).
  Future<double> usedMb() async {
    var total = 0;
    await for (final e in (await _folder()).list()) {
      if (e is File) total += await e.length();
    }
    return total / (1024 * 1024);
  }

  Future<void> clear() async {
    final d = await _folder();
    await for (final e in d.list()) {
      try {
        await e.delete();
      } catch (_) {}
    }
  }
}

/// Dinleme biçimi.
enum QuranMode { arabic, both, meal }

/// Sureyi ayet ayet okur; o an okunan ayeti bildirir.
class QuranPlayer extends ChangeNotifier {
  QuranPlayer({
    required this.surah,
    required this.ayahs,
    required this.speed,
    required this.speechRate,
  });

  final Surah surah;
  final List<(String, String)> ayahs;
  final double speed;
  final double speechRate;

  /// Okunan ayet (0 tabanlı), çalmıyorsa null.
  int? current;
  bool playing = false;

  /// Kullanıcıya gösterilecek sorun (internet yok vb.).
  String? problem;
  int _run = 0;

  Future<void> play(int from, QuranMode mode) async {
    await stop();
    final run = ++_run;
    playing = true;
    problem = null;
    notifyListeners();
    await NativeBridge.instance.startGuideService(
      tx('Kur\'an dinleniyor — {0}', [surah.title]),
    );
    final files = QuranAudioFiles.instance;
    final arabic = mode != QuranMode.meal || !Quran.hasMeal;
    final meal = mode != QuranMode.arabic && Quran.hasMeal;
    try {
      // Okumaya başlarken önce eûzü, sonra besmele (her başlangıçta,
      // ortadan başlansa da). Tevbe suresinde besmele çekilmez; Fatiha'nın
      // ilk ayeti zaten besmeledir.
      if (arabic) {
        final opening = <String>['content/audio/husary/euzu.mp3'];
        final besmele = surah.n != 9 && !(surah.n == 1 && from == 0);
        if (besmele) {
          final b = await files.path(1, 1);
          if (b != null) opening.add(b);
        }
        if (run != _run) return;
        current = from;
        notifyListeners();
        for (final o in opening) {
          if (run != _run) return;
          if (!await AssetAudio.instance.play([o], speed: speed)) return;
        }
      }
      for (var i = from; i < ayahs.length; i++) {
        if (run != _run) return;
        current = i;
        notifyListeners();
        NativeBridge.instance.updateGuideService(
          tx('{0} • {1}. ayet', [surah.title, i + 1]),
        );
        if (arabic) {
          final p = await files.path(surah.n, i + 1);
          // Sonraki iki ayeti şimdiden indir.
          for (var j = i + 2; j <= i + 3 && j <= ayahs.length; j++) {
            unawaited(files.path(surah.n, j));
          }
          if (run != _run) return;
          if (p == null) {
            problem = tx(
              'Ses indirilemedi. İnternet bağlantınızı kontrol edin. Dinlenen ayetler telefona kaydedilir, sonra internetsiz çalar.',
            );
            return;
          }
          if (!await AssetAudio.instance.play([p], speed: speed)) return;
        }
        if (meal && run == _run) {
          final text = ayahs[i].$2;
          if (text.isNotEmpty &&
              !await Speech.instance.speak(text, rate: speechRate)) {
            if (run == _run && !arabic) {
              problem = tx(
                'Telefonun seslendirme motoru bu dili okuyamıyor. Ayarlardan konuşma dilini yükleyin.',
              );
            }
            if (!arabic) return;
          }
        }
      }
    } finally {
      if (run == _run) {
        playing = false;
        current = problem == null ? null : current;
        notifyListeners();
        await NativeBridge.instance.stopGuideService();
      }
    }
  }

  Future<void> stop() async {
    _run++;
    if (!playing) return;
    playing = false;
    current = null;
    notifyListeners();
    await AssetAudio.instance.stop();
    await Speech.instance.stop();
    await NativeBridge.instance.stopGuideService();
  }

  @override
  void dispose() {
    _run++;
    if (playing) {
      AssetAudio.instance.stop();
      Speech.instance.stop();
      NativeBridge.instance.stopGuideService();
    }
    super.dispose();
  }
}

@visibleForTesting
void resetQuranCache() {
  Quran.instance._surahs = null;
  Quran.instance._texts.clear();
}
