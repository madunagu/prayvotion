import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_settings.dart';

final appSettingsProvider = Provider<AppSettingsController>((ref) {
  final controller = AppSettingsController();
  ref.onDispose(controller.dispose);
  return controller;
});
