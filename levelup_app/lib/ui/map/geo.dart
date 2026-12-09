import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'dart:io' show GZipCodec;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Uygulamaya gömülü harita verisi:
/// - Kara: Natural Earth 1:50m (kamu malı), bütün dünya, sadeleştirilmiş.
/// - Öne çıkan şehirler (Türkçe adlarıyla) + dünya şehir dizini (countries-states-cities, ODbL), ~140 bin yer.
class Geo {
  Geo._(this.land, this.featured, this.cities, this._index, this._countries);

  /// Boylam/enlem biriminde kara alanları (y ekseni enlem, yukarı pozitif).
  final Path land;

  /// Önerilerde ve haritadaki silik noktalarda kullanılan şehirler (Türkçe adlar).
  final Map<String, Offset> featured;

  /// Bütün yerler: ad -> (boylam, enlem). Öne çıkanlar dahil.
  final Map<String, Offset> cities;

  /// Bilinmeyen ad (ör. eski yedekten gelen bir şehir) çökertmesin: İstanbul'a düşer.
  Offset at(String? name) => cities[name] ?? featured[name] ?? cities['İstanbul'] ?? featured.values.first;

  final List<_Place> _index;
  final Map<String, String> _countries; // ISO2 -> ülke adı

  static Future<Geo>? _loading;
  static Future<Geo> load() => _loading ??= _load();

  static Future<Geo> _load() async {
    final landJson = jsonDecode(await rootBundle.loadString('assets/map/world_land.json')) as Map;
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final ring in (landJson['rings'] as List)) {
      final r = (ring as List).cast<num>();
      path.moveTo(r[0].toDouble(), r[1].toDouble());
      for (var i = 2; i < r.length; i += 2) {
        path.lineTo(r[i].toDouble(), r[i + 1].toDouble());
      }
      path.close();
    }
    final citiesJson = jsonDecode(await rootBundle.loadString('assets/map/cities.json')) as Map;
    final featured = <String, Offset>{
      for (final e in citiesJson.entries) e.key as String: Offset((e.value[0] as num).toDouble(), (e.value[1] as num).toDouble()),
    };
    final gz = await rootBundle.load('assets/map/world_cities.tsv.gz');
    final world = await compute(_parseWorld, gz.buffer.asUint8List(gz.offsetInBytes, gz.lengthInBytes));
    final all = <String, Offset>{...world.pos, ...featured};
    final index = [
      for (final e in featured.entries) _Place(e.key, fold(e.key), 'TR*', true),
      ...world.places,
    ];
    return Geo._(path, featured, all, index, world.countries);
  }

  /// Arama: önce öne çıkanlar, sonra adı yazılanla başlayanlar (Türkiye önde), sonra içerenler.
  List<({String name, String country})> search(String query, {int limit = 8}) {
    final q = fold(query.trim());
    if (q.isEmpty) return const [];
    final starts = <_Place>[], contains = <_Place>[];
    for (final p in _index) {
      if (p.folded.startsWith(q)) {
        starts.add(p);
      } else if (contains.length < limit && p.folded.contains(q)) {
        contains.add(p);
      }
    }
    int rank(_Place p) => p.featured ? 0 : (p.cc == 'TR' ? 1 : 2);
    starts.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.folded.length.compareTo(b.folded.length);
    });
    return [
      for (final p in [...starts, ...contains].take(limit)) (name: p.name, country: p.featured ? '' : (_countries[p.cc] ?? p.cc)),
    ];
  }
}

class _Place {
  const _Place(this.name, this.folded, this.cc, [this.featured = false]);
  final String name, folded, cc;
  final bool featured;
}

class _World {
  _World(this.pos, this.places, this.countries);
  final Map<String, Offset> pos;
  final List<_Place> places;
  final Map<String, String> countries;
}

_World _parseWorld(Uint8List gz) {
  final text = utf8.decode(GZipCodec().decode(gz));
  final lines = const LineSplitter().convert(text);
  final countries = <String, String>{
    for (final kv in lines.first.split('\t'))
      if (kv.contains('=')) kv.substring(0, kv.indexOf('=')): kv.substring(kv.indexOf('=') + 1),
  };
  final pos = <String, Offset>{};
  final places = <_Place>[];
  for (var i = 1; i < lines.length; i++) {
    final f = lines[i].split('\t');
    if (f.length < 4) continue;
    pos[f[0]] = Offset(double.parse(f[2]), double.parse(f[3]));
    places.add(_Place(f[0], fold(f[0]), f[1]));
  }
  return _World(pos, places, countries);
}

const _fold = {
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ğ': 'g', 'ı': 'i', 'İ': 'i', 'î': 'i', 'í': 'i', 'ì': 'i', 'ï': 'i', 'ī': 'i',
  'ö': 'o', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'ō': 'o', 'ő': 'o', 'ş': 's', 'ś': 's', 'š': 's', 'ș': 's', 'ß': 'ss',
  'ü': 'u', 'ú': 'u', 'ù': 'u', 'û': 'u', 'ū': 'u', 'ű': 'u', 'ů': 'u', 'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a',
  'ā': 'a', 'ă': 'a', 'ą': 'a', 'æ': 'ae', 'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ę': 'e', 'ě': 'e', 'ñ': 'n', 'ń': 'n',
  'ň': 'n', 'ł': 'l', 'ř': 'r', 'ť': 't', 'ț': 't', 'ý': 'y', 'ÿ': 'y', 'ž': 'z', 'ź': 'z', 'ż': 'z', 'đ': 'd', 'ď': 'd', 'ḩ': 'h',
};

/// Aramada büyük/küçük harf ve aksan farkını yok sayar: "Bükreş" ~ "bukres", "İzmir" ~ "izmir".
String fold(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    final l = c == 'I' ? 'ı' : c.toLowerCase();
    b.write(_fold[l] ?? _fold[c] ?? l);
  }
  return b.toString().replaceAll('ı', 'i');
}

double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// İki nokta arası büyük daire mesafesi (km).
double distanceKm(Offset a, Offset b) {
  final dLat = _rad(b.dy - a.dy), dLon = _rad(b.dx - a.dx);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(_rad(a.dy)) * math.cos(_rad(b.dy)) * math.pow(math.sin(dLon / 2), 2);
  return 6371 * 2 * math.asin(math.sqrt(h));
}

/// Gerçek bir yolcu uçağının bu mesafeyi kabaca kaç dakikada uçtuğu.
int flightMinutes(Offset a, Offset b) => (distanceKm(a, b) / 800 * 60 + 15).round();

/// [p]'yi boylamı [lon0]'a en yakın kopyasına kaydırır (tarih çizgisini geçen rotalar için).
Offset near(Offset p, double lon0) {
  var x = p.dx;
  while (x - lon0 > 180) {
    x -= 360;
  }
  while (x - lon0 < -180) {
    x += 360;
  }
  return Offset(x, p.dy);
}

/// Büyük daire rotası üzerinde n+1 nokta (boylam, enlem). Boylamlar kesintisizdir (180'i aşabilir).
List<Offset> greatCircle(Offset a, Offset b, [int n = 96]) {
  final la1 = _rad(a.dy), lo1 = _rad(a.dx), la2 = _rad(b.dy), lo2 = _rad(b.dx);
  final p1 = [math.cos(la1) * math.cos(lo1), math.cos(la1) * math.sin(lo1), math.sin(la1)];
  final p2 = [math.cos(la2) * math.cos(lo2), math.cos(la2) * math.sin(lo2), math.sin(la2)];
  final dot = (p1[0] * p2[0] + p1[1] * p2[1] + p1[2] * p2[2]).clamp(-1.0, 1.0);
  final omega = math.acos(dot);
  if (omega < 1e-6) return [a, b];
  final out = <Offset>[];
  for (var i = 0; i <= n; i++) {
    final f = i / n;
    final s1 = math.sin((1 - f) * omega) / math.sin(omega), s2 = math.sin(f * omega) / math.sin(omega);
    final x = s1 * p1[0] + s2 * p2[0], y = s1 * p1[1] + s2 * p2[1], z = s1 * p1[2] + s2 * p2[2];
    final p = Offset(_deg(math.atan2(y, x)), _deg(math.atan2(z, math.sqrt(x * x + y * y))));
    out.add(out.isEmpty ? near(p, a.dx) : near(p, out.last.dx));
  }
  return out;
}

/// Görünen bölge: boylam/enlem dikdörtgeni (left=batı, right=doğu, top=kuzey, bottom=güney).
Rect viewFor(List<Offset> pts, {double minLon = 22, double minLat = 13, double pad = 0.35}) {
  var w = pts.map((p) => p.dx).reduce(math.min), e = pts.map((p) => p.dx).reduce(math.max);
  var s = pts.map((p) => p.dy).reduce(math.min), n = pts.map((p) => p.dy).reduce(math.max);
  final cx = (w + e) / 2, cy = (s + n) / 2;
  final spanLon = math.max((e - w) * (1 + pad * 2), minLon), spanLat = math.min(150.0, math.max((n - s) * (1 + pad * 2), minLat));
  return Rect.fromLTRB(cx - spanLon / 2, cy + spanLat / 2, cx + spanLon / 2, cy - spanLat / 2);
}

/// Görünen bölgeyi tuvale oturtan eş-dikdörtgen izdüşüm (orta enlemde düzeltilmiş).
class Projection {
  Projection(Rect view, Size size) {
    final midLat = (view.top + view.bottom) / 2;
    k = math.cos(_rad(midLat));
    final spanLon = (view.right - view.left).abs() * k, spanLat = (view.top - view.bottom).abs();
    s = math.min(size.width / spanLon, size.height / spanLat);
    lonC = (view.left + view.right) / 2;
    latC = (view.top + view.bottom) / 2;
    cx = size.width / 2;
    cy = size.height / 2;
  }
  late final double k, s, lonC, latC, cx, cy;

  Offset call(Offset lonLat) => Offset(cx + (lonLat.dx - lonC) * k * s, cy - (lonLat.dy - latC) * s);

  Float64List get matrix => (Matrix4.identity()
        ..translateByDouble(cx, cy, 0, 1)
        ..scaleByDouble(k * s, -s, 1, 1)
        ..translateByDouble(-lonC, -latC, 0, 1))
      .storage;
}
