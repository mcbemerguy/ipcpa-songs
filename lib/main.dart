import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:marionette_flutter/marionette_flutter.dart';

import 'app/app_preferences.dart';
import 'app/songbook_app.dart';

Future<void> main() async {
  if (kDebugMode) {
    MarionetteBinding.ensureInitialized();
  } else {
    WidgetsFlutterBinding.ensureInitialized();
  }

  final preferences = await AppPreferences.load();
  runApp(SongbookApp(initialPreferences: preferences));
}
