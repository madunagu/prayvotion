import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../downloads/download_manager.dart';
import '../playback/unified_media_player.dart';

/// Non-sensitive preferences only (plan §3: never auth secrets here).
@immutable
class AppSettings {
  final bool dataSaver;
  final bool wifiOnlyDownloads;
  final bool autoplay;
  final bool videoPreviewsOnMobileData;
  final QualityPreset downloadQuality;

  const AppSettings({
    this.dataSaver = false,
    this.wifiOnlyDownloads = false,
    this.autoplay = true,
    this.videoPreviewsOnMobileData = false,
    this.downloadQuality = QualityPreset.standard,
  });

  AppSettings copyWith({
    bool? dataSaver,
    bool? wifiOnlyDownloads,
    bool? autoplay,
    bool? videoPreviewsOnMobileData,
    QualityPreset? downloadQuality,
  }) => AppSettings(
    dataSaver: dataSaver ?? this.dataSaver,
    wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
    autoplay: autoplay ?? this.autoplay,
    videoPreviewsOnMobileData:
        videoPreviewsOnMobileData ?? this.videoPreviewsOnMobileData,
    downloadQuality: downloadQuality ?? this.downloadQuality,
  );

  DataSaverPolicy toDataSaverPolicy() => DataSaverPolicy(
    enabled: dataSaver,
    wifiOnlyDownloads: wifiOnlyDownloads,
    autoplay: autoplay,
  );

  Map<String, Object?> toMap() => {
    'data_saver': dataSaver,
    'wifi_only': wifiOnlyDownloads,
    'autoplay': autoplay,
    'video_previews_mobile': videoPreviewsOnMobileData,
    'download_quality': downloadQuality.name,
  };

  static AppSettings fromMap(Map<String, Object?> map) => AppSettings(
    dataSaver: map['data_saver'] as bool? ?? false,
    wifiOnlyDownloads: map['wifi_only'] as bool? ?? false,
    autoplay: map['autoplay'] as bool? ?? true,
    videoPreviewsOnMobileData: map['video_previews_mobile'] as bool? ?? false,
    downloadQuality: QualityPreset.values.firstWhere(
      (q) => q.name == map['download_quality'],
      orElse: () => QualityPreset.standard,
    ),
  );
}

/// Loads/saves settings and applies them to the global controllers.
class AppSettingsController {
  static const _key = 'prayvotion_settings';

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;
  final ValueNotifier<AppSettings> notifier = ValueNotifier(
    const AppSettings(),
  );

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      _settings = AppSettings.fromMap(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
      notifier.value = _settings;
    }
  }

  Future<void> update(AppSettings next) async {
    _settings = next;
    notifier.value = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(next.toMap()));
  }

  void dispose() => notifier.dispose();
}
