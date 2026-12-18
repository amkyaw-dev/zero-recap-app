import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../models.dart';
import '../services/file_service.dart';
import '../services/nara_models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';

class TtsPage extends StatefulWidget {
  const TtsPage({super.key});

  @override
  State<TtsPage> createState() => _TtsPageState();
}

class _TtsPageState extends State<TtsPage> {
  late final TextEditingController _srtController;
  String _lastSrt = '';
  String _lastSpeaker = '';
  AudioPlayer? _player;
  bool _playingAudio = false;
  bool _voicesLoaded = false;

  List<NaraModelSpec> _naraVoices(
          List<NaraModelSpec> all, NaraModels models, AppController ctrl) =>
      all.where((v) => ctrl.naraModels.isInstalled(v.id)).toList();

  AudioPlayer get _audio {
    final existing = _player;
    if (existing != null) return existing;
    final player = AudioPlayer();
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingAudio = false);
    });
    _player = player;
    return player;
  }

  @override
  void initState() {
    super.initState();
    _srtController = TextEditingController();
  }

  @override
  void dispose() {
    _srtController.dispose();
    _player?.dispose();
    super.dispose();
  }

  Future<void> _pickFile(AppController ctrl) async {
    final picked = await FileService.pickSubtitle();
    if (picked == null) return;
    final text = await FileService.readText(picked.path);
    if (text == null) {
      if (mounted) showAppToast(context, ctrl.t('toast.pickFailed'));
      return;
    }
    ctrl.setTtsSrt(text);
    _lastSrt = text;
    _srtController.text = text;
    if (mounted) {
      setState(() {});
      showAppToast(context, ctrl.t('toast.subsAdded'));
    }
  }

  Future<void> _generate(AppController ctrl) async {
    final result = await ctrl.generateTtsAudio();
    if (!mounted) return;
    switch (result) {
      case 'need-model':
        showAppToast(context, ctrl.t('toast.ttsNeedModel'));
        break;
      case 'lang':
        showAppToast(context, ctrl.t('toast.ttsEnglishOnly'));
        break;
      case 'no-cues':
        showAppToast(context, ctrl.t('toast.noCaption'));
        break;
      case 'ok':
        showAppToast(context, ctrl.t('toast.ttsDone'));
        break;
      default:
        showAppToast(context, ctrl.t('toast.ttsFailed'));
    }
  }

  Future<void> _generateGemini(AppController ctrl) async {
    final result = await ctrl.generateTtsAudioGemini();
    if (!mounted) return;
    switch (result) {
      case 'need-key':
        showAppToast(context, ctrl.t('toast.ttsNeedKey'));
        break;
      case 'no-cues':
        showAppToast(context, ctrl.t('toast.noCaption'));
        break;
      case 'ok':
        showAppToast(context, ctrl.t('toast.ttsDone'));
        break;
      default:
        showAppToast(context, ctrl.t('toast.ttsFailed'));
    }
  }

  Future<void> _playAudio(AppController ctrl) async {
    if (ctrl.ttsAudioPath == null || ctrl.ttsAudioPath!.isEmpty) {
      final result = await ctrl.readTtsCues();
      if (!mounted) return;
      if (result == 'no-cues') showAppToast(context, ctrl.t('toast.noCaption'));
      return;
    }
    try {
      if (_playingAudio) {
        await _audio.stop();
        if (mounted) setState(() => _playingAudio = false);
        return;
      }
      await _audio.stop();
      await _audio.play(DeviceFileSource(ctrl.ttsAudioPath!));
      if (mounted) setState(() => _playingAudio = true);
    } catch (_) {
      if (mounted) showAppToast(context, ctrl.t('toast.ttsFailed'));
    }
  }

  Future<void> _download(AppController ctrl) async {
    final path = await ctrl.saveTtsFile();
    if (!mounted) return;
    if (path == null) {
      showAppToast(context, ctrl.t('toast.noCaption'));
      return;
    }
    showAppToast(context, '${ctrl.t('toast.fileSaved')}\n$path');
  }

  void _saveToScene(AppController ctrl) {
    final scene = ctrl.project.selectedScene;
    if (scene == null) return;
    final cues = parseSubtitleText(_srtController.text);
    if (cues.isEmpty) {
      showAppToast(context, ctrl.t('toast.noCaption'));
      return;
    }
    final hasAudio = ctrl.ttsAudioPath != null && ctrl.ttsAudioPath!.isNotEmpty;
    ctrl.attachTtsToSelectedScene(_srtController.text);
    showAppToast(context, ctrl.t(hasAudio ? 'tts.savedAudio' : 'tts.saved'));
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    final t = ctrl.t;
    final srt = ctrl.ensureTtsSrt();
    if (_lastSrt != srt) {
      _lastSrt = srt;
      _srtController.text = srt;
    }
    if (_lastSpeaker != ctrl.data.ttsSpeaker)
      _lastSpeaker = ctrl.data.ttsSpeaker;

    if (!_voicesLoaded) {
      _voicesLoaded = true;
      ctrl.tts.loadVoices().then((_) {
        if (mounted) setState(() {});
      });
    }

    final cues = parseSubtitleText(_srtController.text);
    final liveSrt = cues.isEmpty ? '' : cuesToSrt(cues);
    final scenes = ctrl.project.scenes;
    final selectedScene = ctrl.project.selectedScene;
    final history = ctrl.data.ttsHistory;
    final isMy = ctrl.isMyanmar;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                eyebrow: t('tts.eyebrow'),
                title1: t('tts.title1'),
                title2: t('tts.title2'),
                lede: t('tts.lede'),
              ),
              const SizedBox(height: 20),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelHeader(
                      t('tts.srtInput'),
                      trailing: OutlinedButton.icon(
                        key: const Key('tts-upload-btn'),
                        onPressed: () => _pickFile(ctrl),
                        icon: const Icon(Icons.upload_file, size: 16),
                        label: Text(t('tts.upload'),
                            style: const TextStyle(fontSize: 11.5)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Pill(t('editor.naraV1')),
                        const SizedBox(width: 6),
                        Pill(ctrl.naraV1ModelReady ? 'ONNX' : '—'),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ctrl.naraV1ModelReady
                                ? t('tts.engineOnnx')
                                : t('tts.engineNote'),
                            style: const TextStyle(
                                color: AppColors.textFaint, fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_naraVoices(ctrl.naraV1Voices, ctrl.naraModels, ctrl)
                        .isNotEmpty) ...[
                      Labeled(
                        label: t('tts.naraVoice'),
                        trailing: MonoLabel(t('tts.naraSpeaker'),
                            color: AppColors.textDim),
                        child: DropdownButtonFormField<String>(
                          key: const Key('tts-nara-voice'),
                          isExpanded: true,
                          value: ctrl.naraV1Voices
                                  .any((v) => v.id == ctrl.naraVoiceId)
                              ? ctrl.naraVoiceId
                              : null,
                          dropdownColor: AppColors.panelHi,
                          hint: Text(
                            t('tts.naraVoice'),
                            style: const TextStyle(fontSize: 13),
                          ),
                          items: _naraVoices(
                                  ctrl.naraV1Voices, ctrl.naraModels, ctrl)
                              .map((v) => DropdownMenuItem(
                                    value: v.id,
                                    child: Text(
                                      v.voice ?? v.title,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13.5),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (id) {
                            if (id != null) {
                              ctrl.setNaraVoice(id);
                              setState(() {});
                            }
                          },
                        ),
                      ),
                    ] else ...[
                      Text(
                        t('tts.naraVoiceNone'),
                        style: const TextStyle(
                            color: AppColors.accentHi, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 12),
                    if (scenes.isNotEmpty) ...[
                      Labeled(
                        label: t('tts.scene'),
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: selectedScene?.id,
                          dropdownColor: AppColors.panelHi,
                          items: scenes
                              .asMap()
                              .entries
                              .map((e) => DropdownMenuItem(
                                    value: e.value.id,
                                    child: Text(
                                      '${(e.key + 1).toString().padLeft(2, '0')} — ${e.value.title}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13.5),
                                    ),
                                  ))
                              .toList(),
                          onChanged: (id) {
                            if (id == null) return;
                            final scene = ctrl.sceneById(id);
                            if (scene == null) return;
                            ctrl.selectScene(id);
                            ctrl.loadSceneIntoTts(scene);
                            _lastSrt = ctrl.ttsSrt;
                            _srtController.text = ctrl.ttsSrt;
                            setState(() {});
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Labeled(
                      label: t('tts.script'),
                      trailing: MonoLabel('${cues.length} ${t('tts.cues')}',
                          color: AppColors.textDim),
                      child: TextField(
                        key: const Key('tts-srt-input'),
                        controller: _srtController,
                        maxLines: 9,
                        minLines: 6,
                        style: const TextStyle(
                          fontFamily: 'PlexMono',
                          fontFamilyFallback: ['NotoSansMyanmar'],
                          fontSize: 12.5,
                          height: 1.55,
                          color: AppColors.text,
                        ),
                        decoration: InputDecoration(
                          hintText: t('tts.srtPlaceholder'),
                          hintStyle: const TextStyle(
                            fontFamily: 'PlexMono',
                            fontSize: 12,
                            height: 1.55,
                            color: AppColors.textFaint,
                          ),
                        ),
                        onChanged: (value) {
                          ctrl.setTtsSrt(value);
                          _lastSrt = value;
                          setState(() {});
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(t('tts.plainNote'),
                        style: const TextStyle(
                            color: AppColors.textFaint, fontSize: 12)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('tts-generate-btn'),
                          onPressed: ctrl.ttsGenerating || ctrl.ttsReading
                              ? null
                              : () => _generate(ctrl),
                          icon: const Icon(Icons.auto_awesome, size: 16),
                          label: Text(t('tts.generateOnnx')),
                        ),
                        OutlinedButton.icon(
                          key: const Key('tts-gemini-btn'),
                          onPressed: ctrl.ttsGenerating || ctrl.ttsReading
                              ? null
                              : () => _generateGemini(ctrl),
                          icon: const Icon(Icons.public, size: 16),
                          label: Text(t('tts.generateGemini')),
                        ),
                        OutlinedButton.icon(
                          key: const Key('tts-read-btn'),
                          onPressed: ctrl.ttsReading
                              ? null
                              : () async {
                                  final result = await ctrl.readTtsCues();
                                  if (result == 'no-cues' && context.mounted) {
                                    showAppToast(context, t('toast.noCaption'));
                                  }
                                },
                          icon: const Icon(Icons.volume_up, size: 16),
                          label: Text(t('tts.read')),
                        ),
                        OutlinedButton(
                          onPressed: ctrl.stopTtsRead,
                          child: Text(t('common.stop')),
                        ),
                        OutlinedButton(
                          onPressed: () => _saveToScene(ctrl),
                          child: Text(t('tts.save')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    WaitingIndicator(
                      active: ctrl.ttsWaiting,
                      label: ctrl.ttsWaiting
                          ? (isMy ? 'ဖတ်ပြနေသည် / ဖန်တီးနေသည်…' : 'Working…')
                          : t('common.ready'),
                      activeLabel: ctrl.ttsWaitLabel,
                    ),
                    const SizedBox(height: 14),
                    PanelHeader(
                      t('tts.stream'),
                      trailing: const Pill('SRT'),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      key: const Key('tts-srt-live'),
                      width: double.infinity,
                      constraints:
                          const BoxConstraints(minHeight: 90, maxHeight: 220),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF05060A),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          liveSrt.isEmpty ? t('tts.noCues') : liveSrt,
                          style: TextStyle(
                            fontFamily: 'PlexMono',
                            fontFamilyFallback: const ['NotoSansMyanmar'],
                            fontSize: 11.5,
                            height: 1.6,
                            color: liveSrt.isEmpty
                                ? AppColors.textFaint
                                : AppColors.textDim,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelHeader(
                      t('tts.geminiSection'),
                      trailing: const Pill('Gemini'),
                    ),
                    const SizedBox(height: 6),
                    Text(t('tts.geminiSeparate'),
                        style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 12,
                            height: 1.45)),
                    const SizedBox(height: 10),
                    Labeled(
                      label: t('tts.speaker'),
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: kSpeakers.contains(ctrl.data.ttsSpeaker)
                            ? ctrl.data.ttsSpeaker
                            : kSpeakers.first,
                        dropdownColor: AppColors.panelHi,
                        items: kSpeakers
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(speakerLabel(s),
                                      style: const TextStyle(
                                          fontFamily: 'PlexMono',
                                          fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) ctrl.setTtsSpeaker(v);
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(t('tts.speakerHint'),
                        style: const TextStyle(
                            color: AppColors.textFaint, fontSize: 12)),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    PanelHeader(
                      t('tts.deviceSection'),
                      trailing: MonoLabel(
                        ctrl.voices.isEmpty
                            ? t('tts.noVoices')
                            : '${ctrl.voices.length} ${t('tts.voices')}',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Labeled(
                      label: t('tts.voice'),
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value:
                            ctrl.voices.any((v) => v.name == ctrl.ttsVoiceName)
                                ? ctrl.ttsVoiceName
                                : null,
                        dropdownColor: AppColors.panelHi,
                        hint: Text(
                          ctrl.voices.isEmpty
                              ? t('tts.noVoices')
                              : t('tts.voice'),
                          style: const TextStyle(fontSize: 13),
                        ),
                        items: ctrl.voices
                            .map((v) => DropdownMenuItem(
                                  value: v.name,
                                  child: Text('${v.name} · ${v.locale}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) ctrl.setTtsVoice(v);
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Labeled(
                      label: t('tts.rate'),
                      trailing: MonoLabel(
                          '${(ctrl.ttsRate * 2).toStringAsFixed(1)}×',
                          color: AppColors.textDim),
                      child: Slider(
                        value: ctrl.ttsRate.clamp(0.25, 1.0),
                        min: 0.25,
                        max: 1.0,
                        divisions: 15,
                        onChanged: ctrl.setTtsRate,
                      ),
                    ),
                    Labeled(
                      label: t('tts.pitch'),
                      trailing: MonoLabel(ctrl.ttsPitch.toStringAsFixed(1),
                          color: AppColors.textDim),
                      child: Slider(
                        value: ctrl.ttsPitch.clamp(0.5, 2.0),
                        min: 0.5,
                        max: 2.0,
                        divisions: 15,
                        onChanged: ctrl.setTtsPitch,
                      ),
                    ),
                    Text(t('tts.langNote'),
                        style: const TextStyle(
                            color: AppColors.textFaint, fontSize: 12)),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    PanelHeader(t('tts.playDownload')),
                    const SizedBox(height: 10),
                    if (ctrl.ttsAudioPath != null &&
                        ctrl.ttsAudioPath!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'WAV · ${File(ctrl.ttsAudioPath!).uri.pathSegments.last}',
                          style: const TextStyle(
                              fontFamily: 'PlexMono',
                              fontSize: 11.5,
                              color: AppColors.textDim),
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('tts-play-btn'),
                            onPressed:
                                ctrl.ttsWaiting ? null : () => _playAudio(ctrl),
                            icon: Icon(
                                _playingAudio ? Icons.stop : Icons.play_arrow,
                                size: 18),
                            label: Text(_playingAudio
                                ? t('common.stop')
                                : t('tts.play')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('tts-download-btn'),
                            onPressed: () => _download(ctrl),
                            icon: const Icon(Icons.download, size: 16),
                            label: Text(
                              (ctrl.ttsAudioPath != null &&
                                      ctrl.ttsAudioPath!.isNotEmpty)
                                  ? t('tts.download')
                                  : t('tts.downloadSrt'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(t('tts.audioHint'),
                        style: const TextStyle(
                            color: AppColors.textFaint,
                            fontSize: 12,
                            height: 1.5)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D11),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.lineSoft),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.graphic_eq,
                              size: 14, color: AppColors.textFaint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ctrl.ttsStatus,
                              style: const TextStyle(
                                  fontFamily: 'PlexMono',
                                  fontFamilyFallback: ['NotoSansMyanmar'],
                                  fontSize: 11,
                                  color: AppColors.textDim),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelHeader(
                      t('tts.history'),
                      trailing: Pill('${history.length}'),
                    ),
                    const SizedBox(height: 10),
                    if (history.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(t('tts.noHistory'),
                            style: const TextStyle(color: AppColors.textFaint)),
                      )
                    else
                      ...history.map((entry) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0B0D11),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.lineSoft),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        entry.snippet,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 4),
                                      MonoLabel(
                                        '${speakerLabel(entry.speaker)} · ${entry.cues} ${t('tts.cues')} · ${formatSec(entry.duration)} · ${DateTime.fromMillisecondsSinceEpoch(entry.at).toLocal().toString().substring(0, 16)}',
                                        size: 10,
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    ctrl.loadTtsHistory(entry);
                                    _lastSrt = ctrl.ttsSrt;
                                    _srtController.text = ctrl.ttsSrt;
                                    setState(() {});
                                  },
                                  child: Text(t('tts.load')),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close, size: 16),
                                  color: AppColors.textFaint,
                                  onPressed: () =>
                                      ctrl.deleteTtsHistory(entry.id),
                                ),
                              ],
                            ),
                          )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Waiting Animation System: animated equalizer bars + status label.
class WaitingIndicator extends StatefulWidget {
  final bool active;
  final String label;
  final String activeLabel;

  const WaitingIndicator({
    super.key,
    required this.active,
    required this.label,
    this.activeLabel = '',
  });

  @override
  State<WaitingIndicator> createState() => _WaitingIndicatorState();
}

class _WaitingIndicatorState extends State<WaitingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant WaitingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.active
        ? (widget.activeLabel.isEmpty ? widget.label : widget.activeLabel)
        : widget.label;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.active
              ? AppColors.accent.withOpacity(0.5)
              : AppColors.lineSoft,
        ),
        color: widget.active
            ? AppColors.accent.withOpacity(0.08)
            : const Color(0xFF0B0D11),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 18,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(5, (i) {
                    final phase = _controller.value * 2 * math.pi + i * 0.7;
                    final h = widget.active
                        ? 5 + (math.sin(phase) * 0.5 + 0.5) * 13
                        : 4.0 + (i % 2) * 2.0;
                    return Container(
                      width: 3,
                      height: h,
                      decoration: BoxDecoration(
                        color: widget.active
                            ? AppColors.accentHi
                            : AppColors.textFaint,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    );
                  }),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'PlexMono',
                fontFamilyFallback: const ['NotoSansMyanmar'],
                fontSize: 10.5,
                letterSpacing: context.localeIsMy ? 0.2 : 1.2,
                color: widget.active ? AppColors.text : AppColors.textDim,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on BuildContext {
  bool get localeIsMy => Localizations.localeOf(this).languageCode == 'my';
}
