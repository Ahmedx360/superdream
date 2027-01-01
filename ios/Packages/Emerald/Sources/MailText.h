#pragma once
#include "GameRead.h"
#include <string.h>

// The same byte can be a French accent or a kana. Fixed records have a
// language, while expanded names in the PC and its questions switch fonts
// with FC 15 / FC 16. Never interpret an unknown control as a printable byte.
static const char *glyph(unsigned b, bool japanese, char ascii[2]) {
  static const char kana[][4] = {
      "あ", "い", "う", "え", "お", "か", "き", "く", "け", "こ", "さ", "し",
      "す", "せ", "そ", "た", "ち", "つ", "て", "と", "な", "に", "ぬ", "ね",
      "の", "は", "ひ", "ふ", "へ", "ほ", "ま", "み", "む", "め", "も", "や",
      "ゆ", "よ", "ら", "り", "る", "れ", "ろ", "わ", "を", "ん", "ぁ", "ぃ",
      "ぅ", "ぇ", "ぉ", "ゃ", "ゅ", "ょ", "が", "ぎ", "ぐ", "げ", "ご", "ざ",
      "じ", "ず", "ぜ", "ぞ", "だ", "ぢ", "づ", "で", "ど", "ば", "び", "ぶ",
      "べ", "ぼ", "ぱ", "ぴ", "ぷ", "ぺ", "ぽ", "っ", "ア", "イ", "ウ", "エ",
      "オ", "カ", "キ", "ク", "ケ", "コ", "サ", "シ", "ス", "セ", "ソ", "タ",
      "チ", "ツ", "テ", "ト", "ナ", "ニ", "ヌ", "ネ", "ノ", "ハ", "ヒ", "フ",
      "ヘ", "ホ", "マ", "ミ", "ム", "メ", "モ", "ヤ", "ユ", "ヨ", "ラ", "リ",
      "ル", "レ", "ロ", "ワ", "ヲ", "ン", "ァ", "ィ", "ゥ", "ェ", "ォ", "ャ",
      "ュ", "ョ", "ガ", "ギ", "グ", "ゲ", "ゴ", "ザ", "ジ", "ズ", "ゼ", "ゾ",
      "ダ", "ヂ", "ヅ", "デ", "ド", "バ", "ビ", "ブ", "ベ", "ボ", "パ", "ピ",
      "プ", "ペ", "ポ", "ッ"};
  static const char *const
      symbols[256] = {" ",          "À",          "Á",          "Â",
                      "Ç",          "È",          "É",          "Ê",
                      "Ë",          "Ì",          NULL,         "Î",
                      "Ï",          "Ò",          "Ó",          "Ô",
                      "Œ",          "Ù",          "Ú",          "Û",
                      "Ñ",          "ß",          "à",          "á",
                      NULL,         "ç",          "è",          "é",
                      "ê",          "ë",          "ì",          NULL,
                      "î",          "ï",          "ò",          "ó",
                      "ô",          "œ",          "ù",          "ú",
                      "û",          "ñ",          "º",          "ª",
                      [0x2d] = "&", "+",          [0x35] = "=", ";",
                      [0x51] = "¿", "¡",          [0x5b] = "%", "(",
                      ")",          [0x68] = "â", [0x6f] = "í", [0x79] = "↑",
                      "↓",          "←",          "→",          [0xab] = "!",
                      "?",          ".",          "-",          "·",
                      "…",          "“",          "”",          "‘",
                      "’",          "♂",          "♀",          "₽",
                      ",",          "×",          "/",          [0xf0] = ":",
                      "Ä",          "Ö",          "Ü",          "ä",
                      "ö",          "ü"};
  if (japanese) {
    if (b && b <= 0xa0)
      return kana[b - 1];
    if (b == 0xad)
      return "。";
    if (b == 0xae)
      return "ー";
    if (b == 0xaf)
      return "・";
  }
  if (b >= 187 && b <= 212)
    ascii[0] = 'A' + b - 187;
  else if (b >= 213 && b <= 238)
    ascii[0] = 'a' + b - 213;
  else if (b >= 161 && b <= 170)
    ascii[0] = '0' + b - 161;
  else
    return symbols[b];
  return ascii;
}

enum TextKind { Expanded, WesternName, JapaneseName };
static bool pcText(const GameReadPort *c, unsigned p, unsigned length,
                   char *out, size_t capacity, enum TextKind kind) {
  bool japanese = kind == JapaneseName;
  size_t used = 0;
  for (unsigned i = 0; i < length; i++) {
    unsigned b = c->byte(p + i);
    if (b == 255)
      return used && (!japanese || kind == JapaneseName);
    if (b == 0xfc && kind == Expanded) {
      if (++i >= length || c->byte(p + i) != (japanese ? 0x16 : 0x15))
        return false;
      japanese = !japanese;
      continue;
    }
    char ascii[2] = {0};
    const char *s =
        b == 0xfe && kind == Expanded ? " " : glyph(b, japanese, ascii);
    if (!s)
      return false;
    size_t n = strlen(s);
    if (used + n >= capacity)
      return false;
    memcpy(out + used, s, n + 1);
    used += n;
  }
  return used && kind != Expanded; // Fixed-width records need not end in FF.
}
