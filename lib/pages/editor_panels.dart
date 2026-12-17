part of 'editor_page.dart';

Widget _panelTitleWidget(String title, {Widget? trailing}) {
  if (trailing == null) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MonoLabel(title),
    );
  }
  return Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 480) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MonoLabel(title),
              const SizedBox(height: 8),
              trailing,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: MonoLabel(title)),
            trailing,
          ],
        );
      },
    ),
  );
}

Widget _swatchesWidget(
    List<int> values, Color selected, ValueChanged<Color> onPick) {
  return Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final v in values)
        GestureDetector(
          onTap: () => onPick(Color(v)),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: Color(v),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: colorToInt(selected) == v
                    ? AppColors.accent
                    : AppColors.line,
                width: colorToInt(selected) == v ? 2 : 1,
              ),
              gradient: v == 0x00FFFFFF
                  ? const LinearGradient(
                      colors: [Color(0xFF3A3F48), Color(0xFF20242B)])
                  : null,
            ),
          ),
        ),
    ],
  );
}

Widget _stdPanels(_EditorPageState st, AppController ctrl, Scene? scene) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _scenesPanel(st, ctrl),
      const SizedBox(height: 12),
      _inspectorPanel(st, ctrl, scene),
      const SizedBox(height: 12),
      _subtitlesPanel(st, ctrl),
      const SizedBox(height: 12),
      _autoTtsPanel(st, ctrl),
      const SizedBox(height: 12),
      _stylePanel(st, ctrl),
      const SizedBox(height: 12),
      _renderPanel(st, ctrl),
    ],
  );
}

Widget _scenesPanel(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final p = ctrl.project;
  return Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panelTitleWidget(
          t('common.scenes'),
          trailing: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill('${p.scenes.length}'),
              IconButton(
                key: const Key('add-scene-btn'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                color: AppColors.text,
                tooltip: t('editor.addScene'),
                onPressed: () {
                  ctrl.addScene();
                  st._bindSceneController(ctrl.project.selectedScene);
                  st.bump(() => st._globalT = 0);
                },
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.video_library_outlined, size: 17),
                color: AppColors.textDim,
                tooltip: t('editor.importClips'),
                onPressed: () => st._uploadMovie(ctrl),
              ),
            ],
          ),
        ),
        if (p.scenes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(t('editor.noScenes'),
                style: const TextStyle(color: AppColors.textFaint)),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: p.scenes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (context, i) {
                final s = p.scenes[i];
                final look = lookFor(s.look);
                final selected = s.id == p.selectedId;
                return InkWell(
                  key: Key('scene-tile-$i'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => st._selectScene(ctrl, s.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.accent : AppColors.lineSoft,
                      ),
                      color: selected
                          ? AppColors.accent.withOpacity(0.06)
                          : const Color(0xFF0B0D11),
                    ),
                    child: Row(
                      children: [
                        MonoLabel((i + 1).toString().padLeft(2, '0'),
                            color: selected
                                ? AppColors.accentHi
                                : AppColors.textFaint),
                        const SizedBox(width: 8),
                        Container(
                          width: 34,
                          height: 24,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            gradient:
                                LinearGradient(colors: [look.bg1, look.bg2]),
                            border: Border.all(color: AppColors.lineSoft),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.title.isEmpty
                                    ? t('editor.newSceneTitle')
                                    : s.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 2),
                              MonoLabel(
                                '${s.duration.toStringAsFixed(0)}s · ${t('editor.transition.${s.transition}')}',
                                size: 9.5,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          iconSize: 16,
                          icon: const Icon(Icons.arrow_upward),
                          color: AppColors.textFaint,
                          onPressed: () => ctrl.moveScene(-1, s.id),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          iconSize: 16,
                          icon: const Icon(Icons.arrow_downward),
                          color: AppColors.textFaint,
                          onPressed: () => ctrl.moveScene(1, s.id),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          iconSize: 16,
                          icon: const Icon(Icons.close),
                          color: const Color(0xFFFF8A70),
                          onPressed: () {
                            ctrl.deleteScene(s.id);
                            st._bindSceneController(ctrl.project.selectedScene);
                            st.bump(() => st._globalT = 0);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}

Widget _inspectorPanel(_EditorPageState st, AppController ctrl, Scene? scene) {
  final t = ctrl.t;
  final sceneIndex = scene == null
      ? -1
      : ctrl.project.scenes.indexWhere((s) => s.id == scene.id);
  return Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panelTitleWidget(
          t('editor.inspector'),
          trailing: scene == null
              ? null
              : Pill(
                  '${t('editor.sceneOf')} ${(sceneIndex + 1).toString().padLeft(2, '0')}'),
        ),
        if (scene == null)
          Text(t('editor.noScene'),
              style: const TextStyle(color: AppColors.textFaint))
        else ...[
          Labeled(
            label: t('editor.title'),
            child: TextField(
              key: const Key('scene-title-input'),
              controller: st._titleCtrl,
              decoration: const InputDecoration(isDense: true),
              onChanged: (v) =>
                  ctrl.updateScene(scene.id, (s) => s.copyWith(title: v)),
            ),
          ),
          const SizedBox(height: 10),
          Labeled(
            label: t('editor.caption'),
            child: TextField(
              key: const Key('scene-caption-input'),
              controller: st._captionCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                isDense: true,
                hintText: t('tts.placeholder'),
              ),
              onChanged: (v) =>
                  ctrl.updateScene(scene.id, (s) => s.copyWith(caption: v)),
            ),
          ),
          const SizedBox(height: 10),
          Labeled(
            label: t('editor.duration'),
            trailing: MonoLabel('${scene.duration.toStringAsFixed(1)}s',
                color: AppColors.textDim),
            child: Slider(
              value: scene.duration.clamp(1.0, 30.0),
              min: 1,
              max: 30,
              divisions: 58,
              onChanged: (v) => ctrl.updateScene(
                scene.id,
                (s) => s.copyWith(duration: (v * 2).round() / 2),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Labeled(
                  label: t('editor.transition'),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: kTransitions.contains(scene.transition)
                        ? scene.transition
                        : 'fade',
                    dropdownColor: AppColors.panelHi,
                    items: kTransitions
                        .map((tr) => DropdownMenuItem(
                              value: tr,
                              child: Text(t('editor.transition.$tr'),
                                  style: const TextStyle(fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        ctrl.updateScene(
                            scene.id, (s) => s.copyWith(transition: v));
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Labeled(
                  label: t('editor.look'),
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value:
                        kLooks.containsKey(scene.look) ? scene.look : 'Ember',
                    dropdownColor: AppColors.panelHi,
                    items: kLooks.keys
                        .map((name) => DropdownMenuItem(
                              value: name,
                              child: Row(
                                children: [
                                  ColorDot(lookFor(name).accent, size: 12),
                                  const SizedBox(width: 8),
                                  Text(name,
                                      style: const TextStyle(fontSize: 13)),
                                ],
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        ctrl.updateScene(scene.id, (s) => s.copyWith(look: v));
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
          if (scene.videoName != null ||
              scene.imageName != null ||
              ctrl.project.audioName != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (scene.videoName != null)
                  Pill('video · ${scene.videoName}', color: AppColors.textDim),
                if (scene.imageName != null)
                  Pill('image · ${scene.imageName}', color: AppColors.textDim),
                if (ctrl.project.audioName != null)
                  Pill('audio · ${ctrl.project.audioName}',
                      color: AppColors.textDim),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: ctrl.speaking
                    ? ctrl.stopSpeaking
                    : () async {
                        if (scene.caption.trim().isEmpty) {
                          showAppToast(st.context, t('toast.noCaption'));
                          return;
                        }
                        await ctrl.speakCaption(scene.caption,
                            langCode: st._ttsLang);
                      },
                icon: Icon(ctrl.speaking ? Icons.stop : Icons.volume_up,
                    size: 15),
                label: Text(t('editor.speakScene')),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  ctrl.loadSceneIntoTts(scene);
                  ctrl.setTab(3);
                },
                icon: const Icon(Icons.text_fields, size: 15),
                label: Text(t('editor.openTts')),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  ctrl.duplicateScene(scene.id);
                  st._bindSceneController(ctrl.project.selectedScene);
                  st.bump();
                },
                icon: const Icon(Icons.copy, size: 14),
                label: Text(t('common.duplicate')),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  ctrl.deleteScene(scene.id);
                  st._bindSceneController(ctrl.project.selectedScene);
                  st.bump(() => st._globalT = 0);
                },
                icon: const Icon(Icons.delete_outline, size: 15),
                label: Text(t('common.delete')),
              ),
            ],
          ),
          const SizedBox(height: 8),
          WaitingIndicator(
            active: ctrl.speaking,
            label: t('common.ready'),
            activeLabel: t('tts.speaking'),
          ),
        ],
      ],
    ),
  );
}

Widget _subtitlesPanel(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final p = ctrl.project;
  return Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panelTitleWidget(
          t('editor.subtitles'),
          trailing: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Pill('${p.subtitles.length}'),
              OutlinedButton.icon(
                key: const Key('add-cue-btn'),
                onPressed: () => ctrl.addCue(st._globalT),
                icon: const Icon(Icons.add, size: 14),
                label: Text(t('editor.addCue'),
                    style: const TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => st._uploadSubtitles(ctrl),
                icon: const Icon(Icons.upload_file, size: 14),
                label:
                    Text(t('tts.upload'), style: const TextStyle(fontSize: 11)),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
        Text(t('editor.subtitlesHint'),
            style: const TextStyle(color: AppColors.textFaint, fontSize: 12)),
        const SizedBox(height: 10),
        if (p.subtitles.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(t('editor.noCues'),
                style: const TextStyle(color: AppColors.textFaint)),
          )
        else
          ...p.subtitles.asMap().entries.map((entry) {
            final i = entry.key;
            final cue = entry.value;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0D11),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.lineSoft),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('cue-start-$i'),
                          initialValue: cue.start.toStringAsFixed(1),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(
                              fontFamily: 'PlexMono', fontSize: 12),
                          decoration: InputDecoration(
                            labelText: t('editor.cueStart'),
                            isDense: true,
                          ),
                          onChanged: (v) {
                            final d = double.tryParse(v);
                            if (d != null) ctrl.updateCue(i, start: d);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('cue-end-$i'),
                          initialValue: cue.end.toStringAsFixed(1),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          style: const TextStyle(
                              fontFamily: 'PlexMono', fontSize: 12),
                          decoration: InputDecoration(
                            labelText: t('editor.cueEnd'),
                            isDense: true,
                          ),
                          onChanged: (v) {
                            final d = double.tryParse(v);
                            if (d != null) ctrl.updateCue(i, end: d);
                          },
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        iconSize: 16,
                        icon: const Icon(Icons.close),
                        color: const Color(0xFFFF8A70),
                        onPressed: () => ctrl.removeCue(i),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: ValueKey('cue-text-$i'),
                    initialValue: cue.text,
                    maxLines: 2,
                    minLines: 1,
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: t('editor.cueText'),
                      isDense: true,
                    ),
                    onChanged: (v) => ctrl.updateCue(i, text: v),
                  ),
                ],
              ),
            );
          }),
      ],
    ),
  );
}

Widget _autoTtsPanel(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final p = ctrl.project;
  final autoValue =
      ['off', '2', '3', '4', '5'].contains(p.autoScene) ? p.autoScene : 'off';
  return Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panelTitleWidget('${t('editor.naraSar')} · ${t('editor.naraV1')}'),
        Labeled(
          label: t('editor.autoScene'),
          child: DropdownButtonFormField<String>(
            isExpanded: true,
            value: autoValue,
            dropdownColor: AppColors.panelHi,
            items: [
              DropdownMenuItem(value: 'off', child: Text(t('editor.autoOff'))),
              for (final m in [2, 3, 4, 5])
                DropdownMenuItem(
                  value: '$m',
                  child: Text(t('editor.autoMin', {'n': '$m'})),
                ),
            ],
            onChanged: (v) {
              final value = v ?? 'off';
              if (value == 'off') {
                ctrl.setAutoScene('off');
                st.bump();
                return;
              }
              st._autoScene(ctrl, value);
            },
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Labeled(
                label: t('editor.ttsEngine'),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: st._ttsEngine == 'browser'
                      ? 'browser'
                      : AppController.naraV1,
                  dropdownColor: AppColors.panelHi,
                  items: [
                    DropdownMenuItem(
                        value: AppController.naraV1,
                        child: Text(t('editor.ttsNaran'))),
                    DropdownMenuItem(
                        value: 'browser', child: Text(t('editor.ttsBrowser'))),
                  ],
                  onChanged: (v) =>
                      st.bump(() => st._ttsEngine = v ?? AppController.naraV1),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Labeled(
                label: t('editor.lang'),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: st._ttsLang,
                  dropdownColor: AppColors.panelHi,
                  items: [
                    DropdownMenuItem(
                        value: 'en', child: Text(t('editor.langEn'))),
                    DropdownMenuItem(
                        value: 'my', child: Text(t('editor.langMy'))),
                  ],
                  onChanged: (v) => st.bump(() => st._ttsLang = v ?? 'en'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('editor-generate-btn'),
          onPressed:
              ctrl.speaking ? ctrl.stopSpeaking : () => st._generateVoice(ctrl),
          icon: Icon(ctrl.speaking ? Icons.stop : Icons.graphic_eq, size: 17),
          label: Text(ctrl.speaking ? t('common.stop') : t('editor.generate')),
        ),
        if (ctrl.activeJob?.kind == 'tts') ...[
          const SizedBox(height: 8),
          Text(
            '${ctrl.activeJob!.label} · ${(ctrl.activeJob!.progress * 100).round()}%',
            style: const TextStyle(color: AppColors.accentHi, fontSize: 11.5),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          t('editor.mediaNote'),
          style: const TextStyle(
              color: AppColors.textFaint, fontSize: 12, height: 1.5),
        ),
      ],
    ),
  );
}

Widget _renderPanel(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final p = ctrl.project;
  final res = resolutionById(p.resolutionId);
  return Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panelTitleWidget(t('editor.renderTitle'), trailing: const Pill('MP4')),
        Row(
          children: [
            Expanded(
              child: Labeled(
                label: t('editor.resolution'),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: res.id,
                  dropdownColor: AppColors.panelHi,
                  items: kResolutions
                      .map((r) => DropdownMenuItem(
                            value: r.id,
                            child: Text(r.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontFamily: 'PlexMono', fontSize: 12)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) ctrl.setResolution(v);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Labeled(
                label: t('editor.fps'),
                child: DropdownButtonFormField<int>(
                  isExpanded: true,
                  value: kFpsOptions.contains(p.fps) ? p.fps : 30,
                  dropdownColor: AppColors.panelHi,
                  items: kFpsOptions
                      .map((f) => DropdownMenuItem(
                            value: f,
                            child: Text('$f fps',
                                style: const TextStyle(
                                    fontFamily: 'PlexMono', fontSize: 12)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) ctrl.setFps(v);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            const Pill('MediaCodec'),
            const Pill('Audio Mux'),
            const Pill('Media3'),
            if (p.audioName != null) Pill('♫ ${p.audioName}'),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('render-btn'),
          onPressed: st._rendering ? null : () => st._render(ctrl),
          icon: const Icon(Icons.movie_creation_outlined, size: 17),
          label: Text(
              st._rendering ? t('common.rendering') : t('editor.renderBtn')),
        ),
        if (ctrl.project.selectedScene?.videoPath != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('transform-clip-btn'),
            onPressed: st._rendering ? null : () => st._renderClip(ctrl),
            icon: const Icon(Icons.transform, size: 16),
            label: Text(t('editor.transformClip')),
          ),
        ],
        if (st._rendering) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: st._renderProgress <= 0 ? null : st._renderProgress,
              minHeight: 4,
              backgroundColor: AppColors.line,
              color: AppColors.accent,
            ),
          ),
        ],
        if (st._renderOutput != null) ...[
          const SizedBox(height: 10),
          Text(
            '${t('editor.renderDone')} · ${t('editor.renderPath')}: ${st._renderOutput}',
            style: const TextStyle(
              fontFamily: 'PlexMono',
              fontSize: 11,
              color: AppColors.textDim,
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(t('editor.renderHint'),
            style: const TextStyle(
                color: AppColors.textFaint, fontSize: 12, height: 1.5)),
      ],
    ),
  );
}
