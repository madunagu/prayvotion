import 'package:prayvotion/core/api/api_client.dart';

/// In-memory [ApiClient] for widget/unit tests. Mimics the server contract:
/// timeline/playlists/likes/history require auth (401 when signed out),
/// catalogue/search/media/comments are public.
class FakeApiClient extends ApiClient {
  FakeApiClient({
    this.signedInUser,
    this.timelineItems = const [],
    this.catalogueData = const {},
    this.catalogueOneData = const {},
    this.mediaData = const {},
    this.playbackData = const {},
    this.playlistData,
    this.eventData,
    this.ministerProfileData,
    this.submissionData,
  });

  final Map<String, dynamic>? signedInUser;
  final List<dynamic> timelineItems;
  final Map<String, List<dynamic>> catalogueData;
  final Map<String, Map<String, dynamic>> catalogueOneData;
  final Map<String, Map<String, dynamic>> mediaData;
  final Map<String, Map<String, dynamic>?> playbackData;
  final Map<String, dynamic>? playlistData;
  final Map<String, dynamic>? eventData;
  final Map<String, dynamic>? ministerProfileData;
  final Map<String, dynamic>? submissionData;

  bool _signed = false;
  Map<String, dynamic>? lastUpdateSubmissionBody;
  String? lastCreatedPlaylistTitle;

  static const _defaultUser = {
    'id': '01TESTUSER000000000000001',
    'name': 'Dev User',
    'email': 'dev@example.com',
  };

  Map<String, dynamic> get _user => signedInUser ?? _defaultUser;

  @override
  String get baseUrl => 'fake://server';

  @override
  bool get hasToken => _signed;

  @override
  Future<bool> get isAuthenticated async => _signed;

  @override
  Future<void> loadToken() async {}

  @override
  Future<void> saveToken(String? token) async {
    _signed = token != null && token.isNotEmpty;
  }

  void _requireAuth() {
    if (!_signed) throw const ApiException('Unauthenticated.', 401);
  }

  @override
  Future<Map<String, dynamic>> login(String email, String password) async {
    await saveToken('fake-token');
    return {
      'data': {'token': 'fake-token', 'user': _user},
    };
  }

  @override
  Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) async {
    await saveToken('fake-token');
    return {
      'data': {'token': 'fake-token', 'user': _user},
    };
  }

  @override
  Future<Map<String, dynamic>> me() async {
    _requireAuth();
    return _user;
  }

  @override
  Future<void> logout() async => saveToken(null);

  @override
  Future<List<dynamic>> timeline({
    int page = 1,
    int limit = 30,
    String? category,
  }) async {
    _requireAuth();
    return timelineItems;
  }

  @override
  Future<List<dynamic>> catalogue(String type, {String? q}) async =>
      catalogueData[type] ?? const [];

  @override
  Future<Map<String, dynamic>> ministerProfile(String id) async {
    if (ministerProfileData != null) return ministerProfileData!;
    final entity = catalogueOneData['artists/$id'];
    if (entity == null) throw const ApiException('Not found.', 404);
    return {
      ...entity,
      'counts': {'media': 0, 'events_featured': 0, 'church_teams': 0},
      'media': const [],
      'events': const [],
      'organisations': const [],
      'following': false,
    };
  }

  @override
  Future<Map<String, dynamic>> catalogueOne(String type, String id) async {
    final value = catalogueOneData['$type/$id'];
    if (value == null) throw const ApiException('Not found.', 404);
    return value;
  }

  @override
  Future<List<dynamic>> search(String query, {String scope = 'all'}) async =>
      const [];

  @override
  Future<Map<String, dynamic>> media(String id) async =>
      mediaData[id] ??
      {
        'id': id,
        'title': 'Media $id',
        'media_type': 'audio',
        'is_public': true,
      };

  @override
  Future<Map<String, dynamic>?> playback(String id) async => playbackData[id];

  @override
  Future<Map<String, dynamic>> event(String id) async =>
      eventData ??
      catalogueOneData['events/$id'] ??
      {
        'id': id,
        'name': 'Test Event',
        'description': '',
        'attending': false,
        'attendee_count': 0,
        'attendees': const [],
      };

  @override
  Future<Map<String, dynamic>> eventAttendance(String id) async => {
    'attending': false,
    'attendee_count': 0,
  };

  @override
  Future<Map<String, dynamic>> joinEvent(
    String id, {
    String status = 'going',
  }) async => {'attending': true, 'attendee_count': 1};

  @override
  Future<Map<String, dynamic>> leaveEvent(String id) async => {
    'attending': false,
    'attendee_count': 0,
  };

  @override
  Future<List<dynamic>> attendingEvents() async => const [];

  @override
  Future<Map<String, dynamic>> toggleContentLike(
    String type,
    String id,
  ) async => {'liked': true, 'like_count': 1};

  @override
  Future<Map<String, dynamic>> recordContentView(
    String type,
    String id,
  ) async => {'view_count': 1};

  @override
  Future<Map<String, dynamic>?> transcriptWindow(
    String id, {
    int fromMs = 0,
    int toMs = 45000,
  }) async => null;

  @override
  Future<List<dynamic>> playlists() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<Map<String, dynamic>> playlist(String id) async {
    _requireAuth();
    return playlistData ??
        {
          'id': id,
          'title': 'Test Playlist',
          'description': '',
          'visibility': 'private',
          'items': const [],
        };
  }

  @override
  Future<Map<String, dynamic>> createPlaylist(String title) async {
    _requireAuth();
    lastCreatedPlaylistTitle = title;
    return {'id': 'playlist-new', 'title': title, 'items': const []};
  }

  @override
  Future<List<dynamic>> likes() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<List<dynamic>> follows() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<List<dynamic>> history() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<List<dynamic>> uploads() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<List<dynamic>> submissions() async {
    _requireAuth();
    return const [];
  }

  @override
  Future<Map<String, dynamic>> submission(String id) async {
    _requireAuth();
    return submissionData ?? {'id': id, 'editorial_status': 'draft'};
  }

  @override
  Future<Map<String, dynamic>> updateSubmission(
    String id,
    Map<String, dynamic> body,
  ) async {
    _requireAuth();
    lastUpdateSubmissionBody = body;
    return {
      ...(submissionData ?? {'id': id}),
      'editorial_status': 'ready_for_submission',
    };
  }

  @override
  Future<Map<String, dynamic>> submitSubmission(String id) async {
    _requireAuth();
    return {'id': id, 'editorial_status': 'pending_approval'};
  }

  @override
  Future<List<dynamic>> comments(
    String type,
    String id, {
    int page = 1,
  }) async => const [];

  @override
  Future<List<dynamic>> categories(String type, String id) async => const [];
}
