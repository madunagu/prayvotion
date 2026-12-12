'use client';

import { useEffect, useState } from 'react';
import { api } from '@/lib/api';
import type { Comment } from '@/lib/types';

const REACTIONS = ['like', 'love', 'pray', 'amen', 'fire'];

export function Comments({ type, id }: { type: string; id: string }) {
  const [comments, setComments] = useState<Comment[]>([]);
  const [body, setBody] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    let cancelled = false;
    api.comments(type, id).then((data) => {
      if (!cancelled) setComments(data);
    }).catch(() => {});
    return () => { cancelled = true; };
  }, [type, id]);

  async function submit() {
    if (!body.trim()) return;
    try {
      await api.addComment(type, id, body.trim());
      setBody('');
      setComments(await api.comments(type, id));
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Could not add comment.');
    }
  }

  async function react(commentId: string, reaction: string) {
    const res = await api.setReaction(commentId, reaction);
    setComments((prev) => prev.map((c) => (
      c.id === commentId ? { ...c, reactions: res } : c
    )));
  }

  return (
    <section style={{ marginTop: 28 }}>
      <h2 className="section-title">Comments</h2>
      {error && <p role="alert" style={{ color: 'var(--error)' }}>{error}</p>}
      <div className="card" style={{ display: 'flex', gap: 10 }}>
        <input
          value={body}
          onChange={(e) => setBody(e.target.value)}
          placeholder="Add a comment"
          aria-label="Add a comment"
          style={{ flex: 1, padding: 10, borderRadius: 10, border: '1px solid var(--border)' }}
        />
        <button className="btn primary" onClick={submit}>Post</button>
      </div>
      {comments.length === 0 && <p className="row-sub">No comments yet.</p>}
      {comments.map((c) => (
        <div className="card" key={c.id} style={{ marginTop: 10 }}>
          <div className="row-sub">{c.author?.name ?? 'User'}</div>
          <div>{c.body}</div>
          <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', marginTop: 8 }}>
            {REACTIONS.map((r) => (
              <button
                key={r}
                className={`chip ${c.reactions?.my_reaction === r ? 'active' : ''}`}
                onClick={() => react(c.id, r)}
              >
                {r} {c.reactions?.counts?.[r] ?? 0}
              </button>
            ))}
          </div>
        </div>
      ))}
    </section>
  );
}
