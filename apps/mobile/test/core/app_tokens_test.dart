import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/app/theme/app_tokens.dart';

void main() {
  test('tab lists stay nested in trending, health, music order', () {
    expect(AppAccents.tabLists, [
      AppAccents.trendingColors,
      AppAccents.healthColors,
      AppAccents.musicColors,
    ]);
    expect(AppAccents.trendingColors.length, 4);
    expect(AppAccents.healthColors.length, 4);
    expect(AppAccents.musicColors.length, 3);
  });

  test('forTabIndex cycles lists, keeping order within each list', () {
    // Lists cycle trending -> health -> music -> trending...
    expect(AppAccents.forTabIndex(0), AppAccents.trendingColors[0]);
    expect(AppAccents.forTabIndex(1), AppAccents.healthColors[0]);
    expect(AppAccents.forTabIndex(2), AppAccents.musicColors[0]);
    expect(AppAccents.forTabIndex(3), AppAccents.trendingColors[1]);
    expect(AppAccents.forTabIndex(4), AppAccents.healthColors[1]);
    expect(AppAccents.forTabIndex(5), AppAccents.musicColors[1]);
    expect(AppAccents.forTabIndex(6), AppAccents.trendingColors[2]);
    expect(AppAccents.forTabIndex(9), AppAccents.trendingColors[3]);
    // Wraps within its own list when that list is exhausted.
    expect(AppAccents.forTabIndex(11), AppAccents.musicColors[0]);
    expect(AppAccents.forTabIndex(12), AppAccents.trendingColors[0]);
  });
}
