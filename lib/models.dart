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

/// Burmese-friendly display names for the Gemini TTS voices.
const Map<String, String> kSpeakerLabels = {
  'Kore': 'Ryn',
  'Aoede': 'Thazin',
  'Puck': 'Ko Banya',
  'Charon': 'Htet Myat',
};

String speakerLabel(String apiName) => kSpeakerLabels[apiName] ?? apiName;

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
  bool enabled;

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
    this.enabled = true,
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
        'enabled': enabled,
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
        enabled: j['enabled'] is bool ? j['enabled'] as bool : true,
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
    bool? enabled,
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
        enabled: enabled ?? this.enabled,
      );
}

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

  factory Project.empty() =>
      Project(title: 'Untitled recap', scenes: [], selectedId: '');

  /// Scenes included in playback and rendering.
  List<Scene> get activeScenes => scenes.where((s) => s.enabled).toList();

  double get totalDuration =>
      scenes.fold(0.0, (sum, s) => sum + (s.enabled ? s.duration : 0.0));

  /// Recap playback time at which the scene at [index] starts. Disabled
  /// scenes collapse to the start of the next enabled scene.
  double startOfScene(int index) {
    var acc = 0.0;
    for (var i = 0; i < index && i < scenes.length; i++) {
      if (scenes[i].enabled) acc += scenes[i].duration;
    }
    return acc;
  }

  /// Raw index of the enabled scene playing at playback time [t], or -1 when
  /// no scene is enabled.
  int activeSceneIndexAt(double t) {
    var acc = 0.0;
    for (var i = 0; i < scenes.length; i++) {
      final s = scenes[i];
      if (!s.enabled) continue;
      if (t < acc + s.duration) return i;
      acc += s.duration;
    }
    for (var i = scenes.length - 1; i >= 0; i--) {
      if (scenes[i].enabled) return i;
    }
    return -1;
  }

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
    if (j == null) return Project.empty();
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
  String naraVoiceId;

  AppData({
    this.lang = 'en',
    this.geminiKey = '',
    this.geminiModel = 'gemini-2.5-flash',
    this.narrate = true,
    Project? project,
    List<TtsEntry>? ttsHistory,
    this.ttsDraftSrt = '',
    this.ttsSpeaker = 'Kore',
    this.naraVoiceId = 'nara_v1_shoon',
  })  : project = project ?? Project.empty(),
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
        'naraVoiceId': naraVoiceId,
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
      naraVoiceId: _s(j['naraVoiceId'], 'nara_v1_shoon'),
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

// ---------------------------------------------------------------- HTML cards

/// Parsed HTML + CSS card used by the HTML → MP4 page. The preview and the
/// native renderer both draw from this spec so CSS edits show up in the MP4.
class HtmlCard {
  final String tag;
  final String title;
  final String body;
  final int bg1;
  final int bg2;
  final int titleColor;
  final int bodyColor;
  final int tagColor;
  final double titleVw;
  final double bodyVw;
  final double tagVw;
  final double tagSpacingEm;
  final String family; // serif | sans | mono
  final bool italicTitle;
  final String align; // center | left

  const HtmlCard({
    required this.tag,
    required this.title,
    required this.body,
    required this.bg1,
    required this.bg2,
    required this.titleColor,
    required this.bodyColor,
    required this.tagColor,
    required this.titleVw,
    required this.bodyVw,
    required this.tagVw,
    required this.tagSpacingEm,
    required this.family,
    required this.italicTitle,
    required this.align,
  });

  Map<String, dynamic> toJson() => {
        'tag': tag,
        'title': title,
        'body': body,
        'bg1': bg1,
        'bg2': bg2,
        'titleColor': titleColor,
        'bodyColor': bodyColor,
        'tagColor': tagColor,
        'titleVw': titleVw,
        'bodyVw': bodyVw,
        'tagVw': tagVw,
        'tagSpacingEm': tagSpacingEm,
        'family': family,
        'italicTitle': italicTitle,
        'align': align,
      };

  HtmlCard copyWith({
    String? tag,
    String? title,
    String? body,
    int? bg1,
    int? bg2,
    int? titleColor,
    int? bodyColor,
    int? tagColor,
    double? titleVw,
    double? bodyVw,
    double? tagVw,
    double? tagSpacingEm,
    String? family,
    bool? italicTitle,
    String? align,
  }) =>
      HtmlCard(
        tag: tag ?? this.tag,
        title: title ?? this.title,
        body: body ?? this.body,
        bg1: bg1 ?? this.bg1,
        bg2: bg2 ?? this.bg2,
        titleColor: titleColor ?? this.titleColor,
        bodyColor: bodyColor ?? this.bodyColor,
        tagColor: tagColor ?? this.tagColor,
        titleVw: titleVw ?? this.titleVw,
        bodyVw: bodyVw ?? this.bodyVw,
        tagVw: tagVw ?? this.tagVw,
        tagSpacingEm: tagSpacingEm ?? this.tagSpacingEm,
        family: family ?? this.family,
        italicTitle: italicTitle ?? this.italicTitle,
        align: align ?? this.align,
      );
}

String _htmlStripTags(String html) => html
    .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<style[\s\S]*?</style>', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _htmlExtractTag(String html, String tag) {
  final m = RegExp('<$tag[^>]*>([\\s\\S]*?)</$tag>', caseSensitive: false)
      .firstMatch(html);
  return m == null ? '' : _htmlStripTags(m.group(1)!);
}

Map<String, String> _parseCssDecls(String body) {
  final out = <String, String>{};
  for (final part in body.split(';')) {
    final idx = part.indexOf(':');
    if (idx <= 0) continue;
    final key = part.substring(0, idx).trim().toLowerCase();
    final value = part.substring(idx + 1).trim();
    if (key.isEmpty || value.isEmpty) continue;
    out[key] = value;
  }
  return out;
}

class _CssRule {
  final String selector;
  final Map<String, String> decls;
  const _CssRule(this.selector, this.decls);
}

List<_CssRule> _parseCssRules(String css) {
  final rules = <_CssRule>[];
  final re = RegExp(r'([^{}]+)\{([^{}]*)\}');
  for (final m in re.allMatches(css)) {
    final decls = _parseCssDecls(m.group(2)!);
    if (decls.isEmpty) continue;
    for (final sel in m.group(1)!.split(',')) {
      final s = sel.trim().toLowerCase();
      if (s.isNotEmpty) rules.add(_CssRule(s, decls));
    }
  }
  return rules;
}

bool _selectorHas(String selector, String token) {
  final cleaned = selector.replaceAll(RegExp(r'::?[a-z-]+(\([^)]*\))?'), ' ');
  for (final part in cleaned.split(RegExp(r'[\s>+~]+'))) {
    final t = part.trim().replaceAll(RegExp(r'\..*$'), '');
    if (t == token) return true;
  }
  return false;
}

Map<String, String> _cssFor(
    List<_CssRule> rules, bool Function(String selector) match) {
  final out = <String, String>{};
  for (final r in rules) {
    if (match(r.selector)) out.addAll(r.decls);
  }
  return out;
}

/// Parses a CSS color (`#rgb`, `#rrggbb`, `#rrggbbaa`, `rgb()/rgba()` or a few
/// common names) into an ARGB int.
int? parseCssColor(String? raw) {
  if (raw == null) return null;
  final v = raw.trim().toLowerCase();
  if (v.isEmpty) return null;
  if (v.startsWith('#')) {
    var h = v.substring(1);
    if (h.length == 3) {
      h = h.split('').map((c) => '$c$c').join();
    }
    if (h.length == 6) {
      final n = int.tryParse(h, radix: 16);
      if (n != null) return 0xFF000000 | n;
    }
    if (h.length == 8) {
      final n = int.tryParse(h, radix: 16);
      if (n != null) return n;
    }
    return null;
  }
  final rgb = RegExp(r'rgba?\(([^)]+)\)').firstMatch(v);
  if (rgb != null) {
    final parts =
        rgb.group(1)!.split(',').map((e) => double.tryParse(e.trim())).toList();
    if (parts.length >= 3 &&
        parts[0] != null &&
        parts[1] != null &&
        parts[2] != null) {
      final r = parts[0]!.round().clamp(0, 255);
      final g = parts[1]!.round().clamp(0, 255);
      final b = parts[2]!.round().clamp(0, 255);
      return 0xFF000000 | (r << 16) | (g << 8) | b;
    }
  }
  const named = <String, int>{
    'white': 0xFFFFFFFF,
    'black': 0xFF000000,
    'red': 0xFFFF0000,
    'green': 0xFF008000,
    'blue': 0xFF0000FF,
    'yellow': 0xFFFFFF00,
    'orange': 0xFFFFA500,
    'gray': 0xFF808080,
    'grey': 0xFF808080,
  };
  return named[v];
}

/// CSS length → vw (percent of the card width). `px`/`em`/`rem` are treated as
/// design values on a 1920px-wide canvas.
double? parseCssVw(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'^(-?[\d.]+)\s*(vw|vh|px|rem|em|%)?')
      .firstMatch(raw.trim().toLowerCase());
  if (m == null) return null;
  final n = double.tryParse(m.group(1)!);
  if (n == null) return null;
  switch (m.group(2) ?? 'px') {
    case 'vw':
      return n;
    case 'vh':
      return n * 16 / 9;
    case '%':
      return n * 0.12;
    case 'em':
    case 'rem':
      return n * 16 / 1920 * 100;
    default:
      return n / 1920 * 100;
  }
}

double parseCssLetterSpacingEm(String? raw) {
  if (raw == null) return 0;
  final m =
      RegExp(r'^(-?[\d.]+)\s*(em|px|vw)?').firstMatch(raw.trim().toLowerCase());
  if (m == null) return 0;
  final n = double.tryParse(m.group(1)!) ?? 0;
  switch (m.group(2) ?? 'em') {
    case 'px':
      return (n / 16).clamp(0.0, 2.0);
    case 'vw':
      return (n * 0.5).clamp(0.0, 2.0);
    default:
      return n.clamp(0.0, 2.0);
  }
}

/// Builds an [HtmlCard] from the HTML body and CSS the user typed. Values the
/// CSS does not set fall back to the Zero Recap card defaults.
HtmlCard parseHtmlCard(
  String html,
  String css, {
  Color fallbackBg = const Color(0xFF050608),
}) {
  final inlineStyles =
      RegExp(r'<style[^>]*>([\s\S]*?)</style>', caseSensitive: false)
          .allMatches(html)
          .map((m) => m.group(1)!)
          .join('\n');
  final rules = _parseCssRules('$inlineStyles\n$css');

  final base = <String, String>{};
  base.addAll(_cssFor(
      rules, (s) => s == 'body' || s == 'html' || s.startsWith('body ')));
  base.addAll(_cssFor(rules, (s) => s.contains('.frame')));
  final tagDecls = _cssFor(rules, (s) => s.contains('.tag'));
  final titleDecls = _cssFor(rules, (s) => _selectorHas(s, 'h1'));
  final bodyDecls = _cssFor(rules, (s) => _selectorHas(s, 'p'));

  var title = _htmlExtractTag(html, 'h1');
  if (title.isEmpty) title = _htmlExtractTag(html, 'h2');
  final bodyText = _htmlExtractTag(html, 'p');
  final tagMatch = RegExp(
    r'''<div[^>]*class=["']?[^"'>]*\btag\b[^"'>]*["']?[^>]*>([\s\S]*?)</div>''',
    caseSensitive: false,
  ).firstMatch(html);
  final tag = tagMatch == null ? '' : _htmlStripTags(tagMatch.group(1)!);
  final allText = _htmlStripTags(html);
  final finalTitle = title.isNotEmpty
      ? title
      : (allText.isEmpty ? 'ZERO RECAP' : allText.split(' ').take(6).join(' '));

  final bgDecl = base['background-color'] ?? base['background'];
  var bg1 = colorToInt(fallbackBg);
  var bg2 = bg1;
  if (bgDecl != null && bgDecl.contains('gradient')) {
    final cols = RegExp(r'(#[0-9a-fA-F]{3,8}|rgba?\([^)]*\))')
        .allMatches(bgDecl)
        .map((m) => parseCssColor(m.group(1)))
        .whereType<int>()
        .toList();
    if (cols.isNotEmpty) {
      bg1 = cols.first;
      bg2 = cols.length > 1 ? cols[1] : cols.first;
    }
  } else {
    final parsed = parseCssColor(bgDecl);
    if (parsed != null) {
      bg1 = parsed;
      bg2 = parsed;
    }
  }

  final baseColor = parseCssColor(base['color']);
  final titleColor =
      parseCssColor(titleDecls['color']) ?? baseColor ?? 0xFFF4ECDD;
  final bodyColor =
      parseCssColor(bodyDecls['color']) ?? baseColor ?? 0xFFC9C2B4;
  final tagColor = parseCssColor(tagDecls['color']) ?? 0xFFFF7A57;

  final titleVw = (parseCssVw(titleDecls['font-size']) ?? 7.5).clamp(3.0, 18.0);
  final bodyVw = (parseCssVw(bodyDecls['font-size']) ?? 2.0).clamp(1.2, 8.0);
  final tagVw = (parseCssVw(tagDecls['font-size']) ?? 1.3).clamp(0.8, 4.0);
  final tagSpacing =
      parseCssLetterSpacingEm(tagDecls['letter-spacing'] ?? '0.35em');

  final familyRaw =
      (titleDecls['font-family'] ?? base['font-family'] ?? '').toLowerCase();
  var family = 'serif';
  if (familyRaw.contains('mono')) {
    family = 'mono';
  } else if (familyRaw.contains('sans') ||
      familyRaw.contains('arial') ||
      familyRaw.contains('helvetica') ||
      familyRaw.contains('instrument')) {
    family = 'sans';
  }

  final italic = (titleDecls['font-style'] ?? '').contains('italic');
  final alignRaw = (titleDecls['text-align'] ??
          bodyDecls['text-align'] ??
          base['text-align'] ??
          'center')
      .toLowerCase();
  final align = alignRaw.contains('left') ? 'left' : 'center';

  return HtmlCard(
    tag: tag,
    title: finalTitle,
    body: bodyText,
    bg1: bg1,
    bg2: bg2,
    titleColor: titleColor,
    bodyColor: bodyColor,
    tagColor: tagColor,
    titleVw: titleVw,
    bodyVw: bodyVw,
    tagVw: tagVw,
    tagSpacingEm: tagSpacing,
    family: family,
    italicTitle: italic,
    align: align,
  );
}

/// Pixel-perfect companion to the Kotlin `drawHtmlFrame` renderer. Draws only
/// the card typography; the surrounding widget supplies the gradient backdrop.
class HtmlCardPreview extends StatelessWidget {
  final HtmlCard card;
  final double localT;
  final String motion;

  const HtmlCardPreview({
    super.key,
    required this.card,
    required this.localT,
    this.motion = 'zoom',
  });

  String _family() {
    switch (card.family) {
      case 'mono':
        return 'PlexMono';
      case 'sans':
        return 'Instrument Sans';
      default:
        return 'Georgia';
    }
  }

  TextAlign _align() =>
      card.align == 'left' ? TextAlign.left : TextAlign.center;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _HtmlCardPainter(
        card: card,
        localT: localT,
        motion: motion,
        family: _family(),
        align: _align(),
      ),
    );
  }
}

class _HtmlCardPainter extends CustomPainter {
  final HtmlCard card;
  final double localT;
  final String motion;
  final String family;
  final TextAlign align;

  _HtmlCardPainter({
    required this.card,
    required this.localT,
    required this.motion,
    required this.family,
    required this.align,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;
    final tt = (localT / 0.65).clamp(0.0, 1.0);
    final eased = 1 - (1 - tt) * (1 - tt);
    final contentWidth = w * 0.84;
    final left = (w - contentWidth) / 2;

    final tagSize = max(h * 0.012, w * card.tagVw / 100).toDouble();
    final titleSize = (w * card.titleVw / 100).clamp(h * 0.04, h * 0.16);
    final bodySize = (w * card.bodyVw / 100).clamp(h * 0.018, h * 0.08);

    final tagPaint = TextPainter(
      text: TextSpan(
        text: card.tag.toUpperCase(),
        style: TextStyle(
          fontFamily: 'PlexMono',
          color: Color(card.tagColor),
          fontSize: tagSize,
          letterSpacing: card.tagSpacingEm * tagSize,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 3,
    )..layout(maxWidth: contentWidth);

    final titlePaint = TextPainter(
      text: TextSpan(
        text: card.title,
        style: TextStyle(
          fontFamily: family,
          fontStyle: card.italicTitle ? FontStyle.italic : FontStyle.normal,
          color: Color(card.titleColor),
          fontSize: titleSize,
          height: 1.08,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 4,
    )..layout(maxWidth: contentWidth);

    final bodyPaint = TextPainter(
      text: TextSpan(
        text: card.body,
        style: TextStyle(
          fontFamily: family,
          color: Color(card.bodyColor),
          fontSize: bodySize,
          height: 1.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 5,
    )..layout(maxWidth: contentWidth);

    final items = <TextPainter>[];
    if (card.tag.isNotEmpty) items.add(tagPaint);
    if (card.title.isNotEmpty) items.add(titlePaint);
    if (card.body.isNotEmpty) items.add(bodyPaint);
    if (items.isEmpty) return;

    final gapTag = h * 0.025;
    final gapBody = h * 0.035;
    var totalH = 0.0;
    for (final it in items) totalH += it.height;
    if (items.length > 1) totalH += gapTag;
    if (items.length > 2) totalH += gapBody;

    canvas.save();
    switch (motion) {
      case 'zoom':
        final s = 1 + (1 - eased) * 0.08;
        canvas.translate(w / 2, h / 2);
        canvas.scale(s, s);
        canvas.translate(-w / 2, -h / 2);
      case 'slide':
      case 'push':
        canvas.translate((1 - eased) * w * 0.35, 0);
      case 'rise':
        canvas.translate(0, (1 - eased) * h * 0.2);
      case 'fade':
        break;
    }

    var y = (h - totalH) / 2;
    for (var i = 0; i < items.length; i++) {
      final it = items[i];
      it.paint(canvas, Offset(left, y));
      y += it.height;
      if (i < items.length - 1) {
        y += i == items.length - 2 ? gapBody : gapTag;
      }
    }
    canvas.restore();

    if (motion == 'fade' && tt < 1) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()..color = Color.fromARGB(((1 - tt) * 160).round(), 0, 0, 0),
      );
    }
  }

  @override
  bool shouldRepaint(_HtmlCardPainter oldDelegate) =>
      oldDelegate.card != card ||
      oldDelegate.localT != localT ||
      oldDelegate.motion != motion;
}
