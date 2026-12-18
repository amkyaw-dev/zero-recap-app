import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zero_recap/services/nara_models.dart';
import 'package:zero_recap/services/nara_onnx.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Nara Mini v1 Shoon ONNX synthesizes Burmese speech', () async {
    if (!File('/tmp/nara_hf/onnx/shoon/encoder.onnx').existsSync()) {
      markTestSkipped('Nara Mini v1 models not present');
      return;
    }
    const root = '/tmp/nara_hf/onnx/shoon';
    final paths = NaraVoicePaths(
      identity: 'probe-shoon',
      encoder: '$root/encoder.onnx',
      decoder: '$root/decoder.onnx',
      voiceJson: '$root/voice.json',
    );
    final out = '/tmp/nara_hf/dart_shoon.wav';
    final text = 'မင်္ဂလာပါ။ ဒါက ရုပ်ရှင် သုံးသပ်ချက် စမ်းသပ်မှုပါ။';
    final wav = await NaraOnnx.synthesizeToWav(
      text: text,
      paths: paths,
      outputPath: out,
    );
    expect(wav, isNotNull);
    final bytes = await File(out).readAsBytes();
    final pcmBytes = ByteData.sublistView(bytes);
    expect(bytes.length, greaterThan(44));
    expect(pcmBytes.getUint32(24, Endian.little), 24000);
    final dataLen = pcmBytes.getUint32(40, Endian.little);
    final samples = dataLen ~/ 2;
    // ignore: avoid_print
    print('WAV dataLen=$dataLen samples=$samples');
    expect(samples, 84000); // matches the Python reference exactly
  }, timeout: const Timeout(Duration(minutes: 10)));
}
