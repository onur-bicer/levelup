// Özel adlara ünlü uyumuna göre ek getirir: Roma'ya, Paris'e, Paris'te, Prag'da.

const _vowels = 'aeıioöuüAEIİOÖUÜ';
const _back = 'aıouAIOU';
const _hard = 'fstkçşhpFSTKÇŞHP';

String _lastVowel(String s) {
  for (var i = s.length - 1; i >= 0; i--) {
    if (_vowels.contains(s[i])) return s[i];
  }
  return 'e';
}

bool _isBack(String s) => _back.contains(_lastVowel(s));

/// -(y)a / -(y)e : Roma'ya, Berlin'e
String dative(String name) {
  final v = _vowels.contains(name[name.length - 1]);
  return "$name'${v ? 'y' : ''}${_isBack(name) ? 'a' : 'e'}";
}

/// -da/-de/-ta/-te : Roma'da, Paris'te
String locative(String name) {
  final hard = _hard.contains(name[name.length - 1]);
  return "$name'${hard ? 't' : 'd'}${_isBack(name) ? 'a' : 'e'}";
}

/// "Roma'dasın", "Paris'tesin"
String locativeYou(String name) => '${locative(name)}${_isBack(name) ? 'sın' : 'sin'}';
