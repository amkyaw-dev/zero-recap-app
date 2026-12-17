import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../models.dart';
import '../services/file_service.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';

const Map<String, List<String>> kHtmlTemplates = {
  'title': [
    '<div class="frame">\n  <div class="tag">ZERO RECAP</div>\n  <h1>Midnight Heist</h1>\n  <p>A movie recap, from zero.</p>\n</div>',
    'body { display: flex; align-items: center; justify-content: center; color: #f4ecdd; font-family: Georgia, serif; }\n.frame { width: 78%; text-align: center; }\n.tag { font-family: monospace; font-size: 1.3vw; letter-spacing: 0.35em; color: #ff7a57; }\nh1 { font-size: 7.5vw; font-weight: 500; margin: 0.25em 0 0.2em; line-height: 1.05; }\np { font-size: 2vw; color: #c9c2b4; margin: 0; }'
  ],
  'quote': [
    '<div class="frame">\n  <div class="tag">THE LINE</div>\n  <h1>\u201cEvery ending starts with a choice.\u201d</h1>\n  <p>Zero Recap</p>\n</div>',
    'body { display: flex; align-items: center; justify-content: center; color: #f4ecdd; font-family: Georgia, serif; }\n.frame { width: 80%; text-align: center; }\n.tag { font-family: monospace; font-size: 1.2vw; letter-spacing: 0.35em; color: #ff7a57; }\nh1 { font-size: 5.4vw; font-style: italic; font-weight: 500; margin: 0.3em 0; line-height: 1.2; }\np { font-size: 1.8vw; color: #c9c2b4; }'
  ],
  'stat': [
    '<div class="frame">\n  <div class="tag">BY THE NUMBERS</div>\n  <h1>4 scenes \u00b7 23 seconds</h1>\n  <p>One night. One story.</p>\n</div>',
    'body { display: flex; align-items: center; justify-content: center; color: #f4ecdd; font-family: Georgia, serif; }\n.frame { width: 80%; text-align: center; }\n.tag { font-family: monospace; font-size: 1.2vw; letter-spacing: 0.35em; color: #ff7a57; }\nh1 { font-size: 6vw; font-weight: 500; margin: 0.25em 0; }\np { font-size: 2vw; color: #c9c2b4; }'
  ],
  'end': [
    '<div class="frame">\n  <div class="tag">ZERO RECAP</div>\n  <h1>Thanks for watching</h1>\n  <p>Follow for more recaps.</p>\n</div>',
    'body { display: flex; align-items: center; justify-content: center; color: #f4ecdd; font-family: Georgia, serif; }\n.frame { width: 78%; text-align: center; }\n.tag { font-family: monospace; font-size: 1.2vw; letter-spacing: 0.35em; color: #ff7a57; }\nh1 { font-size: 6.5vw; font-weight: 500; margin: 0.25em 0; }\np { font-size: 2vw; color: #c9c2b4; }'
  ],
};

const List<Color> kHtmlBgColors = [
  Color(0xFF050608),
  Color(0xFF0B1220),
  Color(0xFF2C1747),
  Color(0xFF3B1208),
  Color(0xFF143324),
  Color(0xFF42300F),
  Color(0xFF1F2937),
  Color(0xFF4C0D12),
];

class HtmlPage extends StatefulWidget {
  const HtmlPage({super.key});

  @override
  State<HtmlPage> createState() => _HtmlPageState();
}

class _HtmlPageState extends State<HtmlPage>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _htmlController;
  late final TextEditingController _cssController;
  late final AnimationController _previewController;
  int _duration = 6;
  int _fps = 30;
  String _resolution = '720p169';
  String _motion = 'zoom';
  Color _bg = kHtmlBgColors.first;
  bool _bgCustom = false;
  bool _rendering = false;
  double _progress = 0;
  String? _output;

  @override
  void initState() {
    super.initState();
    _htmlController = TextEditingController(text: kHtmlTemplates['title']![0]);
    _cssController = TextEditingController(text: kHtmlTemplates['title']![1]);
    _previewController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _htmlController.dispose();
    _cssController.dispose();
    _previewController.dispose();
    super.dispose();
  }

  void _applyTemplate(String key) {
    setState(() {
      _htmlController.text = kHtmlTemplates[key]![0];
      _cssController.text = kHtmlTemplates[key]![1];
      _output = null;
    });
  }

  Future<void> _pickHtml() async {
    final picked = await FileService.pickHtml();
    if (picked == null) return;
    final text = await FileService.readText(picked.path);
    if (text != null) {
      _htmlController.text = text;
      setState(() => _output = null);
    }
  }

  HtmlCard _card() {
    final card = parseHtmlCard(_htmlController.text, _cssController.text);
    return _bgCustom
        ? card.copyWith(bg1: _bg.toARGB32(), bg2: _bg.toARGB32())
        : card;
  }

  Future<void> _render(AppController ctrl) async {
    final card = _card();
    if (card.title.isEmpty) {
      showAppToast(context, ctrl.t('html.empty'));
      return;
    }
    final res = resolutionById(_resolution);
    setState(() {
      _rendering = true;
      _progress = 0;
      _output = null;
    });
    try {
      final path = await ctrl.renderHtmlCard(
        card: card,
        duration: _duration.toDouble(),
        width: res.width,
        height: res.height,
        fps: _fps,
        motion: _motion,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _rendering = false;
        _output = path;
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

  Future<void> _download(AppController ctrl) async {
    final src = _output;
    if (src == null || src.isEmpty) return;
    try {
      final base = await getApplicationDocumentsDirectory();
      final dir = Directory('${base.path}/ZeroRecap');
      if (!await dir.exists()) await dir.create(recursive: true);
      final dest = '${dir.path}/zero-recap-html.mp4';
      await File(src).copy(dest);
      if (!mounted) return;
      showAppToast(context, '${ctrl.t('toast.fileSaved')}\n$dest');
    } catch (_) {
      if (mounted) showAppToast(context, ctrl.t('toast.renderFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    final t = ctrl.t;
    final res = resolutionById(_resolution);
    final card = _card();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                eyebrow: t('html.eyebrow'),
                title1: t('html.title1'),
                title2: t('html.title2'),
                lede: t('html.lede'),
              ),
              const SizedBox(height: 20),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelHeader(
                      t('html.template'),
                      trailing:
                          Pill('${res.width} × ${res.height} · ${_fps}fps'),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entry in const [
                          ['title', 'html.tpl.title'],
                          ['quote', 'html.tpl.quote'],
                          ['stat', 'html.tpl.stat'],
                          ['end', 'html.tpl.end'],
                        ])
                          ActionChip(
                            label: Text(t(entry[1])),
                            onPressed: () => _applyTemplate(entry[0]),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Labeled(
                      label: 'HTML',
                      trailing: TextButton.icon(
                        onPressed: _pickHtml,
                        icon: const Icon(Icons.upload_file, size: 15),
                        label: const Text('Upload .html'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppColors.accentHi,
                        ),
                      ),
                      child: TextField(
                        key: const Key('html-code-input'),
                        controller: _htmlController,
                        maxLines: 6,
                        minLines: 5,
                        style: const TextStyle(
                          fontFamily: 'PlexMono',
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.text,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration:
                            const InputDecoration(hintText: '<h1>Title</h1>'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Labeled(
                      label: t('html.code'),
                      child: TextField(
                        controller: _cssController,
                        maxLines: 5,
                        minLines: 4,
                        style: const TextStyle(
                          fontFamily: 'PlexMono',
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.text,
                        ),
                        decoration: const InputDecoration(
                            hintText: 'body { color: #f4ecdd; }'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Labeled(
                            label: t('html.duration'),
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              value: _duration,
                              dropdownColor: AppColors.panelHi,
                              items: [3, 4, 5, 6, 8, 10, 12, 15]
                                  .map((s) => DropdownMenuItem(
                                        value: s,
                                        child: Text('$s s',
                                            style: const TextStyle(
                                                fontFamily: 'PlexMono',
                                                fontSize: 12.5)),
                                      ))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _duration = v ?? 6),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Labeled(
                            label: t('html.fps'),
                            child: DropdownButtonFormField<int>(
                              isExpanded: true,
                              value: _fps,
                              dropdownColor: AppColors.panelHi,
                              items: kFpsOptions
                                  .map((f) => DropdownMenuItem(
                                        value: f,
                                        child: Text('$f fps',
                                            style: const TextStyle(
                                                fontFamily: 'PlexMono',
                                                fontSize: 12.5)),
                                      ))
                                  .toList(),
                              onChanged: (v) => setState(() => _fps = v ?? 30),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Labeled(
                            label: t('html.resolution'),
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _resolution,
                              dropdownColor: AppColors.panelHi,
                              items: kResolutions
                                  .map((r) => DropdownMenuItem(
                                        value: r.id,
                                        child: Text(r.label,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontFamily: 'PlexMono',
                                                fontSize: 11.5)),
                                      ))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _resolution = v ?? '720p169'),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Labeled(
                            label: t('html.motion'),
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: _motion,
                              dropdownColor: AppColors.panelHi,
                              items: [
                                DropdownMenuItem(
                                    value: 'zoom',
                                    child: Text(t('html.motion.zoom'))),
                                DropdownMenuItem(
                                    value: 'fade',
                                    child: Text(t('html.motion.fade'))),
                                DropdownMenuItem(
                                    value: 'none',
                                    child: Text(t('html.motion.none'))),
                              ],
                              onChanged: (v) =>
                                  setState(() => _motion = v ?? 'zoom'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Labeled(
                            label: t('editor.background'),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final color in kHtmlBgColors)
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _bg = color;
                                      _bgCustom = true;
                                    }),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: color,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: _bgCustom && _bg == color
                                              ? AppColors.accent
                                              : AppColors.line,
                                          width:
                                              _bgCustom && _bg == color ? 2 : 1,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('html-render-btn'),
                            onPressed: _rendering ? null : () => _render(ctrl),
                            icon: const Icon(Icons.movie_creation_outlined,
                                size: 17),
                            label: Text(_rendering
                                ? t('common.rendering')
                                : t('html.render')),
                          ),
                        ),
                        if (_output != null) ...[
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _download(ctrl),
                            icon: const Icon(Icons.download, size: 16),
                            label: Text(t('html.download')),
                          ),
                        ],
                      ],
                    ),
                    if (_rendering) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: _progress <= 0 ? null : _progress,
                          minHeight: 4,
                          backgroundColor: AppColors.line,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                    if (_output != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        '${t('editor.renderDone')} · $_output',
                        style: const TextStyle(
                          fontFamily: 'PlexMono',
                          fontSize: 11,
                          color: AppColors.textDim,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(t('html.hint'),
                        style: const TextStyle(
                            color: AppColors.textFaint, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PanelHeader(
                      t('html.preview'),
                      trailing:
                          Pill('${res.width} × ${res.height} · ${_fps}fps'),
                    ),
                    const SizedBox(height: 10),
                    AnimatedBuilder(
                      animation: _previewController,
                      builder: (context, _) {
                        final localT =
                            _previewController.value * _duration.toDouble();
                        return AspectRatio(
                          aspectRatio: res.width / res.height,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(card.bg1),
                                        Color(card.bg2),
                                      ],
                                    ),
                                  ),
                                ),
                                HtmlCardPreview(
                                  card: card,
                                  localT: localT,
                                  motion: _motion,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(t('html.hint'),
                        style: const TextStyle(
                            color: AppColors.textFaint, fontSize: 12)),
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
