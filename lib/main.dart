import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  // Settings box stores small JSON strings (weather cities, future user prefs).
  await Hive.openBox<String>('settings');
  runApp(const ProviderScope(child: InmanApp()));
}
