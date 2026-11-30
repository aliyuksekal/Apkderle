import 'dart:convert';
import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/services.dart' show rootBundle;

/// Uygulama dilleri. Kaynak metinler Türkçedir; diğer diller
/// content/i18n/(kod).json içinde "Türkçe metin" → "çeviri" olarak durur.
enum AppLang { tr, en, ar, id, ms, ur, bn, uz, uzCyrl, de, fr, ru }

extension AppLangX on AppLang {
  /// Dosya adlarında kullanılan kod (uz_Cyrl = Özbekçe Kiril).
  String get code => this == AppLang.uzCyrl ? 'uz_Cyrl' : name;

  /// Niyet seslerinin dil kodu (Özbekçenin iki yazısı aynı sesi kullanır).
  String get voiceCode => this == AppLang.uzCyrl ? 'uz' : name;

  /// Dil seçicide görünen ad (kendi dilinde).
  String get nativeName => switch (this) {
    AppLang.tr => 'Türkçe',
    AppLang.en => 'English',
    AppLang.ar => 'العربية',
    AppLang.id => 'Bahasa Indonesia',
    AppLang.ms => 'Bahasa Melayu',
    AppLang.ur => 'اردو',
    AppLang.bn => 'বাংলা',
    AppLang.uz => 'Oʻzbekcha (lotin)',
    AppLang.uzCyrl => 'Ўзбекча (кирилл)',
    AppLang.de => 'Deutsch',
    AppLang.fr => 'Français',
    AppLang.ru => 'Русский',
  };

  bool get rtl => this == AppLang.ar || this == AppLang.ur;

  Locale get locale => this == AppLang.uzCyrl
      ? const Locale.fromSubtags(languageCode: 'uz', scriptCode: 'Cyrl')
      : Locale(name);

  /// Telefonun konuşma motoru için dil kodu.
  String get ttsCode => voiceCode;

  /// Bu dilde niyet için hocanın (yapay zekâyla üretilmiş) sesi var mı?
  bool get hasNiyetVoice => this != AppLang.bn;
}

AppLang langFromCode(String? code) =>
    AppLang.values.where((l) => l.code == code).firstOrNull ?? AppLang.tr;

/// Telefonun dili destekleniyorsa o, değilse İngilizce (Türkçe telefonda Türkçe).
AppLang deviceLang() {
  final loc = PlatformDispatcher.instance.locale;
  final code = loc.languageCode;
  if (code == 'in') return AppLang.id; // eski Endonezce kodu
  if (code == 'uz') {
    return loc.scriptCode == 'Cyrl' ? AppLang.uzCyrl : AppLang.uz;
  }
  return AppLang.values.asNameMap()[code] ?? AppLang.en;
}

class I18n {
  I18n._();
  static AppLang lang = AppLang.tr;
  static Map<String, String> _map = const {};
  static Map<String, String> _niyet = const {};

  static Future<void> load(AppLang l) async {
    lang = l;
    if (l == AppLang.tr) {
      _map = const {};
      _niyet = const {};
      return;
    }
    try {
      final raw = await rootBundle.loadString('content/i18n/niyet.json');
      final all = jsonDecode(raw) as Map<String, dynamic>;
      _niyet = ((all[l.code] ?? const {}) as Map<String, dynamic>)
          .cast<String, String>();
    } catch (_) {
      _niyet = const {};
    }
    try {
      final raw = await rootBundle.loadString('content/i18n/${l.code}.json');
      _map = (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();
    } catch (_) {
      _map = const {};
    }
  }

  /// Testler için.
  static void setMap(AppLang l, Map<String, String> m) {
    lang = l;
    _map = m;
  }

  static String lookup(String s) => _map[s] ?? s;

  /// Namaz birimi kimliğine göre seçili dildeki niyet (Türkçe ise null).
  static String? niyet(String unitId) => _niyet[unitId];
}

/// Çeviri: [s] Türkçe kaynak metin; {0}, {1}… yerlerine [args] konur.
String tx(String s, [List<Object?> args = const []]) {
  var r = I18n.lookup(s);
  for (var i = 0; i < args.length; i++) {
    r = r.replaceAll('{$i}', '${args[i]}');
  }
  return r;
}
