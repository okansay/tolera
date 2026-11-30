import 'dart:convert';

import 'package:flutter/services.dart';

/// Türkiye'nin 81 ili ve ilçeleri — uygulamaya gömülü (çevrimdışı çalışır).
/// Kaynak: `assets/data/tr_locations.json` (backend'deki listeyle aynı).
class TrProvince {
  const TrProvince(this.code, this.name, this.districts);
  final int code;
  final String name;
  final List<String> districts;
}

class TrLocations {
  TrLocations._();

  static List<TrProvince>? _cache;

  static Future<List<TrProvince>> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/tr_locations.json');
    final list = (jsonDecode(raw) as List)
        .map((e) => TrProvince(
              (e['code'] as num).toInt(),
              e['name'] as String,
              (e['districts'] as List).cast<String>(),
            ))
        .toList();
    _cache = list;
    return list;
  }

  static Future<TrProvince?> byCode(int? code) async {
    if (code == null) return null;
    for (final p in await load()) {
      if (p.code == code) return p;
    }
    return null;
  }

  static const _tr = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'i̇': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u'};

  /// Türkçe karakter ve büyük/küçük harf duyarsız arama anahtarı.
  static String fold(String s) {
    var out = s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
    _tr.forEach((k, v) => out = out.replaceAll(k, v));
    return out.trim();
  }
}
