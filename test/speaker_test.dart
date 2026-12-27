import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zikray/platform/speaker.dart';

void main() {
  late List<String> calls;
  late List<String> languages;
  late bool voiceFinishes;

  setUp(() {
    calls = [];
    languages = ['en-US', 'ar-SA', 'ar-EG'];
    voiceFinishes = true;
  });

  void mockVoice(WidgetTester t) {
    const channel = MethodChannel('flutter_tts');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      final arguments = call.arguments;
      calls.add(
        call.method == 'setLanguage' ? 'setLanguage $arguments' : call.method,
      );
      if (call.method == 'getLanguages') return languages;
      if (call.method == 'speak' && !voiceFinishes) {
        await Future<void>.delayed(const Duration(days: 1));
      }
      return 1;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  }

  testWidgets('it speaks with the Egyptian voice when there is one', (t) async {
    // Arrange
    mockVoice(t);
    var done = false;

    // Act
    VoiceSpeaker(chime: false).say('سلام').then((_) => done = true);
    await t.pump(const Duration(seconds: 2));

    // Assert
    expect(calls, containsAllInOrder(['setLanguage ar-EG', 'speak']));
    expect(done, isTrue);
  });

  testWidgets('a voice that never finishes is given up on', (t) async {
    // Arrange
    mockVoice(t);
    voiceFinishes = false;
    var done = false;

    // Act
    VoiceSpeaker(chime: false).say('سلام').then((_) => done = true);
    await t.pump(const Duration(seconds: 2));
    final early = done;
    await t.pump(longestSpeech);
    await t.pump();

    // Assert
    expect(early, isFalse);
    expect(done, isTrue);
    expect(calls.last, 'stop');
    await t.pump(const Duration(days: 1));
  });

  testWidgets('without an Arabic voice nothing is read out', (t) async {
    // Arrange
    mockVoice(t);
    languages = ['en-US'];

    // Act
    VoiceSpeaker(chime: false).say('سلام');
    await t.pump(const Duration(seconds: 2));

    // Assert
    expect(calls, isNot(contains('speak')));
  });

  testWidgets('hushing before the voice starts keeps it silent', (t) async {
    // Arrange
    mockVoice(t);
    final speaker = VoiceSpeaker(chime: false);

    // Act
    speaker.say('سلام');
    await t.pump(const Duration(milliseconds: 500));
    speaker.stop();
    await t.pump(const Duration(seconds: 2));

    // Assert
    expect(calls, isNot(contains('speak')));
  });
}
