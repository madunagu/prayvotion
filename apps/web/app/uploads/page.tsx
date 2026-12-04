export default function UploadsPage() {
  return (
    <section>
      <h1>My Uploads</h1>
      <p>
        Upload audio/video → server-generated editable draft → link entities → submit for review.
        Unapproved submissions remain private.
      </p>
      <p style={{ color: 'var(--muted)' }}>
        The resumable upload flow and submission editor reuse the Laravel upload + editorial APIs.
        Full web UI is a later slice.
      </p>
    </section>
  );
}
