'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { EngagementSummary } from '@/lib/types';

type Props = {
  type: 'media' | 'event' | 'post' | 'devotional';
  id: string;
  initialLikeCount?: number;
  initialViewCount?: number;
  initialLiked?: boolean;
};

/**
 * Like toggle + view count (server `POST /engagement/{type}/{id}/like|view`).
 * Records one view on mount (detail-open), toggles likes with optimistic
 * update. Guests see counts; liking requires sign-in (server enforces).
 */
export function EngagementBar({
  type,
  id,
  initialLikeCount = 0,
  initialViewCount = 0,
  initialLiked = false,
}: Props) {
  const [liked, setLiked] = useState(initialLiked);
  const [likeCount, setLikeCount] = useState(initialLikeCount);
  const [viewCount, setViewCount] = useState(initialViewCount);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState('');

  useEffect(() => {
    let cancelled = false;
    api
      .recordContentView(type, id)
      .then((summary: EngagementSummary) => {
        if (cancelled) return;
        setLiked(summary.liked_by_me);
        setLikeCount(summary.like_count);
        setViewCount(summary.view_count);
      })
      .catch(() => {
        /* offline/guests may still see server-provided counts */
      });
    return () => {
      cancelled = true;
    };
  }, [type, id]);

  async function toggle() {
    if (busy) return;
    setBusy(true);
    setMessage('');
    const wasLiked = liked;
    setLiked(!wasLiked);
    setLikeCount((c) => Math.max(0, c + (wasLiked ? -1 : 1)));
    try {
      const summary = await api.toggleContentLike(type, id);
      setLiked(summary.liked_by_me);
      setLikeCount(summary.like_count);
      setViewCount(summary.view_count);
    } catch (e) {
      setLiked(wasLiked);
      setLikeCount((c) => Math.max(0, c + (wasLiked ? 1 : -1)));
      setMessage(e instanceof Error ? e.message : 'Could not update like.');
    } finally {
      setBusy(false);
    }
  }

  return (
    <div style={{ display: 'flex', gap: 8, alignItems: 'center', flexWrap: 'wrap', margin: '10px 0 14px' }}>
      <button
        type="button"
        className={`chip ${liked ? 'active' : ''}`}
        onClick={toggle}
        disabled={busy}
        aria-label={liked ? 'Unlike' : 'Like'}
      >
        {liked ? '♥' : '♡'} {likeCount}
      </button>
      <span className="row-sub" aria-label={`${viewCount} views`}>
        👁 {viewCount}
      </span>
      {message && <span className="row-sub">{message}</span>}
    </div>
  );
}
