import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zero_recap/main.dart';
import 'package:zero_recap/models.dart';
import 'package:zero_recap/state.dart';

void main() {
  test('SRT parsing and serialization round-trip', () {
    const raw = '1\n00:00:00,500 --> 00:00:02,250\nFirst line\n\n2\n00:00:03,000 --> 00:00:05,000\nSecond line\nMore';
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

  test('project serialization keeps style and subtitles', () {
    final p = Project.demo();
    p.subtitles.add(Cue(start: 0, end: 2, text: 'Hello'));
    p.style = p.style.copyWith(titleSize: 72, titleColor: const Color(0xFFFF5C35));
    final restored = Project.fromJson(p.toJson());
    expect(restored.scenes.length, p.scenes.length);
    expect(restored.subtitles.length, 1);
    expect(restored.style.titleSize, 72);
    expect(restored.style.titleColor, const Color(0xFFFF5C35));
  });

  testWidgets('shell renders pages, editor live box and social dock', (tester) async {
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

    final before = ctrl.project.scenes.length;
    await tester.tap(find.byKey(const Key('dock-duplicate')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.project.scenes.length, before + 1);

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

    ctrl.setLang('my');
    await tester.pump(const Duration(milliseconds: 200));
    expect(ctrl.lang, 'my');
  });
}
