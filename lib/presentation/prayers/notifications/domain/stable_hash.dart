import 'dart:convert' show utf8;

/// بصمة ثابتة عبر التشغيلات والأجهزة (FNV-1a بطول 64 بت) لنص قانوني.
///
/// `String.hashCode` لا يضمن الثبات بين التشغيلات، والبصمة هنا تُحفظ
/// وتُقارن لاحقًا (وفي Swift أيضًا كنص معتم)، فتُحسب صراحة.
String stableHash(String canonical) {
  const offsetBasis = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  var hash = offsetBasis;
  for (final byte in utf8.encode(canonical)) {
    hash ^= byte;
    // الضرب يلتف على 64 بت في Dart الأصلية، وهو المطلوب في FNV.
    hash *= prime;
  }
  // int موقَّع في Dart، فيُكتب كل نصف من 32 بت على حدة.
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return half(hash >>> 32) + half(hash);
}
