import 'package:flutter_test/flutter_test.dart';
import 'package:prayvotion/core/playback/playback_actions.dart';

void main() {
  group('artworkUrlOf (mini-player / Now Playing thumbnails)', () {
    test('direct media payload prefers thumbnail_url', () {
      expect(
        artworkUrlOf({
          'id': 'm1',
          'thumbnail_url': 'https://cdn/thumb.jpg',
          'preview_gif_url': 'https://cdn/preview.gif',
          'image_url': 'https://cdn/legacy.jpg',
        }),
        'https://cdn/thumb.jpg',
      );
    });

    test('preview GIF is used when no thumbnail exists (video sources)', () {
      expect(
        artworkUrlOf({
          'id': 'm2',
          'preview_gif_url': 'https://cdn/preview.gif',
          'image_url': 'https://cdn/legacy.jpg',
        }),
        'https://cdn/preview.gif',
      );
    });

    test('timeline payload reads nested data thumbnail', () {
      expect(
        artworkUrlOf({
          'id': 'm3',
          'image_url': 'https://cdn/timeline.jpg',
          'data': {
            'thumbnail_url': 'https://cdn/nested-thumb.jpg',
            'preview_gif_url': 'https://cdn/nested.gif',
          },
        }),
        'https://cdn/timeline.jpg',
      );
      // Top-level image_url (already thumbnail ?? gif server-side) wins
      // over nested duplicates; nested is only a fallback.
      expect(
        artworkUrlOf({
          'id': 'm3',
          'data': {'thumbnail_url': 'https://cdn/nested-thumb.jpg'},
        }),
        'https://cdn/nested-thumb.jpg',
      );
    });

    test('blank/null values are skipped; empty when nothing available', () {
      expect(
        artworkUrlOf({
          'id': 'm4',
          'thumbnail_url': '  ',
          'preview_gif_url': null,
          'image_url': '',
        }),
        '',
      );
      expect(artworkUrlOf({'id': 'm4'}), '');
    });

    test('playbackItemFrom carries thumbnail into artworkUrl', () {
      final item = playbackItemFrom({
        'id': 'm5',
        'title': 'Song',
        'thumbnail_url': 'https://cdn/thumb.jpg',
        'artists': [
          {'id': 'a1', 'name': 'Ada Minister', 'role_label': 'Lead Vocalist'},
        ],
      }, null);
      expect(item.artworkUrl, 'https://cdn/thumb.jpg');
      expect(item.artistNames, ['Ada Minister']);
    });
  });
}
