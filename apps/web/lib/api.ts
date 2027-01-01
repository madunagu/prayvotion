// Thin typed client for the Laravel `/api/v1` contract. Token kept in memory +
// localStorage on the web; no secrets are committed. No client-side authorization
// trust — the server re-checks everything.

import type {
  ApiUser,
  CatalogueEntity,
  Category,
  Comment,
  EngagementSummary,
  EventDetail,
  MinisterProfile,
  EventItem,
  ReactionSummary,
  FeedItem,
  DevotionalDetail,
  Media,
  PostDetail,
  PlaybackDescriptor,
  Playlist,
  TimelineItem,
  SearchResult,
} from './types';

const API_BASE = process.env.NEXT_PUBLIC_API_BASE_URL ?? 'http://127.0.0.1:8000/api/v1';

export class ApiError extends Error {
  constructor(
    message: string,
    public readonly status: number,
  ) {
    super(message);
    this.name = 'ApiError';
  }
}

function getToken(): string | null {
  if (typeof window === 'undefined') return null;
  return window.localStorage.getItem('prayvotion_token');
}

export function setToken(token: string | null): void {
  if (typeof window === 'undefined') return;
  if (token) window.localStorage.setItem('prayvotion_token', token);
  else window.localStorage.removeItem('prayvotion_token');
}

async function request<T>(path: string, init: RequestInit = {}): Promise<T> {
  const token = getToken();
  const headers = new Headers(init.headers);
  headers.set('Accept', 'application/json');
  if (init.body) headers.set('Content-Type', 'application/json');
  if (token) headers.set('Authorization', `Bearer ${token}`);

  let response: Response;
  try {
    response = await fetch(`${API_BASE}${path}`, { ...init, headers });
  } catch {
    throw new ApiError('Network error. Check your connection.', 0);
  }

  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new ApiError(body.message ?? `Request failed (${response.status}).`, response.status);
  }
  if (response.status === 204) return undefined as T;
  return (await response.json()) as T;
}

export const api = {
  // auth
  me: () => request<{ data: ApiUser }>('/me').then((r) => r.data),
  login: (email: string, password: string) =>
    request<{ data: { token: string; user: ApiUser } }>('/auth/login', {
      method: 'POST',
      body: JSON.stringify({ email, password }),
    }).then((r) => r.data),
  register: (name: string, email: string, password: string, password_confirmation: string) =>
    request<{ data: { token: string; user: ApiUser } }>('/auth/register', {
      method: 'POST',
      body: JSON.stringify({ name, email, password, password_confirmation }),
    }).then((r) => r.data),
  logout: () => request<{ message: string }>('/auth/logout', { method: 'POST' }),

  // discovery + search
  timeline: (page = 1, limit = 30, category?: string) =>
    request<{ data: TimelineItem[] }>(
      `/timeline?page=${page}&limit=${limit}${category ? `&category=${encodeURIComponent(category)}` : ''}`,
    ).then((r) => r.data),
  post: (id: string) => request<{ data: PostDetail }>(`/posts/${id}`).then((r) => r.data),
  devotional: (id: string) => request<{ data: DevotionalDetail }>(`/devotionals/${id}`).then((r) => r.data),
  home: (page = 1, limit = 20) =>
    request<{ data: FeedItem[] }>(`/home?page=${page}&limit=${limit}`).then((r) => r.data),
  search: (q: string, scope: 'all' | 'media' | 'lyrics' = 'all', limit = 20) =>
    request<{ data: SearchResult[] }>(`/search?q=${encodeURIComponent(q)}&scope=${scope}&limit=${limit}`).then((r) => r.data),

  // media + playback
  media: (id: string) => request<{ data: Media }>(`/media/${id}`).then((r) => r.data),
  playback: (id: string) => request<{ data: PlaybackDescriptor }>(`/media/${id}/playback`).then((r) => r.data),
  transcript: (id: string, fromMs = 0, toMs = 30000) =>
    request<{ data: unknown }>(`/media/${id}/transcript?from_ms=${fromMs}&to_ms=${toMs}`).then((r) => r.data),

  // categories
  allCategories: () => request<{ data: Category[] }>('/categories').then((r) => r.data),
  categories: (type: string, id: string) =>
    request<{ data: Category[] }>(`/categories?type=${type}&id=${id}`).then((r) => r.data),
  events: (category?: string) =>
    request<{ data: EventItem[] }>(`/events${category ? `?category=${encodeURIComponent(category)}` : ''}`).then((r) => r.data),
  event: (id: string) => request<{ data: EventDetail }>(`/events/${id}`).then((r) => r.data),
  joinEvent: (id: string) =>
    request<{ data: { attending: boolean; attendee_count: number } }>(`/events/${id}/attendance`, { method: 'POST', body: JSON.stringify({ status: 'going' }) }).then((r) => r.data),
  leaveEvent: (id: string) =>
    request<{ data: { attending: boolean; attendee_count: number } }>(`/events/${id}/attendance`, { method: 'DELETE' }).then((r) => r.data),
  comments: (type: string, id: string) =>
    request<{ data: Comment[] }>(`/comments?type=${type}&id=${id}`).then((r) => r.data),
  addComment: (type: string, id: string, body: string) =>
    request<{ data: Comment }>('/comments', { method: 'POST', body: JSON.stringify({ type, id, body }) }).then((r) => r.data),
  setReaction: (commentId: string, reaction: string) =>
    request<{ data: ReactionSummary }>(`/comments/${commentId}/reactions`, { method: 'POST', body: JSON.stringify({ reaction }) }).then((r) => r.data),

  // catalogue
  ministerProfile: (id: string) =>
    request<{ data: MinisterProfile }>(`/catalogue/artists/${id}/profile`).then((r) => r.data),
  catalogue: (type: string, q?: string) =>
    request<{ data: CatalogueEntity[] }>(`/catalogue/${type}${q ? `?q=${encodeURIComponent(q)}` : ''}`).then((r) => r.data),

  // engagement (unified likes/view counts for media, events, posts, devotionals)
  toggleContentLike: (type: string, id: string) =>
    request<{ data: EngagementSummary }>(`/engagement/${type}/${id}/like`, {
      method: 'POST',
      body: JSON.stringify({}),
    }).then((r) => r.data),
  recordContentView: (type: string, id: string) =>
    request<{ data: EngagementSummary }>(`/engagement/${type}/${id}/view`, {
      method: 'POST',
      body: JSON.stringify({}),
    }).then((r) => r.data),

  // library
  playlists: () => request<{ data: Playlist[] }>('/playlists').then((r) => r.data),
  playlist: (id: string) => request<{ data: Playlist }>(`/playlists/${id}`).then((r) => r.data),
  createPlaylist: (title: string) =>
    request<{ data: Playlist }>('/playlists', {
      method: 'POST',
      body: JSON.stringify({ title }),
    }).then((r) => r.data),
  addPlaylistItem: (id: string, mediaId: string) =>
    request<{ data: Playlist }>(`/playlists/${id}/items`, {
      method: 'POST',
      body: JSON.stringify({ media_id: mediaId }),
    }).then((r) => r.data),
  reorderPlaylist: (id: string, itemIds: string[]) =>
    request<{ data: Playlist }>(`/playlists/${id}/reorder`, {
      method: 'POST',
      body: JSON.stringify({ item_ids: itemIds }),
    }).then((r) => r.data),
  likes: () => request<{ data: Media[] }>('/library/likes').then((r) => r.data),
  like: (mediaId: string) =>
    request('/library/likes', {
      method: 'POST',
      body: JSON.stringify({ media_id: mediaId }),
    }),
  unlike: (mediaId: string) => request(`/library/likes/${mediaId}`, { method: 'DELETE' }),
  follows: () => request<{ data: Array<{ followable_type: string; followable_id: string }> }>('/library/follows').then((r) => r.data),
  follow: (type: string, entityId: string) =>
    request('/library/follows', {
      method: 'POST',
      body: JSON.stringify({ type, entity_id: entityId }),
    }),
  unfollow: (type: string, entityId: string) =>
    request(`/library/follows/${type}/${entityId}`, { method: 'DELETE' }),
  history: () => request<{ data: { data?: Array<Record<string, unknown>> } | Array<Record<string, unknown>> }>('/library/history').then((r) => {
    const d = r.data;
    if (Array.isArray(d)) return d;
    return d?.data ?? [];
  }),
  clearHistory: () => request('/library/history', { method: 'DELETE' }),

  // uploads + submissions
  uploads: () => request<{ data: Array<Record<string, unknown>> }>('/uploads').then((r) => r.data),
  createUpload: (input: {
    idempotency_key: string;
    type: string;
    original_filename: string;
    mime: string;
    size: number;
  }) =>
    request<{ data: Record<string, unknown> }>('/uploads', {
      method: 'POST',
      body: JSON.stringify(input),
    }).then((r) => r.data),
  submissions: () => request<{ data: Array<Record<string, unknown>> }>('/submissions').then((r) => r.data),
  submitSubmission: (id: string) =>
    request<{ data: Record<string, unknown> }>(`/submissions/${id}/submit`, { method: 'POST' }).then((r) => r.data),
  signUpload: (id: string, fromPart = 1, count = 1) =>
    request<{ data: { part_urls: Array<{ part_number: number; url: string }>; expires_in: number } }>(`/uploads/${id}/sign`, {
      method: 'POST',
      body: JSON.stringify({ from_part: fromPart, count }),
    }),
  completeUpload: (id: string, parts: Array<{ part_number: number; etag: string }>) =>
    request<{ data: Record<string, unknown> }>(`/uploads/${id}/complete`, { method: 'POST', body: JSON.stringify({ parts }) }).then((r) => r.data),
  processUpload: (id: string) =>
    request<{ data: Record<string, unknown> }>(`/uploads/${id}/process`, { method: 'POST' }).then((r) => r.data),

  // admin
  adminReviews: (page = 1) =>
    request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> }; meta?: Record<string, unknown> }>(`/admin/reviews?page=${page}`).then((r) => {
      const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
      return { data: Array.isArray(d) ? d : (d.data ?? []), meta: r.meta };
    }),
  adminReview: (id: string) =>
    request<{ data: { submission: Record<string, unknown>; technical?: Record<string, unknown>; uploader?: Record<string, unknown>; previous_reviews?: Array<Record<string, unknown>> } }>(`/admin/reviews/${id}`).then((r) => r.data),
  approveReview: (id: string) =>
    request<{ data: Record<string, unknown> }>(`/admin/reviews/${id}/approve`, { method: 'POST' }).then((r) => r.data),
  rejectReview: (id: string, reason: string) =>
    request<{ data: Record<string, unknown> }>(`/admin/reviews/${id}/reject`, { method: 'POST', body: JSON.stringify({ reason }) }).then((r) => r.data),
  requestRevision: (id: string, reason: string) =>
    request<{ data: Record<string, unknown> }>(`/admin/reviews/${id}/request-revision`, { method: 'POST', body: JSON.stringify({ reason }) }).then((r) => r.data),
  adminAuditLogs: () => request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> } }>('/admin/audit-logs').then((r) => {
    const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
    return Array.isArray(d) ? d : (d.data ?? []);
  }),
  adminDashboard: (range: 'day'|'week'|'month'|'year' = 'week') => request<{ data: Record<string, unknown> }>(`/admin/dashboard?range=${range}`).then((r) => r.data),
  adminReports: () => request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> } }>('/admin/reports').then((r) => {
    const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
    return Array.isArray(d) ? d : (d.data ?? []);
  }),
  adminUsers: () => request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> } }>('/admin/users').then((r) => {
    const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
    return Array.isArray(d) ? d : (d.data ?? []);
  }),
  adminUsersPaged: (page = 1, perPage = 20) =>
    request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> }; meta?: Record<string, unknown> }>(`/admin/users?page=${page}&per_page=${perPage}`).then((r) => {
      const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
      const items = Array.isArray(d) ? d : (d.data ?? []);
      const meta = (r as unknown as { meta?: Record<string, unknown> }).meta ?? {};
      return { items, meta };
    }),
  adminContent: (kind: 'posts'|'devotionals'|'tracks'|'events'|'playlists'|'artists'|'categories'|'comments'|'organisations') =>
    request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> } }>(`/admin/content/${kind}`).then((r) => {
      const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
      return Array.isArray(d) ? d : (d.data ?? []);
    }),
  adminContentPaged: (kind: 'posts'|'devotionals'|'tracks'|'events'|'playlists'|'artists'|'categories'|'comments'|'organisations', page = 1, perPage = 20) =>
    request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> }; meta?: Record<string, unknown> }>(`/admin/content/${kind}?page=${page}&per_page=${perPage}`).then((r) => {
      const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
      const items = Array.isArray(d) ? d : (d.data ?? []);
      const meta = (r as unknown as { meta?: Record<string, unknown> }).meta ?? (typeof d === 'object' && !Array.isArray(d) ? (d as Record<string, unknown>) : {});
      return { items, meta };
    }),
  adminProcessingHealth: () => request<{ data: Record<string, unknown> }>('/admin/processing/health').then((r) => r.data),
  adminFailedProcessing: () => request<{ data: Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> } }>('/admin/processing/failed').then((r) => {
    const d = r.data as Array<Record<string, unknown>> | { data?: Array<Record<string, unknown>> };
    return Array.isArray(d) ? d : (d.data ?? []);
  }),
  adminCreateOrganisation: (data: { name: string; description?: string }) => request<{ data: Record<string, unknown> }>('/admin/content/organisations', { method: 'POST', body: JSON.stringify(data) }).then(r => r.data),
  adminUpdateOrganisation: (id: string, data: { name?: string; description?: string }) => request<{ data: Record<string, unknown> }>(`/admin/content/organisations/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),
  adminDeleteOrganisation: (id: string) => request<{ message: string }>(`/admin/content/organisations/${id}`, { method: 'DELETE' }),
  adminUpdateTrack: (id: string, data: { title?: string; description?: string }) => request<{ data: Record<string, unknown> }>(`/admin/content/tracks/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),
  adminDeleteTrack: (id: string) => request<{ message: string }>(`/admin/content/tracks/${id}`, { method: 'DELETE' }),
  adminGetTrack: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/tracks/${id}`).then(r => r.data),
  adminUpdateTrackFull: (id: string, data: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/tracks/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),

  adminGetEvent: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/events/${id}`).then(r => r.data),
  adminCreateEvent: (data: Record<string, unknown>) => request<{ data: Record<string, unknown> }>('/admin/content/events', { method: 'POST', body: JSON.stringify(data) }).then(r => r.data),
  adminUpdateEvent: (id: string, data: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/events/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),
  adminDeleteEvent: (id: string) => request<{ message: string }>(`/admin/content/events/${id}`, { method: 'DELETE' }),
  adminDevotional: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/devotionals/${id}`).then(r=>r.data),
  adminCreateDevotional: (body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>('/admin/content/devotionals', { method:'POST', body: JSON.stringify(body) }).then(r=>r.data),
  adminUpdateDevotional: (id: string, body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/devotionals/${id}`, { method:'PUT', body: JSON.stringify(body) }).then(r=>r.data),
  adminDeleteDevotional: (id: string) => request<{ message: string }>(`/admin/content/devotionals/${id}`, { method:'DELETE' }),
  adminPlaylist: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/playlists/${id}`).then(r=>r.data),
  adminCreatePlaylist: (body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>('/admin/content/playlists', { method:'POST', body: JSON.stringify(body) }).then(r=>r.data),
  adminUpdatePlaylist: (id: string, body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/playlists/${id}`, { method:'PUT', body: JSON.stringify(body) }).then(r=>r.data),
  adminDeletePlaylist: (id: string) => request<{ message: string }>(`/admin/content/playlists/${id}`, { method:'DELETE' }),
  adminArtist: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/artists/${id}`).then(r=>r.data),
  adminCreateArtist: (body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>('/admin/content/artists', { method:'POST', body: JSON.stringify(body) }).then(r=>r.data),
  adminUpdateArtist: (id: string, body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/artists/${id}`, { method:'PUT', body: JSON.stringify(body) }).then(r=>r.data),
  adminDeleteArtist: (id: string) => request<{ message: string }>(`/admin/content/artists/${id}`, { method:'DELETE' }),
  adminUpdateComment: (id: string, body: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/comments/${id}`, { method:'PUT', body: JSON.stringify(body) }).then(r=>r.data),
  adminDeleteComment: (id: string) => request<{ message: string }>(`/admin/content/comments/${id}`, { method:'DELETE' }),
  adminUploadImage: async (file: File) => {
    const token = getToken();
    const form = new FormData();
    form.append('file', file);
    const res = await fetch(`${API_BASE}/admin/content/images/upload`, { method:'POST', headers: { ...(token ? { Authorization: `Bearer ${token}` } : {}), Accept: 'application/json' }, body: form });
    const body = await res.json().catch(() => ({}));
    if (!res.ok) throw new ApiError((body as {message?:string})?.message ?? 'Upload failed', res.status);
    return ((body as {data?:{url:string;path:string}}).data ?? body) as { url: string; path: string };
  },

  adminGetPost: (id: string) => request<{ data: Record<string, unknown> }>(`/admin/content/posts/${id}`).then(r => r.data),
  adminCreatePost: (data: Record<string, unknown>) => request<{ data: Record<string, unknown> }>('/admin/content/posts', { method: 'POST', body: JSON.stringify(data) }).then(r => r.data),
  adminUpdatePost: (id: string, data: Record<string, unknown>) => request<{ data: Record<string, unknown> }>(`/admin/content/posts/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),
  adminDeletePost: (id: string) => request<{ message: string }>(`/admin/content/posts/${id}`, { method: 'DELETE' }),

  adminUpdateUser: (id: string, data: { name?: string; email?: string }) => request<{ data: Record<string, unknown> }>(`/admin/users/${id}`, { method: 'PUT', body: JSON.stringify(data) }).then(r => r.data),
  adminDeactivateUser: (id: string) => request(`/admin/users/${id}/deactivate`, { method: 'POST' }),
  adminReactivateUser: (id: string) => request(`/admin/users/${id}/reactivate`, { method: 'POST' }),
};
