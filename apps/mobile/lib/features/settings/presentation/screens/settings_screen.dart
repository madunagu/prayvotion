import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/playback/playback_providers.dart';
import '../../../../core/playback/unified_media_player.dart';
import '../../../../core/settings/app_settings.dart';
import '../../../../core/settings/settings_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  AppSettings get _settings => ref.read(appSettingsProvider).settings;

  Future<void> _update(AppSettings next) async {
    await ref.read(appSettingsProvider).update(next);
    await ref.read(playbackControllerProvider).setDataSaver(next.dataSaver);
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    ref.read(appSettingsProvider).load().then((_) {
      if (mounted) setState(() {});
      ref.read(playbackControllerProvider).setDataSaver(_settings.dataSaver);
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const ListTile(
            title: Text('Data saver'),
            subtitle: Text('Prefer audio, low bitrate; no video autoplay'),
          ),
          SwitchListTile(
            title: const Text('Data Saver'),
            value: settings.dataSaver,
            onChanged: (value) => _update(settings.copyWith(dataSaver: value)),
          ),
          SwitchListTile(
            title: const Text('Wi-Fi-only downloads'),
            value: settings.wifiOnlyDownloads,
            onChanged: (value) =>
                _update(settings.copyWith(wifiOnlyDownloads: value)),
          ),
          SwitchListTile(
            title: const Text('Autoplay'),
            value: settings.autoplay,
            onChanged: (value) => _update(settings.copyWith(autoplay: value)),
          ),
          SwitchListTile(
            title: const Text('Video previews on mobile data'),
            value: settings.videoPreviewsOnMobileData,
            onChanged: (value) =>
                _update(settings.copyWith(videoPreviewsOnMobileData: value)),
          ),
          const Divider(),
          ListTile(
            title: const Text('Download quality'),
            subtitle: Text(settings.downloadQuality.name),
            trailing: DropdownButton<QualityPreset>(
              value: settings.downloadQuality,
              items: QualityPreset.values
                  .map((q) => DropdownMenuItem(value: q, child: Text(q.name)))
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  _update(settings.copyWith(downloadQuality: value));
                }
              },
            ),
          ),
          const Divider(),
          const ListTile(
            title: Text('Accessibility'),
            subtitle: Text(
              'System text scaling, semantic labels and min touch targets are respected.',
            ),
          ),
        ],
      ),
    );
  }
}
