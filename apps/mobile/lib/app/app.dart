import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/auth/auth_providers.dart';
import '../core/auth/auth_session.dart';
import '../core/downloads/download_manager.dart';
import '../core/downloads/download_providers.dart';
import '../core/playback/playback_providers.dart';
import '../core/settings/settings_providers.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class PrayvotionApp extends ConsumerStatefulWidget {
  const PrayvotionApp({super.key});

  @override
  ConsumerState<PrayvotionApp> createState() => _PrayvotionAppState();
}

class _PrayvotionAppState extends ConsumerState<PrayvotionApp> {
  late final GoRouter _router;
  late final AuthSession _session;

  @override
  void initState() {
    super.initState();
    _session = ref.read(authSessionProvider);
    _router = createAppRouter(_session);
    _session.bootstrap();
    _applyStoredSettings();
  }

  Future<void> _applyStoredSettings() async {
    try {
      final settingsController = ref.read(appSettingsProvider);
      await settingsController.load();
      final settings = settingsController.settings;
      await ref
          .read(playbackControllerProvider)
          .setDataSaver(settings.dataSaver);
      ref.read(downloadManagerProvider).dataSaver = DataSaverPolicy(
        enabled: settings.dataSaver,
        wifiOnlyDownloads: settings.wifiOnlyDownloads,
        autoplay: settings.autoplay,
      );
    } catch (_) {
      // Settings are non-critical at launch; defaults apply.
    }
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Prayvotion',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}
