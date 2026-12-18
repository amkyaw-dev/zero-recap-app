import 'package:flutter_test/flutter_test.dart';
import 'package:zero_recap/services/nara_frontend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Nara frontend G2P matches the released Python pipeline', () async {
    await NaraFrontend.ensureLoaded();
    const cases = <(String, String)>[
      (
        'မင်္ဂလာပါ။ ဒါက ရုပ်ရှင် သုံးသပ်ချက် စမ်းသပ်မှုပါ။',
        'miɴ→ ɡə la→ pa→ . da→ ɡa↓ , jOʔ ʃiɴ→ , θOɴ↗ θaʔ ʧʰɛʔ , saɴ↗ θaʔ ʰmu↓ pa→ .'
      ),
      (
        '၂၀၂၆ ခုနှစ်မှာ ရုပ်ရှင် ၁၅ ကား ထွက်ရှိခဲ့ပါတယ်။',
        'ʰniʔ tʰWɴ↓ ʰniʔ sʰɛ↓ ʧʰWʔ , kʰu↓ ʰniʔ ʰma→ , jOʔ ʃiɴ→ , sʰɛ↓ ŋa↗ , ka↗ , tʰwɛʔ ʃi↓ ɡɛ↓ ba→ tɛ→ .'
      ),
      (
        'မြန်မာစကား၊ အင်္ဂလိပ်စကား ရောနှောပြီး ပြောဆိုနိုင်သည်။',
        'mjaɴ→ ma→ sə ɡa↗ , ʔiɴ→ ɡə lAʔ sə ɡa↗ , jɔ↗ ʰnɔ↗ pji↗ , pjɔ↗ sʰo→ nIɴ→ ðe→ .'
      ),
      (
        'သူက ဒီဇာတ်ကားကို အရမ်းကြိုက်တယ်။ ဒါပေမယ့် အဆုံးသတ်က မထင်မှတ်ပါ။',
        'θu→ ɡa↓ , di→ zaʔ ɡa↗ ɡo→ , ʔa↓ jaɴ↗ ʧIʔ dɛ→ . da→ be→ mɛ↓ , ʔa↓ sʰOɴ↗ θaʔ ka↓ , mə tʰiɴ→ ʰmaʔ pa→ .'
      ),
      (
        'မတင်စန်း နဲ့ မောင်မောင် တို့က ရုပ်ရှင်ထဲမှာ ပါဝင်သည်။',
        'mɛʔ tiɴ→ saɴ↗ , nɛ↓ , mWɴ→ mWɴ→ , to↓ ɡa↓ , jOʔ ʃiɴ→ tʰɛ↗ ʰma→ , pa→ wiɴ→ θe→ .'
      ),
      (
        'ငွေ ၁၂၃၄၅ ကျပ် ပေးရမယ်။',
        'ŋwe→ , tə θWɴ↗ ʰniʔ tʰWɴ↓ θOɴ↗ ja↓ le↗ sʰɛ↓ ŋa↗ , ʧaʔ , pe↗ ja↓ mɛ→ .'
      ),
    ];
    for (final (text, expected) in cases) {
      expect(NaraFrontend.prepare(text), expected, reason: text);
    }
    // Short sentences are re-packed into a single piece under the limit.
    expect(
      NaraFrontend.splitSpeech('တစ်ခု။ နှစ်ခု။ သုံးခု။'),
      ['တစ်ခု။ နှစ်ခု။ သုံးခု။'],
    );
    // A text beyond the limit is cut at Burmese sentence boundaries.
    final longText = List.generate(10, (i) => 'ဒါက စမ်းသပ် စာကြောင်း နံပါတ် $i ပါ။').join(' ');
    final pieces = NaraFrontend.splitSpeech(longText, limit: 60);
    expect(pieces.length, greaterThan(1));
    expect(pieces.every((p) => p.length <= 60), isTrue);
  }, timeout: const Timeout(Duration(seconds: 30)));
}