import 'dart:math';
import 'package:flutter/material.dart';

String uid() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 20)}';

double clampDuration(double v) => v.clamp(1.0, 30.0);

const List<String> kFonts = [
  'Fraunces',
  'Instrument Sans',
  'Plex Mono',
  'Georgia',
  'Garamond',
  'Trebuchet',
  'Impact',
];

/// Maps the UI font name to a real Flutter fontFamily.
String fontFamily(String name) {
  switch (name) {
    case 'Fraunces':
      return 'Fraunces';
    case 'Instrument Sans':
      return 'InstrumentSans';
    case 'Plex Mono':
      return 'PlexMono';
    case 'Impact':
      return 'Impact';
    case 'Georgia':
      return 'Georgia';
    case 'Garamond':
      return 'Garamond';
    case 'Trebuchet':
      return 'Trebuchet MS';
    default:
      return 'InstrumentSans';
  }
}

const List<String> kTransitions = [
  'fade',
  'slide',
  'cut',
  'zoom',
  'wipe',
  'rise',
  'flash',
  'push',
];

const List<String> kSpeakers = [
  'Kore',
  'Puck',
  'Charon',
  'Aoede',
  'Fenrir',
  'Leda',
  'Orus',
  'Zephyr',
];

const List<String> kGeminiModels = [
  'gemini-2.5-flash',
  'gemini-2.5-pro',
  'gemini-2.0-flash',
];

class ResolutionOption {
  final String id;
  final String label;
  final int width;
  final int height;
  const ResolutionOption(this.id, this.label, this.width, this.height);
}

const List<ResolutionOption> kResolutions = [
  ResolutionOption('720p169', '720p · 16:9', 1280, 720),
  ResolutionOption('1080p169', '1080p · 16:9', 1920, 1080),
  ResolutionOption('720p916', '720p · 9:16', 720, 1280),
];

const List<int> kFpsOptions = [24, 30];

ResolutionOption resolutionById(String id) => kResolutions
    .firstWhere((r) => r.id == id, orElse: () => kResolutions.first);

class LookSpec {
  final Color bg1;
  final Color bg2;
  final Color accent;
  final Color text;
  const LookSpec(this.bg1, this.bg2, this.accent, this.text);
}

const Map<String, LookSpec> kLooks = {
  'Ember': LookSpec(Color(0xFF1A0C0A), Color(0xFF3B1208), Color(0xFFFF5C35),
      Color(0xFFF4ECDD)),
  'Noir': LookSpec(Color(0xFF060B14), Color(0xFF17233D), Color(0xFF7FA8FF),
      Color(0xFFEAF0FF)),
  'Forest': LookSpec(Color(0xFF07130D), Color(0xFF143324), Color(0xFF7BE0A6),
      Color(0xFFEAF7EF)),
  'Dune': LookSpec(Color(0xFF1B1408), Color(0xFF42300F), Color(0xFFFFC766),
      Color(0xFFFBF1DB)),
  'Dusk': LookSpec(Color(0xFF100A1A), Color(0xFF2C1747), Color(0xFFC59BFF),
      Color(0xFFF1E8FF)),
};

LookSpec lookFor(String name) => kLooks[name] ?? kLooks['Ember']!;

int colorToInt(Color c) => c.value;

Color colorFromInt(Object? value, Color fallback) {
  if (value is int) return Color(value);
  if (value is String) {
    final cleaned = value.replaceFirst('#', '');
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed != null) {
      return Color(cleaned.length <= 6 ? 0xFF000000 | parsed : parsed);
    }
  }
  return fallback;
}

double _d(Object? v, double fallback) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? fallback;

String _s(Object? v, String fallback) => v is String ? v : fallback;

class Cue {
  double start;
  double end;
  String text;
  Cue({required this.start, required this.end, required this.text});

  Map<String, dynamic> toJson() => {'start': start, 'end': end, 'text': text};

  factory Cue.fromJson(Map<String, dynamic> j) => Cue(
        start: _d(j['start'], 0),
        end: _d(j['end'], 0),
        text: _s(j['text'], ''),
      );
}

String srtTimecode(double seconds) {
  final total = seconds < 0 ? 0.0 : seconds;
  final h = (total ~/ 3600);
  final m = ((total % 3600) ~/ 60);
  final s = (total % 60).floor();
  final ms = ((total - total.floor()) * 1000).round();
  String pad(int n, int w) => n.toString().padLeft(w, '0');
  return '${pad(h, 2)}:${pad(m, 2)}:${pad(s, 2)},${pad(ms, 3)}';
}

double? parseTimecode(String raw) {
  final m = RegExp(r'(?:(\d+):)?(\d{1,2}):(\d{2})[.,](\d{1,3})')
      .firstMatch(raw.trim());
  if (m == null) return null;
  final h = int.tryParse(m.group(1) ?? '') ?? 0;
  final mi = int.parse(m.group(2)!);
  final sec = int.parse(m.group(3)!);
  final ms = int.parse(m.group(4)!.padRight(3, '0').substring(0, 3));
  return h * 3600 + mi * 60 + sec + ms / 1000;
}

List<Cue> parseSrt(String raw) {
  final cues = <Cue>[];
  final blocks = raw.replaceAll('\r\n', '\n').split(RegExp(r'\n\s*\n'));
  for (final block in blocks) {
    final lines = block.trim().split('\n');
    final idx = lines.indexWhere((l) => l.contains('-->'));
    if (idx < 0) continue;
    final parts = lines[idx].split('-->');
    final start = parseTimecode(parts[0]);
    final end = parseTimecode(parts.length > 1 ? parts[1] : '');
    if (start == null || end == null) continue;
    final text = lines.sublist(idx + 1).join('\n').trim();
    if (text.isEmpty) continue;
    cues.add(Cue(start: start, end: end < start ? start + 1 : end, text: text));
  }
  return cues;
}

List<Cue> parseTxt(String raw) {
  final lines = raw
      .replaceAll('\r\n', '\n')
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  final cues = <Cue>[];
  var t = 0.0;
  for (final line in lines) {
    final words = line.split(RegExp(r'\s+')).length;
    final dur = (words * 0.36).clamp(1.4, 9.0);
    cues.add(Cue(start: t, end: t + dur, text: line));
    t += dur + 0.15;
  }
  return cues;
}

List<Cue> parseSubtitleText(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return [];
  return text.contains('-->') ? parseSrt(text) : parseTxt(text);
}

String cuesToSrt(List<Cue> cues) {
  if (cues.isEmpty) return '';
  final out = StringBuffer();
  for (var i = 0; i < cues.length; i++) {
    final c = cues[i];
    out.writeln('${i + 1}');
    out.writeln('${srtTimecode(c.start)} --> ${srtTimecode(c.end)}');
    out.writeln(c.text);
    if (i != cues.length - 1) out.writeln();
  }
  return out.toString();
}

class SceneStyle {
  String titleFont;
  String subtitleFont;
  double titleSize;
  double subtitleSize;
  Color titleColor;
  Color subtitleColor;
  double overlayOpacity;
  double backgroundOpacity;
  Color background;
  Color borderColor;
  double borderWidth;
  double shadow;
  bool titleShadow;
  bool subtitleShadow;

  SceneStyle({
    this.titleFont = 'Fraunces',
    this.subtitleFont = 'Instrument Sans',
    this.titleSize = 56,
    this.subtitleSize = 25,
    this.titleColor = const Color(0xFFF4ECDD),
    this.subtitleColor = const Color(0xFFF4ECDD),
    this.overlayOpacity = 0.32,
    this.backgroundOpacity = 0.55,
    this.background = const Color(0xFF050608),
    this.borderColor = const Color(0x66F4ECDD),
    this.borderWidth = 1,
    this.shadow = 0.55,
    this.titleShadow = true,
    this.subtitleShadow = true,
  });

  SceneStyle copyWith({
    String? titleFont,
    String? subtitleFont,
    double? titleSize,
    double? subtitleSize,
    Color? titleColor,
    Color? subtitleColor,
    double? overlayOpacity,
    double? backgroundOpacity,
    Color? background,
    Color? borderColor,
    double? borderWidth,
    double? shadow,
    bool? titleShadow,
    bool? subtitleShadow,
  }) =>
      SceneStyle(
        titleFont: titleFont ?? this.titleFont,
        subtitleFont: subtitleFont ?? this.subtitleFont,
        titleSize: titleSize ?? this.titleSize,
        subtitleSize: subtitleSize ?? this.subtitleSize,
        titleColor: titleColor ?? this.titleColor,
        subtitleColor: subtitleColor ?? this.subtitleColor,
        overlayOpacity: overlayOpacity ?? this.overlayOpacity,
        backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
        background: background ?? this.background,
        borderColor: borderColor ?? this.borderColor,
        borderWidth: borderWidth ?? this.borderWidth,
        shadow: shadow ?? this.shadow,
        titleShadow: titleShadow ?? this.titleShadow,
        subtitleShadow: subtitleShadow ?? this.subtitleShadow,
      );

  Map<String, dynamic> toJson() => {
        'titleFont': titleFont,
        'subtitleFont': subtitleFont,
        'titleSize': titleSize,
        'subtitleSize': subtitleSize,
        'titleColor': colorToInt(titleColor),
        'subtitleColor': colorToInt(subtitleColor),
        'overlayOpacity': overlayOpacity,
        'backgroundOpacity': backgroundOpacity,
        'background': colorToInt(background),
        'borderColor': colorToInt(borderColor),
        'borderWidth': borderWidth,
        'shadow': shadow,
        'titleShadow': titleShadow,
        'subtitleShadow': subtitleShadow,
      };

  factory SceneStyle.fromJson(Map<String, dynamic>? j) {
    if (j == null) return SceneStyle();
    final d = SceneStyle();
    return SceneStyle(
      titleFont: _s(j['titleFont'], d.titleFont),
      subtitleFont: _s(j['subtitleFont'], d.subtitleFont),
      titleSize: _d(j['titleSize'], d.titleSize),
      subtitleSize: _d(j['subtitleSize'], d.subtitleSize),
      titleColor: colorFromInt(j['titleColor'], d.titleColor),
      subtitleColor: colorFromInt(j['subtitleColor'], d.subtitleColor),
      overlayOpacity: _d(j['overlayOpacity'], d.overlayOpacity),
      backgroundOpacity: _d(j['backgroundOpacity'], d.backgroundOpacity),
      background: colorFromInt(j['background'], d.background),
      borderColor: colorFromInt(j['borderColor'], d.borderColor),
      borderWidth: _d(j['borderWidth'], d.borderWidth),
      shadow: _d(j['shadow'], d.shadow),
      titleShadow:
          j['titleShadow'] is bool ? j['titleShadow'] as bool : d.titleShadow,
      subtitleShadow: j['subtitleShadow'] is bool
          ? j['subtitleShadow'] as bool
          : d.subtitleShadow,
    );
  }
}

class ImageStyle {
  String frame; // none | inset | full
  double borderWidth;
  Color borderColor;
  double shadow;
  double opacity;

  ImageStyle({
    this.frame = 'none',
    this.borderWidth = 0,
    this.borderColor = const Color(0x66F4ECDD),
    this.shadow = 0.35,
    this.opacity = 0.9,
  });

  ImageStyle copyWith({
    String? frame,
    double? borderWidth,
    Color? borderColor,
    double? shadow,
    double? opacity,
  }) =>
      ImageStyle(
        frame: frame ?? this.frame,
        borderWidth: borderWidth ?? this.borderWidth,
        borderColor: borderColor ?? this.borderColor,
        shadow: shadow ?? this.shadow,
        opacity: opacity ?? this.opacity,
      );

  Map<String, dynamic> toJson() => {
        'frame': frame,
        'borderWidth': borderWidth,
        'borderColor': colorToInt(borderColor),
        'shadow': shadow,
        'opacity': opacity,
      };

  factory ImageStyle.fromJson(Map<String, dynamic>? j) {
    if (j == null) return ImageStyle();
    final d = ImageStyle();
    return ImageStyle(
      frame: _s(j['frame'], d.frame),
      borderWidth: _d(j['borderWidth'], d.borderWidth),
      borderColor: colorFromInt(j['borderColor'], d.borderColor),
      shadow: _d(j['shadow'], d.shadow),
      opacity: _d(j['opacity'], d.opacity),
    );
  }
}

class Scene {
  String id;
  String title;
  String caption;
  double duration;
  String transition;
  String look;
  String? videoPath;
  String? videoName;
  String? videoFramePath;
  String? imagePath;
  String? imageName;
  String? narrationPath;
  String? narrationName;

  Scene({
    required this.id,
    required this.title,
    required this.caption,
    required this.duration,
    required this.transition,
    required this.look,
    this.videoPath,
    this.videoName,
    this.videoFramePath,
    this.imagePath,
    this.imageName,
    this.narrationPath,
    this.narrationName,
  });

  /// Still image shown in the live box: an uploaded image wins, otherwise the
  /// extracted movie frame.
  String? get visualPath {
    final img = imagePath;
    if (img != null && img.isNotEmpty) return img;
    final frame = videoFramePath;
    if (frame != null && frame.isNotEmpty) return frame;
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'caption': caption,
        'duration': duration,
        'transition': transition,
        'look': look,
        'videoPath': videoPath,
        'videoName': videoName,
        'videoFramePath': videoFramePath,
        'imagePath': imagePath,
        'imageName': imageName,
        'narrationPath': narrationPath,
        'narrationName': narrationName,
      };

  factory Scene.fromJson(Map<String, dynamic> j) => Scene(
        id: _s(j['id'], uid()),
        title: _s(j['title'], ''),
        caption: _s(j['caption'], ''),
        duration: clampDuration(_d(j['duration'], 6)),
        transition: _s(j['transition'], 'fade'),
        look: _s(j['look'], 'Ember'),
        videoPath: j['videoPath'] as String?,
        videoName: j['videoName'] as String?,
        videoFramePath: j['videoFramePath'] as String?,
        imagePath: j['imagePath'] as String?,
        imageName: j['imageName'] as String?,
        narrationPath: j['narrationPath'] as String?,
        narrationName: j['narrationName'] as String?,
      );

  Scene copyWith({
    String? title,
    String? caption,
    double? duration,
    String? transition,
    String? look,
    String? videoPath,
    String? videoName,
    String? videoFramePath,
    String? imagePath,
    String? imageName,
    String? narrationPath,
    String? narrationName,
  }) =>
      Scene(
        id: id,
        title: title ?? this.title,
        caption: caption ?? this.caption,
        duration: clampDuration(duration ?? this.duration),
        transition: transition ?? this.transition,
        look: look ?? this.look,
        videoPath: videoPath ?? this.videoPath,
        videoName: videoName ?? this.videoName,
        videoFramePath: videoFramePath ?? this.videoFramePath,
        imagePath: imagePath ?? this.imagePath,
        imageName: imageName ?? this.imageName,
        narrationPath: narrationPath ?? this.narrationPath,
        narrationName: narrationName ?? this.narrationName,
      );
}

List<Scene> demoScenes() => [
      Scene(
        id: uid(),
        title: 'The city never sleeps',
        caption: 'At midnight, the streets still hummed with secrets.',
        duration: 6,
        transition: 'fade',
        look: 'Ember',
      ),
      Scene(
        id: uid(),
        title: 'A door left open',
        caption: 'A door left open, and nothing was ever the same.',
        duration: 6,
        transition: 'slide',
        look: 'Noir',
      ),
      Scene(
        id: uid(),
        title: 'The turn',
        caption: 'One turn, and the whole night changed.',
        duration: 5,
        transition: 'zoom',
        look: 'Dusk',
      ),
      Scene(
        id: uid(),
        title: 'Zero hour',
        caption: 'Zero hour arrived without a warning.',
        duration: 6,
        transition: 'wipe',
        look: 'Forest',
      ),
    ];

List<Scene> demoScenesMy() => [
      Scene(
        id: uid(),
        title: 'မြို့ကြီး မအိပ်သော ည',
        caption: 'သန်းခေါင်ယံမှာ လမ်းတွေက လျှို့ဝှက်ချက်တွေနဲ့ တုန်ခါနေဆဲ။',
        duration: 6,
        transition: 'fade',
        look: 'Ember',
      ),
      Scene(
        id: uid(),
        title: 'ဖွင့်ထားတဲ့ တံခါး',
        caption: 'ဖွင့်ထားတဲ့ တံခါးတစ်ချပ်၊ ပြီးတော့ ဘာမှ ပြန်မတူတော့ဘူး။',
        duration: 6,
        transition: 'slide',
        look: 'Noir',
      ),
      Scene(
        id: uid(),
        title: 'လမ်းလှည့်တဲ့ နေရာ',
        caption: 'တစ်ခွဲလှည့်လိုက်တာနဲ့ ညတစ်ခုလုံး ပြောင်းသွားတယ်။',
        duration: 5,
        transition: 'zoom',
        look: 'Dusk',
      ),
      Scene(
        id: uid(),
        title: 'သုည နာရီ',
        caption: 'သုည နာရီက သတိမပြုမိဘဲ ရောက်လာတယ်။',
        duration: 6,
        transition: 'wipe',
        look: 'Forest',
      ),
    ];

List<Scene> autoScenes(int minutes, {bool myanmar = false}) {
  final count = minutes * 6;
  const seeds = [
    ['The opening', 'A quiet night hides a louder truth.'],
    ['The clue', 'One detail refuses to stay buried.'],
    ['The turn', 'Everything the hero believed starts to crack.'],
    ['The choices', 'Two paths, and only one way back.'],
    ['The hunt', 'The chase narrows to a single door.'],
    ['The truth', 'What was hidden finally steps into the light.'],
  ];
  const seedsMy = [
    [
      'အစပိုင်း',
      'တိတ်ဆိတ်တဲ့ ညတစ်ညက ပိုကျယ်လောင်တဲ့ အမှန်တရားကို ဖုံးကွယ်ထားတယ်။'
    ],
    ['သဲလွန်စ', 'အသေးစိတ်တစ်ခုက မြှုပ်ထားလို့ မရတော့ဘူး။'],
    ['လှည့်ကွက်', 'ဇာတ်ကောင်လက်ခံထားတာ အားလုံး ကွဲထွက်စပြုတယ်။'],
    ['ရွေးချယ်မှု', 'လမ်းနှစ်သွယ်၊ ပြန်လာနိုင်တဲ့ လမ်းတစ်ခုပဲ။'],
    ['လိုက်လံမှု', 'လိုက်လံမှုက တံခါးတစ်ချပ်ဆီ ကျဉ်းလာတယ်။'],
    ['အမှန်တရား', 'ဖုံးကွယ်ထားတာတွေ အလင်းထဲ ရောက်လာတယ်။'],
  ];
  final looks = kLooks.keys.toList();
  return List.generate(count, (i) {
    final seed =
        myanmar ? seedsMy[i % seedsMy.length] : seeds[i % seeds.length];
    return Scene(
      id: uid(),
      title: '${seed[0]} ${i + 1}',
      caption: seed[1],
      duration: 10,
      transition: kTransitions[i % kTransitions.length],
      look: looks[i % looks.length],
    );
  });
}

class Project {
  String title;
  List<Scene> scenes;
  String selectedId;
  String resolutionId;
  int fps;
  SceneStyle style;
  ImageStyle imageStyle;
  List<Cue> subtitles;
  String? audioPath;
  String? audioName;
  String autoScene; // off | 2 | 3 | 4 | 5

  Project({
    required this.title,
    required this.scenes,
    required this.selectedId,
    this.resolutionId = '720p169',
    this.fps = 30,
    SceneStyle? style,
    ImageStyle? imageStyle,
    List<Cue>? subtitles,
    this.audioPath,
    this.audioName,
    this.autoScene = 'off',
  })  : style = style ?? SceneStyle(),
        imageStyle = imageStyle ?? ImageStyle(),
        subtitles = subtitles ?? [];

  factory Project.demo({bool myanmar = false}) {
    final scenes = myanmar ? demoScenesMy() : demoScenes();
    return Project(
      title:
          myanmar ? 'သန်းခေါင်ယံ ခိုးယူမှု — Recap' : 'Midnight Heist — Recap',
      scenes: scenes,
      selectedId: scenes.first.id,
    );
  }

  double get totalDuration => scenes.fold(0.0, (sum, s) => sum + s.duration);

  Scene? get selectedScene {
    if (scenes.isEmpty) return null;
    for (final s in scenes) {
      if (s.id == selectedId) return s;
    }
    return scenes.first;
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'scenes': scenes.map((s) => s.toJson()).toList(),
        'selectedId': selectedId,
        'resolutionId': resolutionId,
        'fps': fps,
        'style': style.toJson(),
        'imageStyle': imageStyle.toJson(),
        'subtitles': subtitles.map((c) => c.toJson()).toList(),
        'audioPath': audioPath,
        'audioName': audioName,
        'autoScene': autoScene,
      };

  factory Project.fromJson(Map<String, dynamic>? j) {
    if (j == null) return Project.demo();
    final rawScenes = (j['scenes'] as List?) ?? [];
    final scenes = rawScenes
        .whereType<Map>()
        .map((s) => Scene.fromJson(Map<String, dynamic>.from(s)))
        .toList();
    final selected =
        _s(j['selectedId'], scenes.isNotEmpty ? scenes.first.id : '');
    return Project(
      title: _s(j['title'], 'Untitled recap'),
      scenes: scenes,
      selectedId: scenes.any((s) => s.id == selected)
          ? selected
          : (scenes.isNotEmpty ? scenes.first.id : ''),
      resolutionId: _s(j['resolutionId'], '720p169'),
      fps: (j['fps'] is num && (j['fps'] as num) > 0)
          ? (j['fps'] as num).toInt()
          : 30,
      style: SceneStyle.fromJson(j['style'] is Map
          ? Map<String, dynamic>.from(j['style'] as Map)
          : null),
      imageStyle: ImageStyle.fromJson(j['imageStyle'] is Map
          ? Map<String, dynamic>.from(j['imageStyle'] as Map)
          : null),
      subtitles: ((j['subtitles'] as List?) ?? [])
          .whereType<Map>()
          .map((c) => Cue.fromJson(Map<String, dynamic>.from(c)))
          .toList(),
      audioPath: j['audioPath'] as String?,
      audioName: j['audioName'] as String?,
      autoScene: _s(j['autoScene'], 'off'),
    );
  }
}

class TtsEntry {
  final String id;
  final int at;
  final String snippet;
  final String speaker;
  final String voice;
  final int cues;
  final double duration;
  final String srt;

  TtsEntry({
    required this.id,
    required this.at,
    required this.snippet,
    required this.speaker,
    required this.voice,
    required this.cues,
    required this.duration,
    required this.srt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at,
        'snippet': snippet,
        'speaker': speaker,
        'voice': voice,
        'cues': cues,
        'duration': duration,
        'srt': srt,
      };

  factory TtsEntry.fromJson(Map<String, dynamic> j) => TtsEntry(
        id: _s(j['id'], uid()),
        at: (j['at'] is num)
            ? (j['at'] as num).toInt()
            : DateTime.now().millisecondsSinceEpoch,
        snippet: _s(j['snippet'], ''),
        speaker: _s(j['speaker'], 'Kore'),
        voice: _s(j['voice'], ''),
        cues: (j['cues'] is num) ? (j['cues'] as num).toInt() : 0,
        duration: _d(j['duration'], 0),
        srt: _s(j['srt'], ''),
      );
}

class AppData {
  String lang;
  String geminiKey;
  String geminiModel;
  bool narrate;
  Project project;
  List<TtsEntry> ttsHistory;
  String ttsDraftSrt;
  String ttsSpeaker;

  AppData({
    this.lang = 'en',
    this.geminiKey = '',
    this.geminiModel = 'gemini-2.5-flash',
    this.narrate = true,
    Project? project,
    List<TtsEntry>? ttsHistory,
    this.ttsDraftSrt = '',
    this.ttsSpeaker = 'Kore',
  })  : project = project ?? Project.demo(),
        ttsHistory = ttsHistory ?? [];

  Map<String, dynamic> toJson() => {
        'lang': lang,
        'geminiKey': geminiKey,
        'geminiModel': geminiModel,
        'narrate': narrate,
        'project': project.toJson(),
        'ttsHistory': ttsHistory.map((e) => e.toJson()).toList(),
        'ttsDraftSrt': ttsDraftSrt,
        'ttsSpeaker': ttsSpeaker,
      };

  factory AppData.fromJson(Map<String, dynamic>? j) {
    if (j == null) return AppData();
    return AppData(
      lang: _s(j['lang'], 'en') == 'my' ? 'my' : 'en',
      geminiKey: _s(j['geminiKey'], ''),
      geminiModel: _s(j['geminiModel'], 'gemini-2.5-flash'),
      narrate: j['narrate'] is bool ? j['narrate'] as bool : true,
      project: Project.fromJson(j['project'] is Map
          ? Map<String, dynamic>.from(j['project'] as Map)
          : null),
      ttsHistory: ((j['ttsHistory'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => TtsEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      ttsDraftSrt: _s(j['ttsDraftSrt'], ''),
      ttsSpeaker: _s(j['ttsSpeaker'], 'Kore'),
    );
  }
}

String formatSec(double seconds) {
  final total = seconds.round();
  final m = total ~/ 60;
  final s = total % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

double? cueAt(List<Cue> cues, double t) {
  for (final c in cues) {
    if (t >= c.start && t <= c.end) return c.start;
  }
  return null;
}

Cue? cueAtTime(List<Cue> cues, double t) {
  for (final c in cues) {
    if (t >= c.start && t <= c.end) return c;
  }
  return null;
}
