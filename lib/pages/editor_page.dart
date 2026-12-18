import 'dart:async';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/file_service.dart';
import '../services/native_bridge.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets/scene_painter.dart';
import 'tts_page.dart' show WaitingIndicator;

part 'editor_livebox.dart';
part 'editor_panels.dart';
part 'editor_style.dart';
part 'editor_dock.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  Timer? _timer;
  double _globalT = 0;
  bool _playing = false;
  ui.Image? _image;
  String? _loadedImagePath;
  String? _editSceneId;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _captionCtrl;
  String _ttsEngine = AppController.naraV1;
  String _ttsLang = 'en';
  bool _rendering = false;
  double _renderProgress = 0;
  String? _renderOutput;
  AudioPlayer? _player;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController();
    _captionCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _player?.dispose();
    _titleCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _safePlay(String path) async {
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(DeviceFileSource(path));
    } catch (_) {}
  }

  Future<void> _safeStopAudio() async {
    final player = _player;
    if (player == null) return;
    try {
      await player.stop();
    } catch (_) {}
  }

  void _startNarration(AppController ctrl) {
    if (!ctrl.data.narrate) return;
    final p = ctrl.project;
    final idx = p.activeSceneIndexAt(_globalT);
    final scene = idx >= 0 ? p.scenes[idx] : p.selectedScene;
    final narration = scene?.narrationPath;
    if (narration != null && narration.isNotEmpty) {
      unawaited(_safePlay(narration));
      return;
    }
    final audio = p.audioPath;
    if (audio != null && audio.isNotEmpty) unawaited(_safePlay(audio));
  }

  /// Raw index of the scene on screen at [t]. While playing, disabled scenes
  /// are skipped; otherwise the selected scene is shown.
  int _sceneIndexAt(Project p, double t) {
    if (p.scenes.isEmpty) return 0;
    final active = p.activeSceneIndexAt(t);
    return active >= 0 ? active : 0;
  }

  double _sceneStart(Project p, int index) => p.startOfScene(index);

  void _bindSceneController(Scene? scene) {
    if (scene == null) {
      _editSceneId = null;
      return;
    }
    _editSceneId = scene.id;
    if (_titleCtrl.text != scene.title) _titleCtrl.text = scene.title;
    if (_captionCtrl.text != scene.caption) _captionCtrl.text = scene.caption;
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    unawaited(_safeStopAudio());
    if (mounted) setState(() => _playing = false);
  }

  void _togglePlay(AppController ctrl) {
    if (_playing) {
      _pause();
      return;
    }
    final total = ctrl.project.totalDuration;
    if (ctrl.project.activeScenes.isEmpty || total <= 0) {
      showAppToast(context, ctrl.t('toast.noCues'));
      return;
    }
    if (ctrl.project.activeSceneIndexAt(_globalT) < 0) _globalT = 0;
    if (_globalT >= total - 0.05) _globalT = 0;
    setState(() => _playing = true);
    _startNarration(ctrl);
    _timer?.cancel();
    _timer =
        Timer.periodic(const Duration(milliseconds: 80), (_) => _tick(ctrl));
  }

  void _tick(AppController ctrl) {
    if (!_playing || !mounted) return;
    final p = ctrl.project;
    final total = p.totalDuration;
    var next = _globalT + 0.08;
    if (next >= total) {
      next = total;
      _playing = false;
      _timer?.cancel();
      _timer = null;
      unawaited(_safeStopAudio());
    }
    final idx =
        _sceneIndexAt(p, next.clamp(0.0, total > 0 ? total - 0.001 : 0.0));
    final scene = p.scenes[idx];
    if (scene.id != p.selectedId) {
      ctrl.selectScene(scene.id);
      _bindSceneController(scene);
      if (ctrl.data.narrate) {
        final narration = scene.narrationPath;
        if (narration != null && narration.isNotEmpty) {
          unawaited(_safePlay(narration));
        } else if ((p.audioPath ?? '').isEmpty &&
            scene.caption.trim().isNotEmpty) {
          ctrl.speakCaption(scene.caption, langCode: _ttsLang);
        }
      }
    }
    setState(() => _globalT = next);
  }

  void _selectScene(AppController ctrl, String id) {
    final p = ctrl.project;
    final idx = p.scenes.indexWhere((s) => s.id == id);
    if (idx < 0) return;
    _timer?.cancel();
    _timer = null;
    _playing = false;
    ctrl.selectScene(id);
    _bindSceneController(p.scenes[idx]);
    setState(() => _globalT = _sceneStart(p, idx));
  }

  void _gotoScene(AppController ctrl, int index) {
    final p = ctrl.project;
    if (p.scenes.isEmpty) return;
    final idx = index < 0
        ? 0
        : (index >= p.scenes.length ? p.scenes.length - 1 : index);
    _selectScene(ctrl, p.scenes[idx].id);
  }

  Scene? _ensureScene(AppController ctrl) {
    if (ctrl.project.scenes.isEmpty) ctrl.addScene();
    return ctrl.project.selectedScene;
  }

  Future<void> _uploadMovie(AppController ctrl) async {
    final picked = await FileService.pickVideo();
    if (picked == null) return;
    final scene = _ensureScene(ctrl);
    if (scene == null) return;
    final stored = await FileService.persist(picked);
    String? framePath;
    double? durationSec;
    try {
      final info = await NativeBridge.extractVideoFrame(stored);
      if (info != null) {
        final path = info['path'];
        if (path is String && path.isNotEmpty) framePath = path;
        final ms = info['durationMs'];
        if (ms is num && ms > 0) durationSec = ms / 1000;
      }
    } catch (_) {}
    ctrl.setSceneVideo(
      scene.id,
      stored,
      picked.name,
      framePath: framePath,
      durationSec: durationSec,
    );
    if (mounted) {
      showAppToast(context, ctrl.t('toast.videoAdded'));
      setState(() {});
    }
  }

  Future<void> _uploadImage(AppController ctrl) async {
    final picked = await FileService.pickImage();
    if (picked == null) return;
    final scene = _ensureScene(ctrl);
    if (scene == null) return;
    final stored = await FileService.persist(picked);
    ctrl.setSceneImage(scene.id, stored, picked.name);
    if (mounted) {
      showAppToast(context, ctrl.t('toast.imageAdded'));
      setState(() {});
    }
  }

  Future<void> _uploadAudio(AppController ctrl) async {
    final picked = await FileService.pickAudio();
    if (picked == null) return;
    final stored = await FileService.persist(picked);
    ctrl.setProjectAudio(stored, picked.name);
    if (mounted) showAppToast(context, ctrl.t('toast.audioAdded'));
  }

  Future<void> _uploadSubtitles(AppController ctrl) async {
    final picked = await FileService.pickSubtitle();
    if (picked == null) return;
    final text = await FileService.readText(picked.path);
    if (text == null) {
      if (mounted) showAppToast(context, ctrl.t('toast.subsFailed'));
      return;
    }
    ctrl.setSubtitles(parseSubtitleText(text));
    if (mounted) {
      showAppToast(context, ctrl.t('toast.subsAdded'));
      setState(() {});
    }
  }

  Future<void> _generateVoice(AppController ctrl) async {
    final scene = ctrl.project.selectedScene;
    if (scene == null || scene.caption.trim().isEmpty) {
      showAppToast(context, ctrl.t('toast.noCaption'));
      return;
    }
    if (_ttsEngine != 'browser') {
      if (!ctrl.naraV1ModelReady) {
        showAppToast(context, ctrl.t('toast.ttsNeedModel'));
        return;
      }
    }
    unawaited(ctrl.runNarrationJob(
      scene,
      deviceVoice: _ttsEngine == 'browser',
      langCode: _ttsLang,
    ));
    if (mounted) showAppToast(context, ctrl.t('toast.ttsJobStarted'));
  }

  void _transcribe(AppController ctrl) {
    final err = ctrl.validateTranscribe();
    if (err == 'no-media') {
      showAppToast(context, ctrl.t('toast.transcribeNeedVideo'));
      return;
    }
    if (err == 'need-model') {
      showAppToast(context, ctrl.t('toast.transcribeNeedModel'));
      return;
    }
    unawaited(_runTranscribe(ctrl));
    if (mounted) showAppToast(context, ctrl.t('toast.transcribeStarted'));
  }

  Future<void> _runTranscribe(AppController ctrl) async {
    final outcome = await ctrl.runTranscribeJob();
    if (!mounted) return;
    switch (outcome) {
      case 'ok':
        showAppToast(context, ctrl.t('toast.transcribeDone'));
        break;
      case 'empty':
        showAppToast(context, ctrl.t('toast.transcribeEmpty'));
        break;
      case 'no-media':
        showAppToast(context, ctrl.t('toast.transcribeNeedVideo'));
        break;
      case 'need-model':
        showAppToast(context, ctrl.t('toast.transcribeNeedModel'));
        break;
      default:
        showAppToast(context, ctrl.t('toast.transcribeFailed'));
    }
  }

  void _autoScene(AppController ctrl, String value) {
    if (value == 'off') {
      ctrl.setAutoScene('off');
      return;
    }
    final minutes = int.tryParse(value) ?? 0;
    if (minutes <= 0) return;
    unawaited(ctrl.runSceneScriptJob(minutes));
    if (mounted) showAppToast(context, ctrl.t('toast.sceneJobStarted'));
  }

  Future<void> _render(AppController ctrl) async {
    if (ctrl.project.activeScenes.isEmpty) {
      showAppToast(context, ctrl.t('toast.renderNone'));
      return;
    }
    _pause();
    setState(() {
      _rendering = true;
      _renderProgress = 0;
      _renderOutput = null;
    });
    try {
      final path = await ctrl.renderProject(onProgress: (p) {
        if (mounted) setState(() => _renderProgress = p);
      });
      if (!mounted) return;
      setState(() {
        _rendering = false;
        _renderOutput = path;
      });
      showAppToast(
        context,
        path == null
            ? ctrl.t('toast.renderUnsupported')
            : ctrl.t('toast.renderDone'),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _rendering = false);
      showAppToast(context, ctrl.t('toast.renderFailed'));
    }
  }

  void bump([VoidCallback? mutate]) {
    if (mutate != null) mutate();
    if (mounted) setState(() {});
  }

  Future<void> _renderClip(AppController ctrl) async {
    final videoPath = ctrl.project.selectedScene?.videoPath;
    if (videoPath == null || videoPath.isEmpty) {
      showAppToast(context, ctrl.t('toast.noScenes'));
      return;
    }
    _pause();
    setState(() {
      _rendering = true;
      _renderProgress = 0;
      _renderOutput = null;
    });
    try {
      final path = await ctrl.renderClipWithMedia3(
        videoPath: videoPath,
        onProgress: (p) {
          if (mounted) setState(() => _renderProgress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _rendering = false;
        _renderOutput = path;
      });
      showAppToast(
        context,
        path == null
            ? ctrl.t('toast.renderUnsupported')
            : ctrl.t('toast.renderDone'),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _rendering = false);
      showAppToast(context, ctrl.t('toast.renderFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    return _editorBuild(this, ctrl);
  }
}
