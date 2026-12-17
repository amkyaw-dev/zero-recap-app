import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart' as i18n;
import 'models.dart';
import 'services/gemini_service.dart';
import 'services/native_bridge.dart';
import 'services/tts_service.dart';

class BgJob {
  BgJob({required this.id, required this.kind, required this.label});

  final String id;
  final String kind; // tts | scene
  final String label;
  String status = 'running'; // running | done | error
  double progress = 0;
  String message = '';

  bool get isRunning => status == 'running';
}

class AppController extends ChangeNotifier {
  static const String _prefsKey = 'zero_recap_state_v2';
  static const String naraV1 = 'nara_v1';

  final bool persist;
  AppData data = AppData();
  bool loaded = false;
  int tab = 0;
  bool touch = false;

  final TtsService tts = TtsService();
  final List<BgJob> jobs = [];
  List<TtsVoice> voices = [];
  String ttsVoiceName = '';
  double ttsRate = 0.5;
  double ttsPitch = 1.0;
  bool speaking = false;
  int _speakToken = 0;

  String ttsSrt = '';
  bool ttsSrtInit = false;
  bool ttsWaiting = false;
  String ttsWaitLabel = '';
  bool ttsReading = false;
  String ttsStatus = 'Ready';
  Uint8List? ttsAudioBytes;
  String? ttsAudioPath;
  bool ttsGenerating = false;
  int _readToken = 0;

  AppController({this.persist = true});

  String get lang => data.lang;
  Project get project => data.project;
  SceneStyle get style => project.style;
  ImageStyle get imageStyle => project.imageStyle;
  bool get isMyanmar => data.lang == 'my';

  BgJob? get activeJob {
    for (final job in jobs) {
      if (job.isRunning) return job;
    }
    return null;
  }

  String t(String key, [Map<String, String>? vars]) =>
      i18n.tr(data.lang, key, vars);

  Future<void> init() async {
    if (persist) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(_prefsKey);
        if (raw != null && raw.isNotEmpty) {
          data = AppData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        }
      } catch (_) {
        data = AppData();
      }
    }
    ttsStatus = t('common.ready');
    loaded = true;
    notifyListeners();
  }

  Future<void> save() async {
    if (!persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(data.toJson()));
    } catch (_) {}
  }

  void _changed() {
    save();
    notifyListeners();
  }

  void setTab(int value) {
    if (tab == value) return;
    tab = value;
    notifyListeners();
  }

  void setLang(String value) {
    data.lang = value == 'my' ? 'my' : 'en';
    if (_isDemoProject(project))
      data.project = Project.demo(myanmar: isMyanmar);
    _changed();
  }

  bool _isDemoProject(Project p) =>
      p.title == 'Midnight Heist — Recap' ||
      p.title == 'သန်းခေါင်ယံ ခိုးယူမှု — Recap';

  void setTouch(bool value) {
    touch = value;
    notifyListeners();
  }

  void toggleTouch() {
    touch = !touch;
    notifyListeners();
  }

  void setNarrate(bool value) {
    data.narrate = value;
    _changed();
  }

  void setProjectTitle(String value) {
    project.title = value;
    _changed();
  }

  void selectScene(String id) {
    if (project.scenes.any((s) => s.id == id)) {
      project.selectedId = id;
      _changed();
    }
  }

  Scene? sceneById(String? id) {
    if (id == null) return null;
    for (final s in project.scenes) {
      if (s.id == id) return s;
    }
    return null;
  }

  void addScene() {
    final look = kLooks.keys.elementAt(project.scenes.length % kLooks.length);
    final scene = Scene(
      id: uid(),
      title: t('editor.newSceneTitle'),
      caption: '',
      duration: 6,
      transition: kTransitions[project.scenes.length % kTransitions.length],
      look: look,
    );
    project.scenes.add(scene);
    project.selectedId = scene.id;
    _changed();
  }

  void duplicateScene([String? id]) {
    final source = sceneById(id ?? project.selectedId) ?? project.selectedScene;
    if (source == null) return;
    final copy = Scene(
      id: uid(),
      title: '${source.title} (2)',
      caption: source.caption,
      duration: source.duration,
      transition: source.transition,
      look: source.look,
      videoPath: source.videoPath,
      videoName: source.videoName,
      imagePath: source.imagePath,
      imageName: source.imageName,
    );
    final idx = project.scenes.indexWhere((s) => s.id == source.id);
    project.scenes.insert(idx < 0 ? project.scenes.length : idx + 1, copy);
    project.selectedId = copy.id;
    _changed();
  }

  void deleteScene([String? id]) {
    final target = id ?? project.selectedId;
    final idx = project.scenes.indexWhere((s) => s.id == target);
    if (idx < 0) return;
    project.scenes.removeAt(idx);
    if (project.selectedId == target) {
      if (project.scenes.isEmpty) {
        project.selectedId = '';
      } else {
        final fallback =
            idx < project.scenes.length ? idx : project.scenes.length - 1;
        project.selectedId = project.scenes[fallback].id;
      }
    }
    _changed();
  }

  void moveScene(int dir, [String? id]) {
    final target = id ?? project.selectedId;
    final idx = project.scenes.indexWhere((s) => s.id == target);
    final next = idx + dir;
    if (idx < 0 || next < 0 || next >= project.scenes.length) return;
    final scene = project.scenes.removeAt(idx);
    project.scenes.insert(next, scene);
    _changed();
  }

  void splitScene() {
    final scene = project.selectedScene;
    if (scene == null || scene.duration < 2) return;
    final half = (scene.duration / 2).clamp(1.0, 30.0).toDouble();
    final idx = project.scenes.indexWhere((s) => s.id == scene.id);
    final rest = scene.copyWith(
      title: '${scene.title} (2)',
      duration: scene.duration - half,
    );
    final first = scene.copyWith(duration: half);
    project.scenes[idx] = first;
    project.scenes.insert(idx + 1, rest);
    project.selectedId = first.id;
    _changed();
  }

  void updateScene(String id, Scene Function(Scene) update) {
    final idx = project.scenes.indexWhere((s) => s.id == id);
    if (idx < 0) return;
    project.scenes[idx] = update(project.scenes[idx]);
    _changed();
  }

  void setAutoScene(String value) {
    project.autoScene = value;
    if (value != 'off') {
      final minutes = int.tryParse(value) ?? 0;
      if (minutes > 0) {
        project.scenes = autoScenes(minutes);
        project.selectedId = project.scenes.first.id;
        project.subtitles = [];
      }
    }
    _changed();
  }

  void setResolution(String id) {
    project.resolutionId = id;
    _changed();
  }

  void setFps(int fps) {
    project.fps = fps;
    _changed();
  }

  void updateStyle(SceneStyle Function(SceneStyle) update) {
    project.style = update(project.style);
    _changed();
  }

  void updateImageStyle(ImageStyle Function(ImageStyle) update) {
    project.imageStyle = update(project.imageStyle);
    _changed();
  }

  void setSceneVideo(
    String sceneId,
    String path,
    String name, {
    String? framePath,
    double? durationSec,
  }) {
    updateScene(sceneId, (s) {
      return Scene(
        id: s.id,
        title: s.title,
        caption: s.caption,
        duration: clampDuration(
            durationSec != null && durationSec > 0 ? durationSec : s.duration),
        transition: s.transition,
        look: s.look,
        videoPath: path,
        videoName: name,
        videoFramePath: framePath,
        imagePath: null,
        imageName: null,
        narrationPath: s.narrationPath,
        narrationName: s.narrationName,
      );
    });
  }

  void setSceneImage(String sceneId, String path, String name) {
    updateScene(sceneId, (s) => s.copyWith(imagePath: path, imageName: name));
  }

  void setProjectAudio(String path, String name) {
    project.audioPath = path;
    project.audioName = name;
    _changed();
  }

  // ---------------------------------------------------------------- subtitles

  void addCue(double at) {
    final start = at < 0 ? 0.0 : at;
    final scene = project.selectedScene;
    final maxEnd = scene?.duration ?? 4.0;
    final cue = Cue(
      start: double.parse(start.toStringAsFixed(1)),
      end: double.parse(
          (start + 3.0).clamp(start + 1.0, start + maxEnd).toStringAsFixed(1)),
      text: '',
    );
    project.subtitles.add(cue);
    project.subtitles.sort((a, b) => a.start.compareTo(b.start));
    _changed();
  }

  void updateCue(int index, {double? start, double? end, String? text}) {
    if (index < 0 || index >= project.subtitles.length) return;
    final cue = project.subtitles[index];
    if (start != null) cue.start = start < 0 ? 0 : start;
    if (end != null) cue.end = end < 0 ? 0 : end;
    if (text != null) cue.text = text;
    _changed();
  }

  void removeCue(int index) {
    if (index < 0 || index >= project.subtitles.length) return;
    project.subtitles.removeAt(index);
    _changed();
  }

  void setSubtitles(List<Cue> cues) {
    project.subtitles = cues;
    _changed();
  }

  // -------------------------------------------------------- background jobs

  String _startJob(String kind, String label) {
    final job = BgJob(id: uid(), kind: kind, label: label);
    jobs.insert(0, job);
    if (jobs.length > 8) jobs.removeRange(8, jobs.length);
    notifyListeners();
    return job.id;
  }

  void _updateJob(String id,
      {double? progress, String? status, String? message}) {
    BgJob? job;
    for (final j in jobs) {
      if (j.id == id) job = j;
    }
    if (job == null) return;
    if (progress != null) job.progress = progress.clamp(0.0, 1.0);
    if (status != null) job.status = status;
    if (message != null) job.message = message;
    notifyListeners();
  }

  void clearFinishedJobs() {
    jobs.removeWhere((j) => !j.isRunning);
    notifyListeners();
  }

  /// "Nara v1" narration: generates a voice track for [scene] in the
  /// background so the user can keep navigating. Uses Gemini TTS when a key is
  /// saved, otherwise falls back to the device voice.
  Future<void> runNarrationJob(
    Scene scene, {
    bool deviceVoice = false,
    String? langCode,
  }) async {
    final text = scene.caption.trim();
    if (text.isEmpty) return;
    final jobId = _startJob('tts', t('job.tts'));
    _updateJob(jobId, progress: 0.15, message: t('job.thinking'));
    try {
      String wavPath = '';
      if (!deviceVoice && data.geminiKey.trim().isNotEmpty) {
        final result = await GeminiService.tts(
          apiKey: data.geminiKey,
          speaker: data.ttsSpeaker,
          text: text,
        );
        _updateJob(jobId, progress: 0.8);
        wavPath = await _writeTemp(
          'zero-recap-narr-${scene.id}-${DateTime.now().millisecondsSinceEpoch}.wav',
          result.wavBytes,
        );
      }
      if (wavPath.isNotEmpty) {
        updateScene(
          scene.id,
          (s) => s.copyWith(
            narrationPath: wavPath,
            narrationName: '${s.title} - Nara v1.wav',
          ),
        );
      } else {
        await speakText(text, uiLang: langCode ?? lang, rate: 0.55, pitch: 1.0);
      }
      _updateJob(jobId, progress: 1, status: 'done', message: t('job.done'));
    } catch (_) {
      _updateJob(jobId, status: 'error', message: t('job.failed'));
    }
  }

  /// "Nara sar" scene script: writes the scene beats for a [minutes] long
  /// recap in the background. Uses Gemini when a key is saved and falls back
  /// to the built-in scene planner.
  Future<void> runSceneScriptJob(int minutes) async {
    if (minutes <= 0) return;
    final jobId = _startJob('scene', t('job.scene'));
    _updateJob(jobId, progress: 0.15, message: t('job.thinking'));
    List<Scene>? planned;
    try {
      final remote = await GeminiService.generateScenes(
        apiKey: data.geminiKey,
        model: data.geminiModel,
        minutes: minutes,
        lang: lang,
      );
      if (remote != null) {
        final base = autoScenes(minutes, myanmar: isMyanmar);
        final looks = kLooks.keys.toList();
        planned = List.generate(remote.length, (i) {
          final beat = remote[i];
          final seed = base[i % base.length];
          final title = (beat['title'] as String?)?.trim() ?? '';
          final caption = (beat['caption'] as String?)?.trim() ?? '';
          return Scene(
            id: uid(),
            title: title.isEmpty ? seed.title : title,
            caption: caption.isEmpty ? seed.caption : caption,
            duration: seed.duration,
            transition: kTransitions[i % kTransitions.length],
            look: looks[i % looks.length],
          );
        });
      }
    } catch (_) {
      planned = null;
    }
    _updateJob(jobId, progress: 0.8);
    final scenes = planned ?? autoScenes(minutes, myanmar: isMyanmar);
    project.scenes = scenes;
    project.selectedId = scenes.first.id;
    project.autoScene = '$minutes';
    project.subtitles = [];
    _updateJob(jobId, progress: 1, status: 'done', message: t('job.done'));
    _changed();
  }

  // ------------------------------------------------------------------- render

  Map<String, dynamic> buildRenderArgs() {
    final res = resolutionById(project.resolutionId);
    return {
      'width': res.width,
      'height': res.height,
      'fps': project.fps,
      'scenes': project.scenes.map((s) {
        final look = lookFor(s.look);
        return {
          'title': s.title,
          'caption': s.caption,
          'duration': s.duration,
          'bg1': colorToInt(look.bg1),
          'bg2': colorToInt(look.bg2),
          'accent': colorToInt(look.accent),
          'text': colorToInt(look.text),
          'transition': s.transition,
          'image': s.visualPath ?? '',
        };
      }).toList(),
      'cues': project.subtitles.map((c) => c.toJson()).toList(),
      'style': {
        'overlay': style.overlayOpacity,
        'titleSize': style.titleSize,
        'subtitleSize': style.subtitleSize,
        'background': colorToInt(style.background),
        'backgroundOpacity': style.backgroundOpacity,
        'borderWidth': style.borderWidth,
        'shadow': style.shadow,
      },
    };
  }

  Future<String?> renderProject({void Function(double)? onProgress}) async {
    if (project.scenes.isEmpty) return null;
    final video = await NativeBridge.renderVideo(buildRenderArgs(),
        onProgress: onProgress);
    if (video == null || project.audioPath == null) return video;
    return NativeBridge.muxAudio(
      videoPath: video,
      audioPath: project.audioPath!,
      onProgress: onProgress,
    );
  }

  /// Movie-clip mode: transform an imported clip to the target resolution with
  /// Media3 Transformer, then mux the narration track with FFmpeg when present.
  Future<String?> renderClipWithMedia3({
    required String videoPath,
    void Function(double)? onProgress,
  }) async {
    final res = resolutionById(project.resolutionId);
    final clip = await NativeBridge.transformClip({
      'sourcePath': videoPath,
      'width': res.width,
      'height': res.height,
    }, onProgress: onProgress);
    if (clip == null || project.audioPath == null) return clip;
    return NativeBridge.muxAudio(
      videoPath: clip,
      audioPath: project.audioPath!,
      onProgress: onProgress,
    );
  }

  Future<String?> renderHtmlScene({
    required String title,
    required String caption,
    required double duration,
    required int width,
    required int height,
    required int fps,
    required int bgColor,
    required int accentColor,
    void Function(double)? onProgress,
  }) async {
    return NativeBridge.renderVideo({
      'width': width,
      'height': height,
      'fps': fps,
      'scenes': [
        {
          'title': title,
          'caption': caption,
          'duration': duration,
          'bg1': bgColor,
          'bg2': bgColor,
          'accent': accentColor,
          'text': 0xFFF4ECDD,
          'transition': 'fade',
        }
      ],
      'cues': [],
      'style': {
        'overlay': 0.2,
        'titleSize': 56,
        'subtitleSize': 24,
        'background': 0xFF050608,
        'backgroundOpacity': 0.55,
        'borderWidth': 1,
        'shadow': 0.5,
      },
    }, onProgress: onProgress);
  }

  // ---------------------------------------------------------------------- TTS

  String initialSrtFromScene(Scene? scene) {
    if (scene == null) return '';
    final caption = scene.caption.trim();
    if (caption.isEmpty) return '';
    return '1\n00:00:00,000 --> 00:00:03,500\n$caption';
  }

  String ensureTtsSrt() {
    if (!ttsSrtInit) {
      if (data.ttsDraftSrt.trim().isNotEmpty) {
        ttsSrt = data.ttsDraftSrt;
      } else {
        final scene = sceneById(project.selectedId) ?? project.selectedScene;
        ttsSrt = initialSrtFromScene(scene);
      }
      ttsSrtInit = true;
    }
    return ttsSrt;
  }

  void setTtsSrt(String value) {
    ttsSrt = value;
    data.ttsDraftSrt = value;
    save();
  }

  void loadSceneIntoTts(Scene scene) {
    ttsSrt = initialSrtFromScene(scene);
    data.ttsDraftSrt = ttsSrt;
    ttsSrtInit = true;
    _changed();
  }

  void setTtsSpeaker(String value) {
    data.ttsSpeaker = value;
    _changed();
  }

  void setTtsVoice(String name) {
    ttsVoiceName = name;
    notifyListeners();
  }

  void setTtsRate(double value) {
    ttsRate = value.clamp(0.1, 1.0);
    notifyListeners();
  }

  void setTtsPitch(double value) {
    ttsPitch = value.clamp(0.5, 2.0);
    notifyListeners();
  }

  void addTtsHistory(List<Cue> cues, String srt) {
    final first = cues.isNotEmpty ? cues.first.text : '';
    double duration = 0;
    for (final c in cues) {
      if (c.end > duration) duration = c.end;
    }
    final entry = TtsEntry(
      id: uid(),
      at: DateTime.now().millisecondsSinceEpoch,
      snippet: first.length > 90 ? first.substring(0, 90) : first,
      speaker: data.ttsSpeaker,
      voice: ttsVoiceName,
      cues: cues.length,
      duration: duration,
      srt: srt,
    );
    data.ttsHistory.insert(0, entry);
    if (data.ttsHistory.length > 20) {
      data.ttsHistory = data.ttsHistory.sublist(0, 20);
    }
    _changed();
  }

  void deleteTtsHistory(String id) {
    data.ttsHistory.removeWhere((e) => e.id == id);
    _changed();
  }

  void loadTtsHistory(TtsEntry entry) {
    ttsSrt = entry.srt;
    data.ttsDraftSrt = entry.srt;
    data.ttsSpeaker = entry.speaker;
    ttsSrtInit = true;
    _changed();
  }

  Future<void> speakText(
    String text, {
    String? uiLang,
    String? voiceName,
    double? rate,
    double? pitch,
    String? locale,
  }) async {
    if (text.trim().isEmpty) return;
    final code = uiLang ?? lang;
    final loc = locale ?? (code == 'my' ? 'my-MM' : 'en-US');
    await tts.speak(
      text.trim(),
      voiceName: voiceName ?? ttsVoiceName,
      locale: loc,
      rate: rate ?? ttsRate,
      pitch: pitch ?? ttsPitch,
    );
  }

  Future<void> speakCaption(String text, {String? langCode}) async {
    if (text.trim().isEmpty) return;
    _speakToken += 1;
    final token = _speakToken;
    speaking = true;
    notifyListeners();
    await speakText(text, uiLang: langCode ?? lang, rate: 0.55, pitch: 1.0);
    if (token == _speakToken) {
      speaking = false;
      notifyListeners();
    }
  }

  Future<void> stopSpeaking() async {
    _speakToken += 1;
    speaking = false;
    notifyListeners();
    await tts.stop();
  }

  Future<String> readTtsCues() async {
    final cues = parseSubtitleText(ttsSrt);
    if (cues.isEmpty) return 'no-cues';
    final jobId = _startJob('tts', t('job.tts'));
    _updateJob(jobId, progress: 0.1, message: t('job.thinking'));
    await tts.stop();
    _readToken += 1;
    final token = _readToken;
    ttsReading = true;
    ttsWaiting = true;
    ttsWaitLabel = t('tts.waitingRead');
    ttsStatus = t('tts.waitingRead');
    notifyListeners();
    var done = 0;
    for (final cue in cues) {
      if (!ttsReading || token != _readToken) break;
      await speakText(cue.text);
      done += 1;
      _updateJob(jobId, progress: done / cues.length * 0.9 + 0.1);
    }
    if (token == _readToken) {
      ttsReading = false;
      ttsWaiting = false;
      ttsStatus = t('tts.done');
      addTtsHistory(cues, cuesToSrt(cues));
      _updateJob(jobId, progress: 1, status: 'done', message: t('job.done'));
      notifyListeners();
    } else {
      _updateJob(jobId, status: 'error', message: t('job.failed'));
    }
    return 'ok';
  }

  void stopTtsRead() {
    ttsReading = false;
    ttsWaiting = false;
    _readToken += 1;
    ttsStatus = t('common.ready');
    tts.stop();
    notifyListeners();
  }

  Future<String> generateTtsAudio() async {
    final cues = parseSubtitleText(ttsSrt);
    if (cues.isEmpty) return 'no-cues';
    if (data.geminiKey.trim().isEmpty) return 'need-key';
    final jobId = _startJob('tts', t('job.tts'));
    await tts.stop();
    ttsReading = false;
    _readToken += 1;
    ttsGenerating = true;
    ttsWaiting = true;
    ttsWaitLabel = t('tts.generatingAudio');
    ttsStatus = t('tts.generatingAudio');
    _updateJob(jobId, progress: 0.2, message: t('job.thinking'));
    notifyListeners();
    try {
      final text = cues.map((c) => c.text).join(' ');
      final result = await GeminiService.tts(
        apiKey: data.geminiKey,
        speaker: data.ttsSpeaker,
        text: text,
      );
      _updateJob(jobId, progress: 0.85);
      ttsAudioBytes = result.wavBytes;
      ttsAudioPath = await _writeTemp(
          'zero-recap-tts-${DateTime.now().millisecondsSinceEpoch}.wav',
          result.wavBytes);
      addTtsHistory(cues, cuesToSrt(cues));
      ttsStatus = t('tts.done');
      _updateJob(jobId, progress: 1, status: 'done', message: t('job.done'));
      return 'ok';
    } catch (_) {
      ttsStatus = t('toast.ttsFailed');
      _updateJob(jobId, status: 'error', message: t('job.failed'));
      return 'failed';
    } finally {
      ttsGenerating = false;
      ttsWaiting = false;
      notifyListeners();
    }
  }

  Future<String?> saveTtsFile() async {
    if (ttsAudioBytes != null) {
      final dir = await _docsDir();
      final file = File('${dir.path}/zero-recap-tts.wav');
      await file.writeAsBytes(ttsAudioBytes!, flush: true);
      return file.path;
    }
    final cues = parseSubtitleText(ttsSrt);
    if (cues.isEmpty) return null;
    final dir = await _docsDir();
    final file = File('${dir.path}/zero-recap-tts.srt');
    await file.writeAsString(cuesToSrt(cues), flush: true);
    return file.path;
  }

  Future<Directory> _docsDir() async {
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/ZeroRecap');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir;
    } catch (_) {
      return Directory.systemTemp;
    }
  }

  Future<String> _writeTemp(String name, List<int> bytes) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } catch (_) {
      return '';
    }
  }

  // ----------------------------------------------------------------- settings

  void setGeminiKey(String value) {
    data.geminiKey = value.trim();
    save();
  }

  void setGeminiModel(String value) {
    data.geminiModel = value;
    _changed();
  }

  Future<bool> testGemini() async {
    return GeminiService.testKey(data.geminiKey, data.geminiModel);
  }

  void resetProject() {
    data.project = Project.demo(myanmar: isMyanmar);
    ttsSrt = '';
    data.ttsDraftSrt = '';
    ttsSrtInit = false;
    _changed();
  }

  void clearAll() {
    data = AppData();
    ttsSrt = '';
    ttsSrtInit = false;
    ttsAudioBytes = null;
    ttsAudioPath = null;
    ttsReading = false;
    ttsWaiting = false;
    _readToken += 1;
    _changed();
  }

  Future<String?> exportProjectFile() async {
    try {
      final dir = await _docsDir();
      final file = File('${dir.path}/zero-recap-project.json');
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(data.project.toJson()),
        flush: true,
      );
      return file.path;
    } catch (_) {
      return null;
    }
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope(
      {super.key, required AppController controller, required super.child})
      : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }

  static AppController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    return scope!.notifier!;
  }
}
