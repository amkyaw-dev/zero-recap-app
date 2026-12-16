part of 'editor_page.dart';

class _DockSpec {
  final String key;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool accent;
  final bool danger;
  const _DockSpec(
    this.key,
    this.icon,
    this.label,
    this.onTap, {
    this.accent = false,
    this.danger = false,
  });
}

Widget _editorDock(_EditorPageState st, AppController ctrl) {
  final t = ctrl.t;
  final scene = ctrl.project.selectedScene;
  final items = <_DockSpec>[
    _DockSpec('dock-movie', Icons.upload, t('editor.uploadMovie'),
        () => st._uploadMovie(ctrl)),
    _DockSpec('dock-image', Icons.image_outlined, t('editor.uploadImage'),
        () => st._uploadImage(ctrl)),
    _DockSpec('dock-audio', Icons.volume_up_outlined, t('editor.uploadAudio'),
        () => st._uploadAudio(ctrl)),
    _DockSpec('dock-subs', Icons.subtitles_outlined, t('editor.uploadSubs'),
        () => st._uploadSubtitles(ctrl)),
    _DockSpec('dock-split', Icons.content_cut, t('editor.split'), () {
      ctrl.splitScene();
      st._bindSceneController(ctrl.project.selectedScene);
      st.bump(() => st._globalT = 0);
      showAppToast(st.context, t('editor.splitDone'));
    }),
    _DockSpec('dock-duplicate', Icons.copy, t('common.duplicate'), () {
      ctrl.duplicateScene(scene?.id);
      st._bindSceneController(ctrl.project.selectedScene);
      st.bump();
      showAppToast(st.context, t('toast.sceneDuplicated'));
    }),
    _DockSpec('dock-delete', Icons.delete_outline, t('common.delete'), () {
      ctrl.deleteScene(scene?.id);
      st._bindSceneController(ctrl.project.selectedScene);
      st.bump(() => st._globalT = 0);
      showAppToast(st.context, t('toast.sceneRemoved'));
    }, danger: true),
    _DockSpec(
      'dock-generate',
      ctrl.speaking ? Icons.stop : Icons.graphic_eq,
      ctrl.speaking ? t('common.stop') : t('editor.generate'),
      ctrl.speaking ? ctrl.stopSpeaking : () => st._generateVoice(ctrl),
      accent: true,
    ),
  ];

  return Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.bg.withOpacity(0.35),
            AppColors.bg.withOpacity(0.96),
          ],
        ),
        border: const Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Center(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (final spec in items) _DockItem(spec: spec)],
            ),
          ),
        ),
      ),
    ),
  );
}

class _DockItem extends StatelessWidget {
  final _DockSpec spec;
  const _DockItem({required this.spec});

  @override
  Widget build(BuildContext context) {
    final iconColor = spec.accent
        ? AppColors.accentInk
        : (spec.danger ? const Color(0xFFFF8A70) : AppColors.text);
    final labelColor = spec.accent
        ? AppColors.accentHi
        : (spec.danger ? const Color(0xFFFFB4A1) : AppColors.textDim);
    return InkWell(
      key: Key(spec.key),
      onTap: spec.onTap,
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: 74,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: spec.accent ? AppColors.accent : const Color(0xFF171B22),
                  border: Border.all(
                    color: spec.accent ? Colors.transparent : AppColors.lineSoft,
                  ),
                  boxShadow: spec.accent
                      ? [
                          BoxShadow(
                            color: AppColors.accent.withOpacity(0.45),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          )
                        ]
                      : null,
                ),
                child: Icon(spec.icon, size: 19, color: iconColor),
              ),
              const SizedBox(height: 4),
              Text(
                spec.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                  color: labelColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
