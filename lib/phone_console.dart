import 'dart:io';

// The pre-launch task installs the release-mode APK with the local device key.
// Read only Azkar's UID. A global Flutter tag includes unrelated launcher logs.
Future<void> start() async {
  if (!Platform.isWindows) {
    throw UnsupportedError('Use flutter run on this platform.');
  }
  final logs = await Process.start('powershell.exe', [
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    'scripts/android_phone.ps1',
    '-Action',
    'Console',
    '-OwnerId',
    pid.toString(),
  ], mode: ProcessStartMode.inheritStdio);
  exitCode = await logs.exitCode;
}
