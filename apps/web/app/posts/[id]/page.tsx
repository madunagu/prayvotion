'use client';

import { Comments } from '@/components/Comments';
import { EngagementBar } from '@/components/EngagementBar';
import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { PostDetail } from '@/lib/types';

export default function PostPage({ params }: { params: Promise<{ id: string }> }) {
  const [post, setPost] = useState<PostDetail | null>(null);
  const [page, setPage] = useState(0);
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    (async () => {
      try {
        const { id } = await params;
        const data = await api.post(id);
        if (!cancelled) setPost(data);
      } catch (e) {
        if (!cancelled) setError(e instanceof Error ? e.message : 'Could not load this post.');
      }
    })();
    return () => { cancelled = true; };
  }, [params]);

  if (error) return <div className="state error">{error}</div>;
  if (!post) return <div className="state"><div className="spinner" /></div>;
  const images = [...post.images].sort((a, b) => a.sequence - b.sequence);

  return (
    <section>
      <h1 className="page-title">{post.title}</h1>
      <p className="page-subtitle">Written post · carousel of {images.length} images</p>
      <EngagementBar type="post" id={post.id} initialLikeCount={post.like_count ?? 0} initialViewCount={post.view_count ?? 0} initialLiked={post.liked_by_me ?? false} />
      {images.length > 0 && (
        <div className="card fade-in">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={images[page].url} alt={images[page].alt_text ?? ''} style={{ width: '100%', maxHeight: 420, objectFit: 'cover', borderRadius: 14 }} />
          <div style={{ display: 'flex', justifyContent: 'center', gap: 8, marginTop: 12 }}>
            {images.map((img, i) => (
              <button key={img.id} className={`chip ${i === page ? 'active' : ''}`} onClick={() => setPage(i)} aria-label={`Image ${i + 1}`}>{i + 1}</button>
            ))}
          </div>
          {images[page].caption && <p className="row-sub" style={{ textAlign: 'center' }}>{images[page].caption}</p>}
        </div>
      )}
      <div className="card" style={{ marginTop: 18, whiteSpace: 'pre-wrap' }}>{post.body}</div>
      <Comments type="post" id={post.id} />
    </section>
  );
}
