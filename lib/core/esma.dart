import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';

/// Esmaü'l-Hüsnâ: Allah'ın 99 ismi. Her gün sırayla biri, günün ilk
/// açılışında gösterilir.
class EsmaName {
  EsmaName(this.number, this.arabic, this.name, this.meaning);
  final int number;
  final String arabic;

  /// Seçili dildeki okunuşu (Arapça/Urduca'da boş: yazı zaten Arapça).
  final String name;
  final String meaning;
}

class Esma {
  Esma._();

  static List<Map<String, dynamic>>? _data;

  static Future<List<Map<String, dynamic>>> _load() async => _data ??=
      (jsonDecode(await rootBundle.loadString('content/esma.json')) as List)
          .cast<Map<String, dynamic>>();

  static Future<EsmaName> at(int i) async {
    final d = (await _load())[i % 99];
    final lang = I18n.lang;
    if (lang == AppLang.ar) {
      return EsmaName(i % 99 + 1, d['ar'] as String, '', d['arM'] as String);
    }
    final v = (d[lang.code] as List).cast<String>();
    return EsmaName(i % 99 + 1, d['ar'] as String, v[0], v[1]);
  }

  static String _day(DateTime d) => '${d.year}-${d.month}-${d.day}';

  /// Bugün henüz gösterilmediyse sıradaki ismin numarasını (0 tabanlı)
  /// döndürür ve gösterildi olarak işaretler; gösterildiyse null.
  static Future<int?> takeToday(SharedPreferences p, DateTime now) async {
    final today = _day(now);
    if (p.getString('esma_day') == today) return null;
    final last = p.getInt('esma_index');
    final next = last == null ? 0 : (last + 1) % 99;
    await p.setString('esma_day', today);
    await p.setInt('esma_index', next);
    return next;
  }
}
