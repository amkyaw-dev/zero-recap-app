import 'package:flutter/services.dart' show rootBundle;

/// Dart port of the Nara Mini v1 text frontend (Apache-2.0, Nara contributors,
/// https://huggingface.co/YeeNyunn/nara-mini-v1). Mirrors the released Python
/// pipeline: number verbalisation, name replacement and the Burmese rule G2P.
class NaraFrontend {
  static const String _lexAsset = 'assets/nara/frontend/lexicon_exceptions.tsv';
  static const String _minedAsset = 'assets/nara/frontend/mined_rules.tsv';

  static Map<String, String> _lex = {};
  static List<String> _lexKeys = [];
  static Set<String> _minedV = {};
  static Set<String> _minedS = {};
  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    final lex = await rootBundle.loadString(_lexAsset);
    final mined = await rootBundle.loadString(_minedAsset);
    loadTables(lex, mined);
  }

  /// Loads the lexicon and mined-rule tables from TSV text.
  static void loadTables(String lexTsv, String minedTsv) {
    final lex = <String, String>{};
    for (final line in lexTsv.split('\n')) {
      final trimmed = line.trimRight();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final parts = trimmed.split('\t');
      if (parts.length < 2) continue;
      final k = normalize(parts[0])
          .replaceAll('ော်', '\ue001')
          .replaceAll('ေါ်', '\ue001');
      lex[k] = parts[1].trim();
    }
    _lex = lex;
    _lexKeys = lex.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    final v = <String>{};
    final s = <String>{};
    for (final line in minedTsv.split('\n')) {
      final trimmed = line.trimRight();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      final parts = trimmed.split('\t');
      if (parts.length < 3) continue;
      final entry = '${parts[1]}\t${parts[2].trim()}';
      if (parts[0] == 'voicing') {
        v.add(entry);
      } else {
        s.add(entry);
      }
    }
    _minedV = v;
    _minedS = s;
    _loaded = true;
  }

  // ------------------------------------------------------------ normalize

  static const List<List<String>> _indepToA = [
    ['ဣ', 'အိ'],
    ['ဤ', 'အီ'],
    ['ဥ', 'အု'],
    ['ဦ', 'အူ'],
    ['ဧ', 'အေ'],
    ['ဩ', 'အော'],
    ['ဪ', 'အော်'],
  ];
  static final RegExp _stack = RegExp('([\u1000-\u1021])\u1039');

  static String normalize(String text) {
    var t = text.replaceAll('\u200b', '').replaceAll('\ufeff', '');
    t = t.replaceAll('့်', '့်');
    t = t.replaceAll('သြော်', 'ဪ');
    t = t.replaceAll('သြ', 'ဩ');
    for (final pair in _indepToA) {
      t = t.replaceAll(pair[0], pair[1]);
    }
    t = t.replaceAll('င်္', 'င်');
    t = t.replaceAllMapped(_stack, (m) => '${m[1]}်');
    t = t.replaceAll('ဿ', 'သ်သ');
    t = t.replaceAll('၎င်း', 'လည်းကောင်း');
    t = t
        .replaceAll('၌', 'နှိုက်')
        .replaceAll('၍', 'ရွေ့')
        .replaceAll('၏', 'အိ');
    return t;
  }

  // ------------------------------------------------------- numbers (my)

  static const List<String> _digits = [
    'သုည',
    'တစ်',
    'နှစ်',
    'သုံး',
    'လေး',
    'ငါး',
    'ခြောက်',
    'ခုနစ်',
    'ရှစ်',
    'ကိုး'
  ];
  static const Map<int, String> _places = {
    1: 'ဆယ်',
    2: 'ရာ',
    3: 'ထောင်',
    4: 'သောင်း'
  };
  static const Map<String, String> _creaky = {
    'ဆယ်': 'ဆယ့်',
    'ရာ': 'ရာ့',
    'ထောင်': 'ထောင့်'
  };
  static final RegExp _waRun = RegExp('(?:[၀-၉]|ဝ(?![ါ-ှ]))+');
  static const String _d = '[0-9၀-၉]';
  static final RegExp _num = RegExp(
      '(?<int>$_d{1,3}(?:,$_d{3})+|$_d+)(?:\\.(?<frac>$_d+))?(?<k>[kK](?![A-Za-z]))?(?<pct>\\s?%)?(?<cur>\\s?(?:Ks|KS|ks|MMK|mmk|Kyats?|kyats?)\\b)?');

  static String _belowLakh(int n) {
    final s = n.toString();
    final parts = <List<Object>>[];
    for (var i = 0; i < s.length; i++) {
      final digit = int.parse(s[i]);
      final place = s.length - 1 - i;
      if (digit != 0) parts.add([digit, place]);
    }
    final words = <String>[];
    for (var j = 0; j < parts.length; j++) {
      final digit = parts[j][0] as int;
      final place = parts[j][1] as int;
      if (place == 0) {
        words.add(_digits[digit]);
        continue;
      }
      var unit = _places[place] ?? '';
      if (j < parts.length - 1) unit = _creaky[unit] ?? unit;
      final lead = (digit == 1 && place == 1 && j == 0) ? '' : _digits[digit];
      words.add('$lead$unit');
    }
    return words.join();
  }

  static String numberWords(int n) {
    if (n == 0) return _digits[0];
    if (n < 100000) return _belowLakh(n);
    final lakhs = n ~/ 100000;
    final rest = n % 100000;
    return '${numberWords(lakhs)}သိန်း${rest != 0 ? _belowLakh(rest) : ''}';
  }

  static String _digitByDigit(String s) {
    return s.split('').map((c) => _digits[int.parse(c)]).join(' ');
  }

  static const Map<String, String> _myToAscii = {
    '၀': '0',
    '၁': '1',
    '၂': '2',
    '၃': '3',
    '၄': '4',
    '၅': '5',
    '၆': '6',
    '၇': '7',
    '၈': '8',
    '၉': '9',
  };

  static String _say(Match match) {
    final m = match as RegExpMatch;
    final rawInt = (m.namedGroup('int') ?? '')
        .split('')
        .map((c) => _myToAscii[c] ?? c)
        .join()
        .replaceAll(',', '');
    final fracRaw = m.namedGroup('frac');
    String out;
    if ((rawInt.length > 1 && rawInt.startsWith('0') && fracRaw == null) ||
        rawInt.length > 10) {
      out = _digitByDigit(rawInt);
    } else {
      var n = int.parse(rawInt);
      if ((m.namedGroup('k') ?? '').isNotEmpty) n *= 1000;
      out = numberWords(n);
      if (fracRaw != null) {
        final frac = fracRaw.split('').map((c) => _myToAscii[c] ?? c).join();
        out += ' ဒသမ ${_digitByDigit(frac)}';
      }
    }
    if ((m.namedGroup('pct') ?? '').isNotEmpty) out += ' ရာခိုင်နှုန်း';
    if ((m.namedGroup('cur') ?? '').isNotEmpty) out += ' ကျပ်';
    return ' $out ';
  }

  static String verbalize(String text) {
    if (!RegExp(_d).hasMatch(text)) return text;
    var t = text.replaceAllMapped(_waRun, (m) {
      final s = m.group(0)!;
      return RegExp('[၀-၉]').hasMatch(s) ? s.replaceAll('ဝ', '၀') : s;
    });
    t = t.replaceAllMapped(_num, _say);
    t = t.replaceAll(RegExp('[ \\t]{2,}'), ' ');
    return t.replaceAllMapped(RegExp(' (?=[!?.,။၊])'), (_) => '').trim();
  }

  // --------------------------------------------------------- names (replace)

  static const Map<String, String> _nameMap = {
    'ma': 'ma→',
    'daw': 'dɔ→',
    'ko': 'ko→',
    'u': 'ʔu↗',
    'tin': 'tiɴ→',
    'shwe': 'ʃwe→',
    'aung': 'ʔaʊɴ→',
    'kyaw': 'ʧɔ→',
    'zaw': 'zɔ→',
    'hla': 'ʰla→',
    'htet': 'tʰɛʔ',
    'naing': 'naɪɴ→',
    'thu': 'θu→',
    'moe': 'mo↗',
    'myat': 'mjaʔ',
    'min': 'miɴ→',
    'nyunt': 'ɲʊɴ↓',
    'khin': 'kʰiɴ→',
    'mya': 'mja↗',
    'hnin': 'ʰniɴ→',
    'su': 'su→',
    'phyo': 'pʰjo↗',
    'htun': 'tʰʊɴ→',
    'tun': 'tʊɴ→',
    'oo': 'ʔu↗',
    'zin': 'ziɴ→',
    'thet': 'θɛʔ',
    'nay': 'ne→',
    'lin': 'liɴ→',
    'kaung': 'kaʊɴ→',
    'shein': 'ʃeɪɴ→',
    'hein': 'heɪɴ→',
    'myo': 'mjo↗',
    'thant': 'θaɴ↓',
    'san': 'saɴ↗',
    'win': 'wɪɴ→',
    'may': 'me→',
    'soe': 'so↗',
    'ye': 'jɛ↗',
    'wai': 'we→',
    'thida': 'θi→ də ɡa→',
  };
  static const Set<String> _ambig = {
    'win',
    'may',
    'san',
    'u',
    'so',
    'soe',
    'ye',
    'tin',
    'ma'
  };
  static final RegExp _nameWord = RegExp(r'\b[A-Z][a-z]+\b|\bU\b');

  static String replaceNames(String text) {
    final words = _nameWord.allMatches(text).toList();
    final keep = <int>{};
    for (var i = 0; i < words.length; i++) {
      final w = words[i].group(0)!.toLowerCase();
      if (!_nameMap.containsKey(w)) continue;
      if (_ambig.contains(w)) {
        final prevOk = i > 0 &&
            _nameMap.containsKey(words[i - 1].group(0)!.toLowerCase()) &&
            text.substring(words[i - 1].end, words[i].start).trim().isEmpty;
        final nextOk = i + 1 < words.length &&
            _nameMap.containsKey(words[i + 1].group(0)!.toLowerCase()) &&
            text.substring(words[i].end, words[i + 1].start).trim().isEmpty;
        if (!prevOk && !nextOk) continue;
      }
      keep.add(i);
    }
    final out = StringBuffer();
    var last = 0;
    for (var i = 0; i < words.length; i++) {
      if (!keep.contains(i)) continue;
      out.write(text.substring(last, words[i].start));
      out.write(_nameMap[words[i].group(0)!.toLowerCase()]);
      last = words[i].end;
    }
    out.write(text.substring(last));
    return out.toString();
  }

  // ------------------------------------------------------ Burmese G2P rules

  static const Map<String, String> _onset = {
    'က': 'k',
    'ခ': 'kʰ',
    'ဂ': 'g',
    'ဃ': 'g',
    'င': 'ŋ',
    'စ': 's',
    'ဆ': 'sʰ',
    'ဇ': 'z',
    'ဈ': 'z',
    'ည': 'ɲ',
    'ဉ': 'ɲ',
    'ဋ': 't',
    'ဌ': 'tʰ',
    'ဍ': 'd',
    'ဎ': 'd',
    'ဏ': 'n',
    'တ': 't',
    'ထ': 'tʰ',
    'ဒ': 'd',
    'ဓ': 'd',
    'န': 'n',
    'ပ': 'p',
    'ဖ': 'pʰ',
    'ဗ': 'b',
    'ဘ': 'b',
    'မ': 'm',
    'ယ': 'j',
    'ရ': 'j',
    'လ': 'l',
    'ဝ': 'w',
    'သ': 'θ',
    'ဟ': 'h',
    'ဠ': 'l',
    'အ': 'ʔ',
  };
  static const Map<String, String> _velarPal = {
    'k': 'tɕ',
    'kʰ': 'tɕʰ',
    'g': 'dʑ'
  };
  static const Map<String, String> _aspirate = {
    'm': 'm̥',
    'n': 'n̥',
    'ɲ': 'ɲ̥',
    'ŋ': 'ŋ̊',
    'l': 'l̥',
    'j': 'ʃ',
    'w': 'w̥'
  };
  static const Map<String, List<String>> _indepSyl = {
    'ဣ': ['ʔ', 'i', 'ˀ'],
    'ဤ': ['ʔ', 'i', '˧'],
    'ဥ': ['ʔ', 'u', 'ˀ'],
    'ဦ': ['ʔ', 'u', '˧'],
    'ဧ': ['ʔ', 'e', '˧'],
    'ဩ': ['ʔ', 'ɔ', '˥'],
    'ဪ': ['ʔ', 'ɔ', '˧'],
  };
  static const Map<String, List<String?>> _vowels = {
    '': ['a', 'ˀ'],
    'ာ': ['a', '˧'],
    'ိ': ['i', 'ˀ'],
    'ီ': ['i', '˧'],
    'ု': ['u', 'ˀ'],
    'ူ': ['u', '˧'],
    'ေ': ['e', '˧'],
    'ဲ': ['ɛ', '˥'],
    'ော': ['ɔ', '˥'],
    'ို': ['o', '˧'],
  };
  static const String _fK = 'ကဂ';
  static const String _fS = 'စဇ';
  static const String _fT = 'တဒပဗဋဍသ';
  static const String _fN = 'နမဏ';
  static const String _fNg = 'င';
  static const String _fNy = 'ဉ';
  static const Map<String, String> _rhymeClosed = {
    '|F_K': 'ɛʔ',
    '|F_S': 'ɪʔ',
    '|F_T': 'aʔ',
    'ိ|F_T': 'eɪʔ',
    'ု|F_T': 'oʊʔ',
    'ွ|F_T': 'ʊʔ',
    'ို|F_K': 'aɪʔ',
    'ော|F_K': 'aʊʔ',
    'ွ|F_S': 'ɪʔ',
    'ိ|F_S': 'ɪʔ',
    'ု|F_S': 'ʊʔ',
    '|F_NG': 'ɪɴ',
    '|F_NY': 'ɪɴ',
    '|F_N': 'aɴ',
    'ာ|F_T': 'aʔ',
    'ာ|F_N': 'aɴ',
    'ေ|F_T': 'ɪʔ',
    'ု|F_K': 'oʊʔ',
    'ာ|F_NY': 'ɪɴ',
    'ိ|F_K': 'eɪʔ',
    'ိ|F_NG': 'eɪɴ',
    'ို|F_N': 'aɪɴ',
    'ိ|F_N': 'eɪɴ',
    'ု|F_N': 'oʊɴ',
    'ွ|F_N': 'ʊɴ',
    'ို|F_NG': 'aɪɴ',
    'ော|F_NG': 'aʊɴ',
  };
  static const Map<String, String> _punct = {
    '၊': ',',
    '။': '.',
    ',': ',',
    '.': '.',
    '?': '?',
    '!': '!',
    ' ': ' '
  };
  static final RegExp _consRe =
      RegExp('[\u1000-\u1021\u1023-\u1027\u1029\u102A]');
  static final RegExp _latinRunRe = RegExp("[A-Za-z][A-Za-z']*");
  static const String _midSyl = 'ါာိီုူေဲံ့း်ျြွှ';
  static const Map<String, String> _voiceMap = {
    'k': 'g',
    'kʰ': 'g',
    's': 'z',
    'sʰ': 'z',
    't': 'd',
    'tʰ': 'd',
    'p': 'b',
    'pʰ': 'b',
    'tɕ': 'dʑ',
    'tɕʰ': 'dʑ',
    'θ': 'ð',
  };
  static const Set<String> _classifiers = {
    'ယောက်',
    'ခု',
    'ခါ',
    'နေ့',
    'ချက်',
    'ချောင်း',
    'လုံး',
    'ဖက်',
    'ကောင်',
    'ရက်',
    'မျိုး',
    'ပတ်',
    'ခေါက်',
    'စု',
    'ပါး',
    'စီး',
    'ဆူ',
    'ရွက်',
    'စောင်',
    'လက်',
    'ပင်',
    'အုပ်',
    'ထည်',
    'ခွန်း',
    'လှမ်း',
    'ဝိုင်း',
    'သျှူး',
    'ချောင်',
    'နာရီ',
    'မိနစ်',
    'လ',
    'နှစ်',
    'ကြိမ်',
    'ဦး',
    'ပုဒ်',
    'ခန်း',
    'တန်း'
  };
  static const String _cons = '\u1000-\u1021';

  static String? _finalClass(String c) {
    if (_fK.contains(c)) return 'F_K';
    if (_fS.contains(c)) return 'F_S';
    if (_fT.contains(c)) return 'F_T';
    if (_fN.contains(c)) return 'F_N';
    if (_fNg.contains(c)) return 'F_NG';
    if (_fNy.contains(c)) return 'F_NY';
    return null;
  }

  static List<String> _splitSyllables(String text) {
    final out = <String>[];
    var cur = '';
    var i = 0;
    final n = text.length;
    while (i < n) {
      final ch = text[i];
      if (_consRe.hasMatch(ch)) {
        final isFinal = i + 1 < n && text[i + 1] == '်';
        if (cur.isNotEmpty && !isFinal) {
          out.add(cur);
          cur = ch;
        } else {
          cur += ch;
        }
        i += 1;
      } else if ('ါာိီုူေဲံ့း်ျြွှ\ue001'.contains(ch)) {
        cur += ch;
        i += 1;
      } else {
        if (cur.isNotEmpty) {
          out.add(cur);
          cur = '';
        }
        final m = _latinRunRe.matchAsPrefix(text, i);
        if (m != null) {
          out.add(m.group(0)!);
          i = m.end;
          continue;
        }
        out.add(ch);
        i += 1;
      }
    }
    if (cur.isNotEmpty) out.add(cur);
    return out;
  }

  static final RegExp _sylRe = RegExp(
      '^([$_cons])([ျြွှ]*)([ါာိီုူေဲ]*)(?:([$_cons])်)?(ံ?)(့?)(း?)(့?)\$');

  static String? parseSyllable(String s) {
    if (_indepSyl.containsKey(s)) {
      final p = _indepSyl[s]!;
      return '${p[0]}-${p[1]}-${p[2]}';
    }
    final m = _sylRe.firstMatch(s);
    if (m == null) return null;
    final base = m.group(1)!;
    final meds = m.group(2)!;
    var vows = m.group(3)!;
    final fin = m.group(4);
    final anusvara = m.group(5)!;
    final dot1 = m.group(6)!;
    final visarga = m.group(7)!;
    final dot2 = m.group(8)!;
    final dot = dot1.isNotEmpty ? dot1 : dot2;
    var onset = _onset[base];
    if (onset == null) return null;
    var medial = '';
    if (meds.contains('ှ')) onset = _aspirate[onset] ?? onset;
    if (meds.contains('ျ') || meds.contains('ြ')) {
      if (_velarPal.containsKey(onset)) {
        onset = _velarPal[onset]!;
      } else if (onset == 'ŋ') {
        onset = 'ɲ';
      } else if (onset == 'ʃ') {
        // pass
      } else if (onset == 'j') {
        // pass
      } else {
        medial = 'j';
      }
    }
    var hasW = meds.contains('ွ');
    vows = vows.replaceAll('ါ', 'ာ');
    const order = 'ေိီုူာဲ';
    final chars = vows.split('')
      ..sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    var vkey = chars.join();
    if (vkey == 'ော' || vkey == 'ို') {
      // keep
    }
    String? rhyme;
    String? tone;
    if (fin != null || anusvara.isNotEmpty) {
      final fc = anusvara.isNotEmpty ? 'F_N' : _finalClass(fin!);
      if (fin != null && 'ယ'.contains(fin)) {
        rhyme = vkey == 'ို' ? 'o' : 'ɛ';
        tone = '˧';
      } else if (fin != null && 'လဟ'.contains(fin)) {
        final v = _vowels[vkey];
        if (v == null || v[0] == null) return null;
        rhyme = v[0]!;
        tone = '˧';
      } else if (fin != null && fin == 'ည') {
        rhyme = vkey == 'ေ' ? 'ɛ' : 'e';
        tone = '˧';
      } else if (fc != null) {
        final wkey = (hasW && _rhymeClosed.containsKey('ွ|$fc') && vkey.isEmpty)
            ? 'ွ'
            : vkey;
        if (wkey == 'ွ') hasW = false;
        rhyme = _rhymeClosed['$wkey|$fc'];
        if (rhyme == null) return null;
        if (base == 'ဝ' && vkey.isEmpty) {
          if (rhyme == 'aʔ') rhyme = 'ʊʔ';
          if (rhyme == 'aɴ') rhyme = 'ʊɴ';
        }
        tone = rhyme.endsWith('ʔ') ? null : '˧';
      } else {
        return null;
      }
    } else {
      final v = _vowels[vkey];
      if (v == null || v[0] == null) return null;
      rhyme = v[0]!;
      tone = v[1];
    }
    if (tone != null) {
      if (visarga.isNotEmpty) {
        tone = '˥';
      } else if (dot.isNotEmpty) {
        tone = 'ˀ';
      }
    }
    final parts = <String>[onset];
    if (hasW) medial = medial.isEmpty ? 'w' : '${medial}w';
    if (medial.isNotEmpty) parts.add(medial);
    parts.add(rhyme);
    if (tone != null) parts.add(tone);
    return parts.join('-');
  }

  static bool _titReduces(List<String> chunk, int i) {
    final nxt = chunk[i + 1];
    if (_classifiers.contains(nxt)) return true;
    if (i > 0) {
      final big = [chunk[i - 1], chunk[i]];
      if (i + 2 < chunk.length + 1 && i + 1 < chunk.length) {
        final slice =
            chunk.sublist(i + 1, i + 3 > chunk.length ? chunk.length : i + 3);
        if (slice.length == 2 && slice[0] == big[0] && slice[1] == big[1]) {
          return false;
        }
      }
      if (i >= 3 && chunk[i - 3] == big[0] && chunk[i - 2] == big[1]) {
        return false;
      }
      if (chunk[i - 1] == nxt) return false;
    }
    return true;
  }

  static List<String?> _applyMined(List<String> chunk, List<String?> parses) {
    final out = List<String?>.from(parses);
    for (var i = 0; i < chunk.length && i < out.length; i++) {
      final syl = chunk[i];
      final p = out[i];
      if (p == null) continue;
      final parts = p.split('-');
      if (syl == 'တစ်' && i + 1 < chunk.length && _titReduces(chunk, i)) {
        out[i] = 't-ə';
        continue;
      }
      if (i > 0 &&
          _minedV.contains('${chunk[i - 1]}\t$syl') &&
          _voiceMap.containsKey(parts[0])) {
        parts[0] = _voiceMap[parts[0]]!;
        out[i] = parts.join('-');
      }
      if (i + 1 < chunk.length && _minedS.contains('${chunk[i + 1]}\t$syl')) {
        out[i] = '${parts[0]}-ə';
      }
    }
    return out;
  }

  static bool _isEnToken(String tok) {
    return !tok.contains('-') && RegExp('[A-Za-zæðθŋʒɐ-ʯᵻˈˌː]').hasMatch(tok);
  }

  /// Returns IPA phonemes (space separated) for [text], or null pieces are
  /// skipped like the Python frontend does.
  static String g2p(String text) {
    var t = normalize(text);
    t = t.replaceAll('ော်', '\ue001').replaceAll('ေါ်', '\ue001');
    final out = <String>[];
    final chunks = <List<String>>[];
    var i = 0;
    final n = t.length;
    while (i < n) {
      String? hit;
      for (final k in _lexKeys) {
        if (t.startsWith(k, i)) {
          final j = i + k.length;
          if (j < n && _midSyl.contains(t[j])) continue;
          hit = k;
          break;
        }
      }
      if (hit != null) {
        chunks.add(['PHON', _lex[hit]!]);
        i += hit.length;
      } else {
        chunks.add(['RAW', t[i]]);
        i += 1;
      }
    }

    void flush(String buf) {
      final syls = _splitSyllables(buf);
      final runsyl = <String>[];
      void closeRun() {
        if (runsyl.isEmpty) return;
        final parses = <String?>[];
        for (final s in runsyl) {
          String? p;
          if (s == '\ue001') {
            p = 'ʔ-ɔ-˧';
          } else if (s.contains('\ue001')) {
            p = parseSyllable(s.replaceAll('\ue001', 'ော'));
            if (p != null) p = p.replaceFirst(RegExp('ɔ-˥\$'), 'ɔ-˧');
          } else {
            p = parseSyllable(s);
          }
          parses.add(p);
        }
        for (final p in _applyMined(runsyl, parses)) {
          if (p != null) out.add(p);
        }
        runsyl.clear();
      }

      for (final syl in syls) {
        if (_consRe.hasMatch(syl.isNotEmpty ? syl[0] : '') ||
            syl.contains('\ue001')) {
          runsyl.add(syl);
        } else {
          closeRun();
          if (_punct.containsKey(syl)) {
            out.add(_punct[syl]!);
          } else if (syl.trim().isNotEmpty) {
            out.add(syl);
          } else {
            out.add(' ');
          }
        }
      }
      closeRun();
    }

    var buf = '';
    for (final c in chunks) {
      if (c[0] == 'RAW') {
        buf += c[1];
      } else {
        if (buf.isNotEmpty) {
          flush(buf);
          buf = '';
        }
        out.add(c[1]);
      }
    }
    if (buf.isNotEmpty) flush(buf);

    final merged = <String>[];
    for (var idx = 0; idx < out.length; idx++) {
      final tok = out[idx];
      if (tok == ' ') {
        String? nxt;
        for (var j = idx + 1; j < out.length; j++) {
          if (out[j] != ' ') {
            nxt = out[j];
            break;
          }
        }
        if (merged.isNotEmpty &&
            !const [',', '.', '?', '!'].contains(merged.last) &&
            !_isEnToken(merged.last) &&
            (nxt == null || !_isEnToken(nxt))) {
          merged.add(',');
        }
      } else if (const ['.', '?', '!', ','].contains(tok)) {
        if (merged.isNotEmpty && merged.last == ',') {
          merged[merged.length - 1] = tok;
        } else if (merged.isNotEmpty &&
            const ['.', '?', '!'].contains(merged.last)) {
          if (tok != merged.last) merged.add(tok);
        } else {
          merged.add(tok);
        }
      } else {
        merged.add(tok);
      }
    }
    while (merged.isNotEmpty && merged.last == ',') {
      merged.removeLast();
    }
    while (merged.isNotEmpty &&
        const [',', '.', '?', '!'].contains(merged.first)) {
      merged.removeAt(0);
    }
    return merged.join(' ');
  }

  // ------------------------------------------------------------ char map

  static const Map<String, String> _charMap = {
    'k': 'k',
    'g': 'ɡ',
    'ŋ': 'ŋ',
    's': 's',
    'z': 'z',
    'ɲ': 'ɲ',
    't': 't',
    'd': 'd',
    'n': 'n',
    'p': 'p',
    'b': 'b',
    'm': 'm',
    'j': 'j',
    'r': 'r',
    'l': 'l',
    'w': 'w',
    'θ': 'θ',
    'ð': 'ð',
    'h': 'h',
    'ʔ': 'ʔ',
    'ʃ': 'ʃ',
    'f': 'f',
    'kʰ': 'kʰ',
    'sʰ': 'sʰ',
    'tʰ': 'tʰ',
    'pʰ': 'pʰ',
    'tɕ': 'ʧ',
    'tɕʰ': 'ʧʰ',
    'dʑ': 'ʤ',
    'm̥': 'ʰm',
    'n̥': 'ʰn',
    'ɲ̥': 'ʰɲ',
    'ŋ̊': 'ʰŋ',
    'l̥': 'ʰl',
    'w̥': 'w',
    'a': 'a',
    'i': 'i',
    'u': 'u',
    'e': 'e',
    'ɛ': 'ɛ',
    'ɔ': 'ɔ',
    'o': 'o',
    'ə': 'ə',
    'ɴ': 'ɴ',
    'ʔfin': 'ʔ',
    'eɪ': 'A',
    'oʊ': 'O',
    'aɪ': 'I',
    'aʊ': 'W',
    '˧': '→',
    '˥': '↗',
    'ˀ': '↓',
  };
  static const Map<String, List<String>> _rhymeSplit = {
    'ɪɴ': ['i', 'ɴ'],
    'aɴ': ['a', 'ɴ'],
    'eɪɴ': ['A', 'ɴ'],
    'oʊɴ': ['O', 'ɴ'],
    'ʊɴ': ['u', 'ɴ'],
    'aɪɴ': ['I', 'ɴ'],
    'aʊɴ': ['W', 'ɴ'],
    'ɪʔ': ['i', 'ʔ'],
    'ʊʔ': ['u', 'ʔ'],
    'aʔ': ['a', 'ʔ'],
    'ɛʔ': ['ɛ', 'ʔ'],
    'eɪʔ': ['A', 'ʔ'],
    'oʊʔ': ['O', 'ʔ'],
    'aɪʔ': ['I', 'ʔ'],
    'aʊʔ': ['W', 'ʔ'],
    'a': ['a'],
    'i': ['i'],
    'u': ['u'],
    'e': ['e'],
    'ɛ': ['ɛ'],
    'ɔ': ['ɔ'],
    'o': ['o'],
    'ə': ['ə'],
  };

  static String sylToChars(String syl) {
    final parts = syl.split('-');
    String? tone;
    if (const ['˧', '˥', 'ˀ'].contains(parts.last)) {
      tone = parts.last;
      parts.removeLast();
    }
    final onset = parts[0];
    final meds = parts.sublist(1, parts.length - 1);
    final rhyme = parts.last;
    final out = StringBuffer(_charMap[onset] ?? onset);
    for (final m in meds) {
      out.write(_charMap[m] ?? m);
    }
    final rhymeParts = _rhymeSplit[rhyme] ?? [rhyme];
    for (final c in rhymeParts) {
      out.write(_charMap[c] ?? c);
    }
    if (tone != null) out.write(_charMap[tone] ?? tone);
    return out.toString();
  }

  static String phonemize(String text) {
    final phon = g2p(text);
    final out = <String>[];
    for (final tok in phon.split(' ')) {
      if (tok.isEmpty) continue;
      try {
        if (const [',', '.', '?', '!'].contains(tok)) {
          out.add(tok);
        } else if (tok.contains('-') || _rhymeSplit.containsKey(tok)) {
          out.add(tok.contains('-') ? sylToChars(tok) : tok);
        } else if (RegExp('[A-Za-zæðθŋʒɐ-ʯᵻˈˌː]').hasMatch(tok)) {
          out.add(tok);
        } else if (tok[0] != '_' && !RegExp(r'^[\d\s]').hasMatch(tok)) {
          out.add(sylToChars(tok));
        }
      } catch (_) {
        // skip tokens that cannot be mapped, like the Python frontend
      }
    }
    return out.join(' ');
  }

  /// Replaces Latin runs with phonemes. Without an on-device espeak the
  /// English runs are left untouched so they are passed through to the voice
  /// only when the bundled espeak dictionary can phonemise them.
  static String toTokens(String text, {Map<String, String>? englishLexicon}) {
    if (!RegExp('[A-Za-z]').hasMatch(text)) return text;
    if (englishLexicon == null || englishLexicon.isEmpty) return text;
    final runRe = RegExp(r"[A-Za-z][A-Za-z'\-\. ]*[A-Za-z]|[A-Za-z]");
    final out = StringBuffer();
    var last = 0;
    for (final m in runRe.allMatches(text)) {
      out.write(text.substring(last, m.start));
      final word = m.group(0)!;
      final key = word.toLowerCase().trim();
      final ipa = englishLexicon[key];
      if (ipa != null) {
        out.write(ipa.replaceAll('̩', '').trim());
      } else {
        out.write(word);
      }
      last = m.end;
    }
    out.write(text.substring(last));
    return out.toString().replaceAll(RegExp('  +'), ' ').trim();
  }

  /// Full Nara Mini v1 text preparation: numbers, names and phonemization,
  /// producing the character/phoneme stream that is looked up in `vocab`.
  static String prepare(String text, {Map<String, String>? englishLexicon}) {
    final normalized = verbalize(text);
    return phonemize(
        toTokens(replaceNames(normalized), englishLexicon: englishLexicon));
  }

  /// Splits text into pieces ≤ [limit] characters at Burmese sentence and
  /// clause boundaries, the same way `split_speech` does in `synthesize.py`.
  static List<String> splitSpeech(String text, {int limit = 200}) {
    final units = <String>[];
    for (final sentence in text.split(RegExp(r'(?<=[။!?…\n])\s*'))) {
      for (final clause in sentence.split(RegExp(r'(?<=၊)\s*'))) {
        var c = clause;
        while (c.length > limit) {
          var cut = c.lastIndexOf(' ', limit);
          if (cut <= 0) cut = limit;
          units.add(c.substring(0, cut));
          c = c.substring(cut).trim();
        }
        if (c.trim().isNotEmpty) units.add(c.trim());
      }
    }
    final pieces = <String>[];
    var current = '';
    for (final unit in units) {
      if (current.isNotEmpty && current.length + 1 + unit.length > limit) {
        pieces.add(current);
        current = unit;
      } else {
        current = current.isEmpty ? unit : '$current $unit';
      }
    }
    if (current.isNotEmpty) pieces.add(current);
    return pieces.where((p) => p.trim().isNotEmpty).toList();
  }

  /// Maps prepared phoneme characters to voice token ids.
  static List<int> tokensFor(String chars, Map<String, int> vocab) {
    return [
      for (final ch in chars.split(''))
        if (vocab.containsKey(ch)) vocab[ch]!
    ];
  }
}
