// VS Code's Run and Debug links always select the current file. The standalone
// Dart VM follows the locally installed app. Flutter always runs the real UI.
import 'phone_console.dart'
    if (dart.library.ui) 'bootstrap.dart'
    if (dart.library.js_interop) 'bootstrap.dart'
    as entry;

Future<void> main() => entry.start();
