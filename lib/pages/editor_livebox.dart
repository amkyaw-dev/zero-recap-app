part of 'editor_page.dart';

Widget _editorBuild(_EditorPageState st, AppController ctrl) {
  final p = ctrl.project;
  final total = p.totalDuration;

  final selIndex = p.scenes.indexWhere((s) => s.id == p.selectedId);
  final activeIndex = st._playing
      ? st._sceneIndexAt(
          p, st._globalT.clamp(0.0, total > 0 ? total - 0.001 : 0.0))
      : (selIndex >= 0 ? selIndex : 0);
  final scene = p.scenes.isEmpty
      ? null
      : p.scenes[
          activeIndex >= p.scenes.length ? p.scenes.length - 1 : activeIndex];
  final sceneStart = st._sceneStart(p, activeIndex);
  final localT = scene == null
      ? 0.0
      : (st._playing
          ? (st._globalT - sceneStart)
          : (st._globalT - sceneStart).clamp(0.0, scene.duration));
  final globalTime = sceneStart + localT;
  final currentCue = cueAtTime(p.subtitles, globalTime);

  if (st._editSceneId != (scene?.id)) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (st.mounted) {
        st._bindSceneController(scene);
        st.bump();
      }
    });
  }

  final visualPath = scene?.visualPath;
  if (visualPath != st._loadedImagePath) {
    st._loadedImagePath = visualPath;
    st._image = null;
    if (visualPath != null) {
      loadUiImage(visualPath).then((img) {
        if (st.mounted) st.bump(() => st._image = img);
      });
    }
  }

  final res = resolutionById(p.resolutionId);
  final aspect = res.width / res.height;

  return LayoutBuilder(
    builder: (context, box) {
      final maxLive = (box.maxHeight * 0.56).clamp(220.0, 560.0);
      return Stack(
        children: [
          Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxLive),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: _liveBoxWidget(st, ctrl, scene, activeIndex, localT,
                      total, currentCue, aspect),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 132),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [_stdPanels(st, ctrl, scene)],
                  ),
                ),
              ),
            ],
          ),
          _editorDock(st, ctrl),
        ],
      );
    },
  );
}

Widget _liveBoxWidget(
  _EditorPageState st,
  AppController ctrl,
  Scene? scene,
  int index,
  double localT,
  double total,
  Cue? currentCue,
  double aspect,
) {
  final t = ctrl.t;
  final p = ctrl.project;
  final activePos = scene == null || !scene.enabled
      ? index
      : p.activeScenes.indexWhere((s) => s.id == scene.id);
  final stageIndex = (activePos < 0 ? index : activePos) + 1;
  return Panel(
    key: const Key('live-box'),
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                  color: AppColors.accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MonoLabel(t('editor.liveBox'),
                  color: AppColors.text, ellipsize: true),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              key: const Key('livebox-models-btn'),
              onPressed: () => ctrl.setTab(4),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accentHi,
                side: const BorderSide(color: AppColors.line),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(t('editor.models'),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 11)),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              key: const Key('touch-btn'),
              onPressed: ctrl.toggleTouch,
              style: OutlinedButton.styleFrom(
                foregroundColor:
                    ctrl.touch ? AppColors.accentHi : AppColors.textDim,
                side: BorderSide(
                    color: ctrl.touch ? AppColors.accent : AppColors.line),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(t('editor.touch'),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('project-title-input'),
                initialValue: p.title,
                style: const TextStyle(fontFamily: 'Fraunces', fontSize: 15.5),
                decoration: InputDecoration(
                  labelText: t('editor.projectTitle'),
                  isDense: true,
                ),
                onChanged: ctrl.setProjectTitle,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MonoLabel(
                  '${p.activeScenes.length}/${p.scenes.length} ${t('common.scenes')}',
                ),
                const SizedBox(height: 2),
                MonoLabel(formatSec(total), color: AppColors.textDim),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, stageBox) {
          final w = stageBox.maxWidth.isFinite ? stageBox.maxWidth : 320.0;
          final h = (w / aspect).clamp(150.0, 215.0);
          return Center(
            child: SizedBox(
              height: h,
              child: GestureDetector(
                onHorizontalDragEnd: (details) {
                  final v = details.primaryVelocity ?? 0;
                  if (v < -220) st._gotoScene(ctrl, index + 1);
                  if (v > 220) st._gotoScene(ctrl, index - 1);
                },
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF050608),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.lineSoft),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: SceneStage(
                        scene: scene,
                        style: ctrl.style,
                        imageStyle: ctrl.imageStyle,
                        localT: localT,
                        sceneIndex: stageIndex,
                        sceneCount: p.activeScenes.isEmpty
                            ? p.scenes.length
                            : p.activeScenes.length,
                        subtitleText: currentCue?.text,
                        image: st._image,
                        aspectRatio: aspect,
                      ),
                    ),
                    if (scene != null && !scene.enabled)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          key: const Key('live-box-off'),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xCC050608),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFF8A70)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.visibility_off_outlined,
                                  size: 13, color: Color(0xFFFFB4A1)),
                              const SizedBox(width: 5),
                              MonoLabel(t('editor.sceneOff'),
                                  color: const Color(0xFFFFB4A1), size: 10),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        }),
        if (p.scenes.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            t('editor.noScenes'),
            style: const TextStyle(color: AppColors.textFaint, fontSize: 12),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              key: const Key('editor-play-btn'),
              onPressed: () => st._togglePlay(ctrl),
              icon:
                  Icon(st._playing ? Icons.pause : Icons.play_arrow, size: 18),
              label: Text(st._playing ? t('common.pause') : t('common.play')),
            ),
            OutlinedButton.icon(
              onPressed: () {
                st._pause();
                if (p.scenes.isNotEmpty) {
                  st._selectScene(ctrl, p.scenes.first.id);
                  st.bump(() => st._globalT = 0);
                }
              },
              icon: const Icon(Icons.replay, size: 15),
              label: Text(t('common.restart')),
            ),
            OutlinedButton(
              onPressed: p.scenes.isEmpty
                  ? null
                  : () => st._gotoScene(ctrl, index - 1),
              child: const Text('‹'),
            ),
            OutlinedButton(
              onPressed: p.scenes.isEmpty
                  ? null
                  : () => st._gotoScene(ctrl, index + 1),
              child: const Text('›'),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(value: ctrl.data.narrate, onChanged: ctrl.setNarrate),
                Text(t('editor.narrate'),
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textDim)),
              ],
            ),
            MonoLabel(
              '${formatSec(st._globalT)} / ${formatSec(total)}',
              color: AppColors.textDim,
            ),
          ],
        ),
        _jobStripWidget(ctrl),
        _mediaChipsWidget(ctrl, scene),
      ],
    ),
  );
}

Widget _jobStripWidget(AppController ctrl) {
  final active = ctrl.activeJob;
  final last = ctrl.jobs.isEmpty ? null : ctrl.jobs.first;
  final job = active ?? last;
  if (job == null) return const SizedBox.shrink();
  final running = active != null;
  final done = job.status == 'done';
  final iconColor = running
      ? AppColors.accentHi
      : (done ? AppColors.accentHi : const Color(0xFFFF6B6B));
  final pct = (job.progress * 100).round();
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Container(
      key: const Key('bg-job-strip'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.panelHi,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.lineSoft),
      ),
      child: Row(
        children: [
          if (running)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(
              done ? Icons.check_circle_outline : Icons.error_outline,
              size: 15,
              color: iconColor,
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              job.message.isEmpty ? job.label : '${job.label} · ${job.message}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textDim),
            ),
          ),
          const SizedBox(width: 8),
          if (running)
            MonoLabel('$pct%', color: AppColors.accentHi, size: 10.5)
          else
            InkWell(
              key: const Key('bg-job-dismiss'),
              onTap: ctrl.clearFinishedJobs,
              child:
                  const Icon(Icons.close, size: 15, color: AppColors.textFaint),
            ),
        ],
      ),
    ),
  );
}

Widget _mediaChipsWidget(AppController ctrl, Scene? scene) {
  final t = ctrl.t;
  final p = ctrl.project;
  final chips = <Widget>[];
  void add(IconData icon, String label, {bool highlight = false}) {
    chips.add(Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.panelHi,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
            color: highlight ? AppColors.accent : AppColors.lineSoft),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 12,
              color: highlight ? AppColors.accentHi : AppColors.textDim),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: highlight ? AppColors.accentHi : AppColors.textDim,
              ),
            ),
          ),
        ],
      ),
    ));
  }

  if ((scene?.videoName ?? '').isNotEmpty) {
    add(Icons.movie_outlined, scene!.videoName!, highlight: true);
  }
  if ((scene?.imageName ?? '').isNotEmpty) {
    add(Icons.image_outlined, scene!.imageName!, highlight: true);
  }
  if ((p.audioName ?? '').isNotEmpty) {
    add(Icons.graphic_eq, p.audioName!, highlight: true);
  }
  if ((scene?.narrationName ?? '').isNotEmpty) {
    add(Icons.record_voice_over_outlined, scene!.narrationName!,
        highlight: true);
  }
  add(Icons.subtitles_outlined, '${p.subtitles.length} ${t('tts.cues')}');
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(spacing: 6, runSpacing: 6, children: chips),
  );
}
