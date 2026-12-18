import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero_recap/main.dart';
import 'package:zero_recap/models.dart';
import 'package:zero_recap/state.dart';

void main() {
  test('SRT parsing and serialization round-trip', () {
    const raw =
        '1\n00:00:00,500 --> 00:00:02,250\nFirst line\n\n2\n00:00:03,000 --> 00:00:05,000\nSecond line\nMore';
    final cues = parseSrt(raw);
    expect(cues.length, 2);
    expect(cues.first.start, closeTo(0.5, 0.001));
    expect(cues.first.end, closeTo(2.25, 0.001));
    expect(cues[1].text, 'Second line\nMore');
    final srt = cuesToSrt(cues);
    expect(srt.contains('00:00:00,500 --> 00:00:02,250'), isTrue);
    expect(srt.contains('00:00:03,000 --> 00:00:05,000'), isTrue);
  });

  test('plain text parsing builds timed cues', () {
    final cues = parseSubtitleText('One line\nAnother line');
    expect(cues.length, 2);
    expect(cues.first.start, 0);
    expect(cues.last.start, greaterThan(cues.first.end));
  });

  test('VTT timestamps parse through the same parser', () {
    const vtt = 'WEBVTT\n\n00:00.000 --> 00:02.000\nHello VTT';
    final cues = parseSubtitleText(vtt);
    expect(cues.length, 1);
    expect(cues.first.start, 0);
    expect(cues.first.end, closeTo(2.0, 0.01));
  });

  test('auto scene builds 12 scenes for 2 minutes', () {
    final scenes = autoScenes(2);
    expect(scenes.length, 12);
    expect(scenes.fold<double>(0, (a, s) => a + s.duration), 120);
    expect(kFonts.length, 7);
    expect(kTransitions.length, 8);
  });

  test('scene media fields survive serialization and drive the visual', () {
    var s = Scene(
      id: 's1',
      title: 'T',
      caption: 'C',
      duration: 6,
      transition: 'fade',
      look: 'Ember',
    );
    expect(s.visualPath, isNull);
    s = s.copyWith(
      videoPath: '/v.mp4',
      videoName: 'v.mp4',
      videoFramePath: '/frame.jpg',
    );
    expect(s.visualPath, '/frame.jpg');
    s = s.copyWith(imagePath: '/img.png', imageName: 'img.png');
    expect(s.visualPath, '/img.png');
    final restored = Scene.fromJson(s.toJson());
    expect(restored.videoPath, '/v.mp4');
    expect(restored.videoFramePath, '/frame.jpg');
    expect(restored.imagePath, '/img.png');
  });

  test('imported clip sets live-box frame, duration and render still', () {
    final ctrl = AppController(persist: false);
    ctrl.addScene();
    final id = ctrl.project.scenes.first.id;
    ctrl.updateScene(
        id, (s) => s.copyWith(imagePath: '/old.png', imageName: 'old.png'));
    ctrl.setSceneVideo(
      id,
      '/movie.mp4',
      'movie.mp4',
      framePath: '/frame.jpg',
      durationSec: 12,
    );
    final s = ctrl.project.scenes.first;
    expect(s.videoPath, '/movie.mp4');
    expect(s.videoFramePath, '/frame.jpg');
    expect(s.imageName, isNull);
    expect(s.duration, 12);
    expect(s.visualPath, '/frame.jpg');
    final args = ctrl.buildRenderArgs();
    final sceneArg = (args['scenes'] as List).first as Map<String, dynamic>;
    expect(sceneArg['image'], '/frame.jpg');
  });

  test('Nara sar writes scenes in the background', () async {
    final ctrl = AppController(persist: false);
    final future = ctrl.runSceneScriptJob(2);
    expect(ctrl.activeJob?.kind, 'scene');
    await future;
    expect(ctrl.jobs.first.kind, 'scene');
    expect(ctrl.jobs.first.status, 'done');
    expect(ctrl.activeJob, isNull);
    expect(ctrl.project.scenes.length, 12);
    expect(ctrl.project.autoScene, '2');
  });

  test('project starts empty (no demo content) and resets empty', () {
    final ctrl = AppController(persist: false);
    expect(ctrl.project.scenes, isEmpty);
    ctrl.setLang('my');
    ctrl.resetProject();
    expect(ctrl.project.scenes, isEmpty);
    ctrl.addScene();
    expect(ctrl.project.scenes.length, 1);
    ctrl.resetProject();
    expect(ctrl.project.scenes, isEmpty);
    expect(Project.fromJson(null).scenes, isEmpty);
  });

  test('scenes on/off skips disabled scenes in playback and render', () {
    final ctrl = AppController(persist: false);
    ctrl.addScene();
    ctrl.addScene();
    final scenes = ctrl.project.scenes;
    expect(ctrl.project.activeScenes.length, 2);
    ctrl.setSceneEnabled(scenes.first.id, false);
    expect(ctrl.project.activeScenes.length, 1);
    expect(ctrl.project.totalDuration, scenes[1].duration);
    expect(ctrl.project.activeSceneIndexAt(0), 1);
    final args = ctrl.buildRenderArgs();
    expect((args['scenes'] as List).length, 1);
    ctrl.setSceneEnabled(scenes[1].id, false);
    expect(ctrl.project.activeScenes, isEmpty);
    expect(ctrl.buildRenderArgs()['scenes'], isEmpty);
  });

  test('HTML card parser turns HTML and CSS into render config', () {
    final card = parseHtmlCard(
      '<div class="tag">HELLO</div><h1>Title</h1><p>Body text</p>',
      'body { color: #f4ecdd; background: linear-gradient(#050608, #2c1747); }'
          ' h1 { font-size: 6vw; color: #ff7a57; }',
    );
    expect(card.title, 'Title');
    expect(card.body, 'Body text');
    expect(card.tag, 'HELLO');
    expect(card.titleVw, closeTo(6.0, 0.01));
    expect(card.titleColor, 0xFFFF7A57);
    expect(card.toJson()['title'], 'Title');
  });

  test('Nara models run separately from Gemini', () async {
    final tmp = File(
      '${Directory.systemTemp.path}/zero-recap-test-${DateTime.now().microsecondsSinceEpoch}.mp4',
    );
    await tmp.writeAsBytes([0, 1, 2, 3]);
    final ctrl = AppController(persist: false);
    ctrl.addScene();
    final id = ctrl.project.scenes.first.id;
    ctrl.updateScene(id, (s) => s.copyWith(videoPath: tmp.path));
    ctrl.data.geminiKey = 'test-key';
    expect(ctrl.validateTranscribe(), 'need-model');
    expect(await ctrl.runTranscribeJob(), 'need-model');
    expect(ctrl.project.subtitles, isEmpty);

    ctrl.setTtsSrt('1\n00:00:00,000 --> 00:00:02,000\nHello world');
    expect(await ctrl.generateTtsAudio(), 'need-model');
    expect(ctrl.ttsAudioPath, isNull);
    await tmp.delete();
  });

  test('project serialization keeps style and subtitles', () {
    final p = Project.empty();
    p.scenes.addAll(autoScenes(1));
    p.selectedId = p.scenes.first.id;
    p.subtitles.add(Cue(start: 0, end: 2, text: 'Hello'));
    p.style =
        p.style.copyWith(titleSize: 72, titleColor: const Color(0xFFFF5C35));
    final restored = Project.fromJson(p.toJson());
    expect(restored.scenes.length, p.scenes.length);
    expect(restored.subtitles.length, 1);
    expect(restored.style.titleSize, 72);
    expect(restored.style.titleColor, const Color(0xFFFF5C35));
  });

  testWidgets('shell renders pages, editor live box and social dock',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ctrl = AppController(persist: false);
    await ctrl.init();
    await tester.pumpWidget(ZeroRecapApp(controller: ctrl));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Zero Recap'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav-editor')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.tab, 1);
    expect(find.byKey(const Key('live-box')), findsOneWidget);
    expect(find.byKey(const Key('dock-movie')), findsOneWidget);
    expect(find.byKey(const Key('dock-image')), findsOneWidget);
    expect(find.byKey(const Key('dock-subs')), findsOneWidget);
    expect(find.byKey(const Key('dock-generate')), findsOneWidget);
    expect(find.byKey(const Key('livebox-models-btn')), findsOneWidget);

    // Scenes + timeline live inside a collapsed dropdown on the Studio page.
    expect(find.byKey(const Key('scenes-dropdown')), findsOneWidget);
    expect(find.byKey(const Key('scene-tile-0')), findsNothing);
    await tester.tap(find.byKey(const Key('add-scene-btn')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.project.scenes.length, 1);
    await tester.tap(find.byKey(const Key('dropdown-header')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('scene-tile-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('scene-toggle-0')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.project.scenes.first.enabled, isFalse);
    await tester.tap(find.byKey(const Key('scene-toggle-0')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.project.scenes.first.enabled, isTrue);

    final before = ctrl.project.scenes.length;
    await tester.tap(find.byKey(const Key('dock-duplicate')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.project.scenes.length, before + 1);

    ctrl.setSceneImage(
        ctrl.project.selectedScene!.id, '/tmp/pic.png', 'pic.png');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('pic.png'), findsOneWidget);

    // The live box stays pinned at the top while the panels below scroll.
    final boxTop = tester.getTopLeft(find.byKey(const Key('live-box'))).dy;
    await tester.drag(
        find.byKey(const Key('scenes-dropdown')), const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('live-box')), findsOneWidget);
    expect(tester.getTopLeft(find.byKey(const Key('live-box'))).dy, boxTop);

    final jobFuture = ctrl.runSceneScriptJob(1);
    await tester.pump();
    expect(find.byKey(const Key('bg-job-strip')), findsOneWidget);
    await jobFuture;
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.jobs.first.status, 'done');

    await tester.ensureVisible(find.byKey(const Key('nav-tts')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('nav-tts')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.tab, 3);
    expect(find.byKey(const Key('tts-srt-input')), findsOneWidget);
    expect(find.byKey(const Key('tts-srt-live')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('nav-settings')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byKey(const Key('nav-settings')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.tab, 4);
    expect(find.byKey(const Key('gemini-key-field')), findsOneWidget);
    // Nara ONNX voices are listed and downloadable.
    expect(find.textContaining('Shoon'), findsWidgets);
    expect(find.textContaining('Thazin'), findsWidgets);
    expect(find.textContaining('Ko Banyar'), findsWidgets);
    expect(find.textContaining('Htet Myat'), findsWidgets);
    expect(find.textContaining('Nara sar'), findsWidgets);
    expect(find.byKey(const Key('model-download-nara_sar')),
        findsOneWidget);

    ctrl.setLang('my');
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.lang, 'my');
  });
}
