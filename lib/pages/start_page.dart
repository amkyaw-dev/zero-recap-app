import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui.dart';
import '../widgets/scene_painter.dart';

class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = AppScope.of(context);
    final t = ctrl.t;
    final isMy = ctrl.isMyanmar;
    final scene = ctrl.project.selectedScene ?? ctrl.project.scenes.first;
    final steps = [
      ['01', t('start.step1t'), t('start.step1d')],
      ['02', t('start.step2t'), t('start.step2d')],
      ['03', t('start.step3t'), t('start.step3d')],
    ];
    final features = [
      [t('start.f1t'), t('start.f1d')],
      [t('start.f2t'), t('start.f2d')],
      [t('start.f3t'), t('start.f3d')],
      [t('start.f4t'), t('start.f4d')],
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(width: 18, height: 1.5, color: AppColors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                      child: MonoLabel(t('start.eyebrow'),
                          color: AppColors.textDim)),
                ],
              ),
              const SizedBox(height: 12),
              RichText(
                text: TextSpan(
                  style: TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontFamilyFallback: const ['NotoSansMyanmar'],
                    fontSize: isMy ? 22 : 25,
                    height: isMy ? 1.4 : 1.18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                  children: [
                    TextSpan(text: t('start.title1')),
                    TextSpan(
                      text: t('start.title2'),
                      style: const TextStyle(color: AppColors.accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t('start.lede'),
                style: TextStyle(
                  fontSize: 13.5,
                  height: isMy ? 1.75 : 1.5,
                  color: AppColors.textDim,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton.icon(
                    key: const Key('start-open-editor'),
                    onPressed: () => ctrl.setTab(1),
                    icon: const Icon(Icons.movie_creation_outlined, size: 17),
                    label: Text(t('start.cta')),
                  ),
                  OutlinedButton.icon(
                    key: const Key('start-demo'),
                    onPressed: () {
                      ctrl.resetProject();
                      ctrl.setTab(1);
                      showAppToast(context, t('toast.demoLoaded'));
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(t('start.secondary')),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _HeroStage(scene: scene, ctrl: ctrl),
              const SizedBox(height: 20),
              Panel(
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MonoLabel(steps[i][0],
                              color: AppColors.accentHi, size: 11),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  steps[i][1],
                                  style: const TextStyle(
                                    fontFamily: 'Fraunces',
                                    fontFamilyFallback: ['NotoSansMyanmar'],
                                    fontSize: 17,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  steps[i][2],
                                  style: const TextStyle(
                                    color: AppColors.textDim,
                                    fontSize: 13,
                                    height: 1.55,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (i != steps.length - 1) ...[
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.25,
                children: [
                  for (final f in features)
                    Panel(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 26,
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            f[0],
                            style: const TextStyle(
                              fontFamily: 'Fraunces',
                              fontFamilyFallback: ['NotoSansMyanmar'],
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: Text(
                              f[1],
                              style: const TextStyle(
                                color: AppColors.textDim,
                                fontSize: 12,
                                height: 1.45,
                              ),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  t('start.footer'),
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(color: AppColors.textFaint, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStage extends StatefulWidget {
  final Scene scene;
  final AppController ctrl;
  const _HeroStage({required this.scene, required this.ctrl});

  @override
  State<_HeroStage> createState() => _HeroStageState();
}

class _HeroStageState extends State<_HeroStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: const Duration(seconds: 6))
          ..repeat();
    _loadImage();
  }

  Future<void> _loadImage() async {
    final img = await loadUiImage(widget.scene.imagePath);
    if (mounted) setState(() => _image = img);
  }

  @override
  void didUpdateWidget(covariant _HeroStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene.imagePath != widget.scene.imagePath) _loadImage();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final scene = widget.scene;
    return Panel(
      padding: const EdgeInsets.all(10),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final localT = _controller.value * scene.duration;
          return SceneStage(
            scene: scene,
            style: ctrl.style,
            imageStyle: ctrl.imageStyle,
            localT: localT,
            sceneIndex: 1,
            sceneCount: mathMax(1, ctrl.project.scenes.length),
            image: _image,
            aspectRatio: 16 / 9,
          );
        },
      ),
    );
  }
}

int mathMax(int a, int b) => a > b ? a : b;
