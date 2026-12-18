import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zero_recap/services/nara_models.dart';
import 'package:zero_recap/services/nara_onnx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Nara SAR ONNX transcribes Burmese speech end to end', () async {
    if (!File('/tmp/nara_sar_ref/acoustic.onnx').existsSync()) {
      markTestSkipped('Nara SAR models not present');
      return;
    }
    const root = '/tmp/nara_sar_ref';
    final paths = NaraSarPaths(
      sarJson: '$root/sar.json',
      lm: '$root/language.lm',
      acoustic: '$root/acoustic.onnx',
    );
    final srt = await NaraOnnx.transcribePcm(
      pcmPath: '/tmp/nara_hf/long.pcm',
      paths: paths,
      lang: 'my',
    );
    expect(srt, isNotNull);
    // ignore: avoid_print
    print('SRT:\n$srt');
    final text = srt!
        .replaceAll(RegExp(r'^\d+\s*$', multiLine: true), '')
        .replaceAll(RegExp(r'\d{2}:\d{2}:\d{2},\d{3} --> \d{2}:\d{2}:\d{2},\d{3}'),
            '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    // ignore: avoid_print
    print('TEXT: $text');
    const expected =
        'မင်္ဂလာပါ ဒါက ရုပ်ရှင် သုံးသပ်ချက်စမ်းသပ်မှုပါ ဒီဇာတ်ကားကောင်းတယ် ကြည့်ရတာ ပြောစရာကောင်းတယ်';
    expect(text, expected);
  }, timeout: const Timeout(Duration(minutes: 15)));
}
