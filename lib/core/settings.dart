import 'i18n.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'speech.dart';

enum Madhab { hanefi, safii }

enum ReadingSpeed { slow, normal, fast }

enum ZikrAnnounce { everyTap, everyTen, off }

extension MadhabLabel on Madhab {
  String get label => this == Madhab.hanefi ? tx('Hanefi') : tx('Şafi');
}

extension ReadingSpeedX on ReadingSpeed {
  String get label => switch (this) {
    ReadingSpeed.slow => tx('Yavaş'),
    ReadingSpeed.normal => tx('Normal'),
    ReadingSpeed.fast => tx('Hızlı'),
  };

  /// Hafız kaydının çalma hızı (perde korunur).
  double get audioRate => switch (this) {
    ReadingSpeed.slow => 1.25,
    ReadingSpeed.normal => 1.5,
    ReadingSpeed.fast => 1.75,
  };

  /// Konuşma motorunun okuma hızı.
  /// Hocanın dua kayıtları: Yavaş = hocanın kendi hızı.
  double get hocaRate => switch (this) {
    ReadingSpeed.slow => 1.0,
    ReadingSpeed.normal => 1.12,
    ReadingSpeed.fast => 1.25,
  };

  /// Secdeden ayağa kalkış tekbirinden sonra bekleme (saniye).
  int get riseSeconds => switch (this) {
    ReadingSpeed.slow => 6,
    ReadingSpeed.normal => 5,
    ReadingSpeed.fast => 4,
  };

  double get speechRate => switch (this) {
    ReadingSpeed.slow => 0.7,
    ReadingSpeed.normal => 0.8,
    ReadingSpeed.fast => 0.92,
  };

  /// Süre çarpanı: yalnızca duraklama/tempo değişir, tilavet telaffuzu değişmez.
  double get factor => switch (this) {
    ReadingSpeed.slow => 0.8,
    ReadingSpeed.normal => 0.64,
    ReadingSpeed.fast => 0.52,
  };
}

/// Kullanıcının seçebileceği sureler (yalnızca adlar; metin/ses içerik
/// dosyalarında, doğrulanarak eklenir).
const List<String> kSelectableSurahs = [
  'Fatiha',
  'İhlas',
  'Kevser',
  'Nas',
  'Felak',
  'Asr',
  'Fil',
  'Kureyş',
  'Maun',
  'Kâfirun',
  'Nasr',
  'Tebbet',
];

/// Uygulama ayarları. Hepsi cihazda (SharedPreferences) saklanır.
class AppSettings extends ChangeNotifier {
  AppSettings(this._p) {
    _applyVoice();
  }

  void _applyVoice() {
    Speech.instance
      ..voice = ttsVoice
      ..pitch = deepVoice ? 0.82 : 1.0;
  }

  static const _kLang = 'app_lang';

  /// Uygulama dili (ilk açılışta telefonun dili).
  AppLang get appLang {
    final c = _p.getString(_kLang);
    return c == null ? deviceLang() : langFromCode(c);
  }

  bool get langChosen => _p.getString(_kLang) != null;

  Future<void> setAppLang(AppLang l) async {
    await _p.setString(_kLang, l.code);
    await I18n.load(l);
    notifyListeners();
  }

  static const _kVoice = 'tts_voice';
  static const _kDeep = 'tts_deep';

  /// Konuşma motoru sesi ('' = otomatik, erkek ses tercih edilir).
  String get ttsVoice => _p.getString(_kVoice) ?? '';
  Future<void> setTtsVoice(String v) async {
    await _p.setString(_kVoice, v);
    _applyVoice();
    notifyListeners();
  }

  /// Kalın (erkek sesine yakın) ses.
  bool get deepVoice => _p.getBool(_kDeep) ?? true;
  Future<void> setDeepVoice(bool v) async {
    await _p.setBool(_kDeep, v);
    _applyVoice();
    notifyListeners();
  }

  final SharedPreferences _p;

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  // --- Anahtarlar
  static const _kOnboarding = 'onboarding_done';
  static const _kMadhab = 'madhab';
  static const _kSurahs = 'known_surahs';
  static const _kSpeed = 'reading_speed';
  static const _kCity = 'city_name';
  static const _kGpsLat = 'gps_lat';
  static const _kGpsLng = 'gps_lng';
  static const _kLargeText = 'large_text';
  static const _kVibration = 'vibration';
  static const _kSound = 'sound_feedback';
  static const _kKeepAudio = 'keep_audio_screen_off';
  static const _kTheme = 'theme_mode';
  static const _kAnnounce = 'zikr_announce';
  static const _kNine = 'nine_mode';

  bool get onboardingDone => _p.getBool(_kOnboarding) ?? false;
  Madhab get madhab =>
      Madhab.values.asNameMap()[_p.getString(_kMadhab)] ?? Madhab.hanefi;
  List<String> get knownSurahs =>
      _p.getStringList(_kSurahs) ?? ['Fatiha', 'İhlas'];
  ReadingSpeed get readingSpeed =>
      ReadingSpeed.values.asNameMap()[_p.getString(_kSpeed)] ??
      ReadingSpeed.slow;

  /// Seçili il adı (liste) ya da 'GPS'. null = henüz seçilmedi.
  String? get cityName => _p.getString(_kCity);
  double? get gpsLat => _p.getDouble(_kGpsLat);
  double? get gpsLng => _p.getDouble(_kGpsLng);

  /// Büyüklerimiz Modu (Pro): sadeleştirilmiş, çok büyük yazılı ana ekran.
  bool get nineMode => _p.getBool(_kNine) ?? false;
  Future<void> setNineMode(bool v) => _set(_p.setBool(_kNine, v));

  /// Kur'an dinleme biçimi: 'arabic', 'both', 'meal'.
  String get quranMode => _p.getString('quran_mode') ?? 'both';
  Future<void> setQuranMode(String m) => _set(_p.setString('quran_mode', m));

  /// Kaldığı yer: (sure, ayet) — 1 tabanlı. Yoksa null.
  (int, int)? get quranLast {
    final v = _p.getStringList('quran_last');
    if (v == null || v.length != 2) return null;
    return (int.tryParse(v[0]) ?? 1, int.tryParse(v[1]) ?? 1);
  }

  Future<void> setQuranLast(int surah, int ayah) =>
      _p.setStringList('quran_last', ['$surah', '$ayah']);

  /// Bildirim panelinde sürekli duran vakit kartı.
  bool get statusCard => _p.getBool('status_card') ?? true;
  Future<void> setStatusCard(bool v) => _set(_p.setBool('status_card', v));

  /// Açılışta günün Esmaü'l-Hüsnâ'sı (günde bir kez).
  bool get dailyEsma => _p.getBool('daily_esma') ?? true;
  Future<void> setDailyEsma(bool v) => _set(_p.setBool('daily_esma', v));

  /// Hicri takvim düzeltmesi (gün): ülkeden ülkeye bir gün fark olabilir.
  int get hijriOffset => _p.getInt('hijri_offset') ?? 0;
  Future<void> setHijriOffset(int v) =>
      _set(_p.setInt('hijri_offset', v.clamp(-2, 2)));

  /// Namazdan sonra tesbihat teklif edilsin.
  bool get tesbihatAfter => _p.getBool('tesbihat_after') ?? true;
  Future<void> setTesbihatAfter(bool v) =>
      _set(_p.setBool('tesbihat_after', v));

  SharedPreferences get prefs => _p;

  bool get largeText => _p.getBool(_kLargeText) ?? true;
  bool get vibrationOn => _p.getBool(_kVibration) ?? true;
  bool get soundFeedback => _p.getBool(_kSound) ?? true;
  bool get keepAudioScreenOff => _p.getBool(_kKeepAudio) ?? true;
  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_p.getString(_kTheme)] ?? ThemeMode.system;
  ZikrAnnounce get zikrAnnounce =>
      ZikrAnnounce.values.asNameMap()[_p.getString(_kAnnounce)] ??
      ZikrAnnounce.everyTen;

  Future<void> _set(Future<bool> f) async {
    await f;
    notifyListeners();
  }

  Future<void> completeOnboarding({
    required Madhab madhab,
    required List<String> surahs,
    required ReadingSpeed speed,
  }) async {
    await _p.setString(_kMadhab, madhab.name);
    await _p.setStringList(_kSurahs, _normalizeSurahs(surahs));
    await _p.setString(_kSpeed, speed.name);
    await _set(_p.setBool(_kOnboarding, true));
  }

  Future<void> skipOnboarding() => _set(_p.setBool(_kOnboarding, true));

  Future<void> setMadhab(Madhab m) => _set(_p.setString(_kMadhab, m.name));
  Future<void> setKnownSurahs(List<String> s) =>
      _set(_p.setStringList(_kSurahs, _normalizeSurahs(s)));
  Future<void> setReadingSpeed(ReadingSpeed s) =>
      _set(_p.setString(_kSpeed, s.name));
  Future<void> setCity(String name) => _set(_p.setString(_kCity, name));
  Future<void> setGps(double lat, double lng) async {
    await _p.setDouble(_kGpsLat, lat);
    await _p.setDouble(_kGpsLng, lng);
    await _set(_p.setString(_kCity, 'GPS'));
  }

  Future<void> setLargeText(bool v) => _set(_p.setBool(_kLargeText, v));
  Future<void> setVibration(bool v) => _set(_p.setBool(_kVibration, v));
  Future<void> setSoundFeedback(bool v) => _set(_p.setBool(_kSound, v));
  Future<void> setKeepAudioScreenOff(bool v) =>
      _set(_p.setBool(_kKeepAudio, v));
  Future<void> setThemeMode(ThemeMode m) => _set(_p.setString(_kTheme, m.name));
  Future<void> setZikrAnnounce(ZikrAnnounce a) =>
      _set(_p.setString(_kAnnounce, a.name));

  /// Fatiha her namazda okunduğu için listeden çıkarılamaz; sıralama sabit.
  static List<String> _normalizeSurahs(List<String> s) {
    final set = {...s, 'Fatiha'};
    return kSelectableSurahs.where(set.contains).toList();
  }
}
