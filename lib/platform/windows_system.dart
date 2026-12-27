import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

const _microphone =
    r'HKCU\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\microphone';
const _run = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';

/// Windows writes a zero stop time for as long as an app holds the microphone.
bool micInUse(String regOutput) => RegExp(
  r'LastUsedTimeStop\s+REG_QWORD\s+0x0\s*$',
  multiLine: true,
).hasMatch(regOutput);

bool _fullScreen() {
  final query = DynamicLibrary.open('shell32.dll')
      .lookupFunction<
        Int32 Function(Pointer<Int32>),
        int Function(Pointer<Int32>)
      >('SHQueryUserNotificationState');
  final state = calloc<Int32>();
  try {
    // 2 busy, 3 full screen game, 4 presentation.
    return query(state) == 0 && state.value >= 2 && state.value <= 4;
  } finally {
    calloc.free(state);
  }
}

Future<bool> computerIsBusy() async {
  if (_fullScreen()) return true;
  final reg = await Process.run('reg', [
    'query',
    _microphone,
    '/s',
    '/v',
    'LastUsedTimeStop',
  ]);
  return micInUse('${reg.stdout}');
}

Future<bool> startsWithWindows() async =>
    (await Process.run('reg', ['query', _run, '/v', 'Zikray'])).exitCode == 0;

Future<void> setStartsWithWindows(bool on) => Process.run(
  'reg',
  on
      ? [
          'add',
          _run,
          '/v',
          'Zikray',
          '/d',
          '"${Platform.resolvedExecutable}"',
          '/f',
        ]
      : ['delete', _run, '/v', 'Zikray', '/f'],
);
