import 'dart:convert';

import 'package:flutter/services.dart';

import 'i18n.dart';

/// Duadaki tek parça (ayet ya da dua metni).
class DuaVerse {
  DuaVerse.fromJson(Map<String, dynamic> j)
    : surah = j['surah'] as int?,
      ayah = j['ayah'] as int?,
      arabic = j['arabic'] as String,
      transliteration = j['transliteration'] as String?,
      meaning = j['meaning'] as String?,
      audio = j['audio'] as String?;

  final int? surah;
  final int? ayah;
  final String arabic;
  final String? transliteration;
  final String? meaning;
  final String? audio;
}

class Dua {
  Dua.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      title = j['title'] as String,
      category = j['category'] as String? ?? tx('Dualar'),
      reference = j['reference'] as String?,
      verses = ((j['verses'] as List?) ?? const [])
          .map((e) => DuaVerse.fromJson(e as Map<String, dynamic>))
          .toList(),
      source = j['source'] as String?,
      note = j['note'] as String?,
      verified = j['verified'] as bool? ?? false;

  final String id;
  final String title;
  final String category;
  final String? reference;
  final List<DuaVerse> verses;
  final String? source;
  final String? note;
  final bool verified;

  bool get hasText => verified && verses.isNotEmpty;
  List<String> get audioFiles => verified
      ? [
          for (final v in verses)
            if (v.audio != null) v.audio!,
        ]
      : const [];
  bool get hasAudio => audioFiles.isNotEmpty;
}

class DuaLibrary {
  DuaLibrary(this.duas, this.reciter);
  final List<Dua> duas;
  final String reciter;

  /// Kategoriler, dosyadaki sırayla.
  List<String> get categories =>
      <String>{for (final d in duas) d.category}.toList();

  Dua byId(String id) => duas.firstWhere((d) => d.id == id);
}

Future<DuaLibrary> loadDuas({AssetBundle? bundle}) async {
  final b = bundle ?? rootBundle;
  final raw = await b.loadString('content/duas.json');
  final j = jsonDecode(raw) as Map<String, dynamic>;
  // Türkçe dışındaki dillerde anlam ve okunuş o dilin dosyasından gelir.
  if (I18n.lang != AppLang.tr) {
    try {
      final o =
          jsonDecode(
                await b.loadString('content/i18n/duas_${I18n.lang.code}.json'),
              )
              as Map<String, dynamic>;
      for (final d in (j['duas'] as List).cast<Map<String, dynamic>>()) {
        final tr = o[d['id']] as List?;
        if (tr == null) continue;
        final vs = (d['verses'] as List).cast<Map<String, dynamic>>();
        for (var i = 0; i < vs.length && i < tr.length; i++) {
          final x = tr[i] as Map<String, dynamic>;
          vs[i]['transliteration'] = x['transliteration'];
          vs[i]['meaning'] = x['meaning'];
        }
      }
    } catch (_) {
      // çeviri dosyası yoksa Türkçe kalır
    }
  }
  return DuaLibrary(
    (j['duas'] as List)
        .map((e) => Dua.fromJson(e as Map<String, dynamic>))
        .toList(),
    j['reciter'] as String? ?? '',
  );
}
