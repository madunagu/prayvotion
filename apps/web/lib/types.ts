// Types matching the Laravel `/api/v1` contract (docs/api/v1.md). Server is source of truth.

export type PublicationStatus = 'draft' | 'pending_review' | 'rejected' | 'published' | 'unpublished';

export interface ApiUser {
  id: string;
  name: string;
  email: string;
  is_active: boolean;
  roles: string[];
  created_at: string;
}

export interface Media {
  id: string;
  title: string;
  description?: string | null;
  media_type: 'audio' | 'video';
  duration_ms?: number | null;
  primary_language?: string | null;
  publication_status: PublicationStatus;
  is_public: boolean;
  owner_id: string;
  published_at?: string | null;
  artists?: HierarchyPerson[];
  artist_names?: string[];
  events?: string[];
  organisations?: string[];
  genres?: string[];
  like_count?: number;
  view_count?: number;
  liked_by_me?: boolean;
}

export interface SearchResult {
  type: 'media' | 'transcript_segment';
  id: string;
  title: string;
  excerpt?: string | null;
  match_type: string;
  start_ms?: number | null;
  end_ms?: number | null;
  transcript_version?: number | null;
  segment_id?: string | null;
  language?: string | null;
}

export interface RenditionDescriptor {
  id: string;
  bitrate?: number | null;
  codec?: string | null;
  width?: number | null;
  height?: number | null;
  duration_ms?: number | null;
}

export interface PlaybackDescriptor {
  media_id: string;
  duration_ms: number;
  package_version: number;
  available_modes: Array<'audio' | 'video'>;
  manifest: { url: string; expires_in: number; protected_children?: Array<{ object_key: string; url: string }> };
  audio_renditions: RenditionDescriptor[];
  video_renditions: RenditionDescriptor[];
  transcript: { available: boolean; version?: number | null; language?: string | null };
  download_entitlement: boolean;
}

export interface Playlist {
  id: string;
  title: string;
  description?: string | null;
  visibility: 'private' | 'public';
  items?: Array<{ id: string; media_id: string; position: number }>;
}

export interface ReactionSummary {
  counts: Record<string, number>;
  my_reaction: string | null;
}

export interface EngagementSummary {
  liked_by_me: boolean;
  like_count: number;
  view_count: number;
}

export interface Comment {
  id: string;
  parent_id?: string | null;
  body: string;
  created_at?: string | null;
  author?: { id?: string | null; name?: string | null } | null;
  reply_count?: number;
  reactions?: ReactionSummary;
}

export interface EventItem {
  id: string;
  name: string;
  description?: string | null;
  starts_at?: string | null;
  ends_at?: string | null;
}

export interface HierarchyPerson {
  id: string;
  name: string;
  role?: string | null;
  role_label?: string | null;
  display_order: number;
}

export interface MinisterProfile {
  id: string;
  name: string;
  description?: string | null;
  aliases: string[];
  counts: { media: number; events_featured: number; church_teams: number };
  following: boolean;
  media: Array<{
    id: string;
    title: string;
    description?: string | null;
    media_type: string;
    duration_ms?: number | null;
    published_at?: string | null;
    role?: string | null;
    role_label?: string | null;
    display_order: number;
    artists?: HierarchyPerson[];
  }>;
  events: Array<{
    id: string;
    name: string;
    description?: string | null;
    starts_at?: string | null;
    ends_at?: string | null;
    role?: string | null;
    role_label?: string | null;
    display_order: number;
  }>;
  organisations: Array<{
    id: string;
    name: string;
    description?: string | null;
    role?: string | null;
    role_label?: string | null;
    display_order: number;
  }>;
}

export interface EventDetail extends EventItem {
  attending: boolean;
  attendee_count: number;
  venue_id?: string | null;
  categories: Category[];
  comments: Comment[];
  like_count?: number;
  view_count?: number;
  liked_by_me?: boolean;
  artists?: HierarchyPerson[];
  featured?: HierarchyPerson[];
  organisations?: Array<{ id: string; name: string; role?: string | null; role_label?: string | null; display_order: number }>;
}

export interface Category {
  id: string;
  name: string;
  slug: string;
  description?: string | null;
  color_token?: string | null;
}

export interface TimelineItem {
  type: 'media' | 'event' | 'post' | 'devotional';
  id: string;
  media_id?: string;
  title: string;
  excerpt?: string | null;
  image_url?: string | null;
  published_at?: string | null;
  score: number;
  reasons: string[];
  data: Record<string, unknown>;
}

export interface PostImage {
  id: string;
  url: string;
  caption?: string | null;
  alt_text?: string | null;
  sequence: number;
}

export interface PostDetail {
  id: string;
  title: string;
  body: string;
  excerpt?: string | null;
  published_at?: string | null;
  images: PostImage[];
  like_count?: number;
  view_count?: number;
  liked_by_me?: boolean;
}

export interface ScriptureRef {
  id?: string | null;
  label: string;
  text?: string | null;
  translation: string;
  context?: string | null;
}

export interface PrayerPoint {
  id: string;
  sequence: number;
  title?: string | null;
  body: string;
  scriptures: ScriptureRef[];
}

export interface DevotionalDetail {
  id: string;
  title: string;
  summary?: string | null;
  body?: string | null;
  image_url?: string | null;
  theme_scriptures: ScriptureRef[];
  prayer_points: PrayerPoint[];
  like_count?: number;
  view_count?: number;
  liked_by_me?: boolean;
}

export interface FeedItem {
  media_id: string;
  title: string;
  media_type: 'audio' | 'video';
  score: number;
  reasons: string[];
}

export interface TranscriptSegment {
  id: string;
  sequence: number;
  start_ms: number;
  end_ms: number;
  text: string;
  segment_type: 'speech' | 'sung_lyric' | 'unknown';
  confidence?: number | null;
  is_machine_generated?: boolean;
}

export interface TranscriptWindow {
  id: string;
  media_id: string;
  language: string | null;
  source_type: string;
  is_machine_generated: boolean;
  version_number: number;
  segments: TranscriptSegment[];
}

export interface CatalogueEntity {
  id: string;
  type?: string | null;
  name: string;
  aliases?: string[];
}
