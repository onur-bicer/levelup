// Arayüz dili. Her metin yerinde iki dilde yazılır: tx('Türkçe', 'English').
// Dil Ayarlar > Dil'den değişir (kv `set.lang`); ilk açılışta Windows dili Türkçe ise tr, değilse en.
// Kayıtlı veriler (şehir anahtarları, antrenman türleri) dile göre değişmez; yalnızca gösterim değişir.

import 'tr.dart' as tr_suffix;

/// 'tr' ya da 'en'. Store açılırken ve dil değişince ayarlanır.
String lang = 'tr';

bool get isEn => lang == 'en';

/// Arayüz metni: Türkçe ve İngilizce karşılığı.
String tx(String tr, String en) => lang == 'en' ? en : tr;

/// DateFormat ve Material yerelleştirmesi için yerel ad.
String get loc => lang;

/// Haritadaki öne çıkan şehirler Türkçe adlarıyla saklanır; İngilizcede bilinen adıyla gösterilir.
const _cityEn = {
  'Batum': 'Batumi', 'Venedik': 'Venice', 'Tunus': 'Tunis', 'Beyrut': 'Beirut', 'Tiflis': 'Tbilisi',
  'Belgrad': 'Belgrade', 'Bakü': 'Baku', 'Sofya': 'Sofia', 'Lefkoşa': 'Nicosia', 'Ankara': 'Ankara',
  'Budapeşte': 'Budapest', 'Barselona': 'Barcelona', 'Bükreş': 'Bucharest', 'Lizbon': 'Lisbon', 'Oslo': 'Oslo',
  'Varşova': 'Warsaw', 'Dublin': 'Dublin', 'Milano': 'Milan', 'Münih': 'Munich', 'Prag': 'Prague',
  'Helsinki': 'Helsinki', 'Brüksel': 'Brussels', 'Cezayir': 'Algiers', 'Kiev': 'Kyiv', 'Dubai': 'Dubai',
  'Madrid': 'Madrid', 'Stockholm': 'Stockholm', 'Amsterdam': 'Amsterdam', 'Kazablanka': 'Casablanca',
  'Berlin': 'Berlin', 'Atina': 'Athens', 'Bağdat': 'Baghdad', 'Tahran': 'Tehran', 'Viyana': 'Vienna',
  'Londra': 'London', 'İstanbul': 'Istanbul', 'Riyad': 'Riyadh', 'Moskova': 'Moscow', 'Roma': 'Rome',
  'Kahire': 'Cairo', 'Paris': 'Paris', 'Antalya': 'Antalya', 'Kopenhag': 'Copenhagen', 'Trabzon': 'Trabzon',
  'Zürih': 'Zurich', 'İzmir': 'Izmir', 'Reykjavik': 'Reykjavik',
};

/// Bir yerin ekranda görünen adı. "Ad (Ülke)" biçimindeki anahtarlarda yalnızca ad çevrilir.
String placeName(String key) => isEn ? (_cityEn[key] ?? key) : key;

/// İngilizce aramada yazılan "Rome" gibi adları saklanan anahtara ("Roma") çevirir.
String? placeKeyFromEnglish(String name) {
  final n = name.toLowerCase();
  for (final e in _cityEn.entries) {
    if (e.value.toLowerCase() == n) return e.key;
  }
  return null;
}

/// "Roma'ya" / "to Rome"
String toPlace(String key) => isEn ? 'to ${placeName(key)}' : tr_suffix.dative(key);

/// "Roma'dasın" / "You're in Rome"
String youAreIn(String key) => isEn ? "You're in ${placeName(key)}" : tr_suffix.locativeYou(key);

/// Kayıtlarda Türkçe saklanan seçeneklerin (hedef kategorisi, zorluk, antrenman türü) ekrandaki adı.
const _dataEn = {
  'Eğitim': 'Education', 'Kariyer': 'Career', 'Sağlık': 'Health', 'Kişisel': 'Personal', 'Proje': 'Project',
  'Kolay': 'Easy', 'Orta': 'Medium', 'Ağır': 'Hard', 'Çok Ağır': 'Very hard', 'Kardio': 'Cardio', 'Leg': 'Legs',
};

String dataLabel(String value) => isEn ? (_dataEn[value] ?? value) : value;

/// Yüzde: Türkçede "%60", İngilizcede "60%".
String pct(Object v) => isEn ? '$v%' : '%$v';
