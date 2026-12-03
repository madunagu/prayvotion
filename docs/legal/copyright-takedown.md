# Copyright, rights declaration & takedown (template — requires legal review)

## Rights declaration at upload
- Uploaders must confirm they hold rights or permission to upload/distribute
  (`media_submissions.rights_confirmed`, `rights_type`, `rights_note`).
- Approval by an admin does not itself establish copyright permission.
- Keep evidence of the uploader declaration and the admin decision (immutable audit).

## Takedown process
1. Receive a report (`POST /api/v1/reports`, or designated copyright channel).
2. Triage; preserve evidence; verify.
3. Admin action `POST /api/v1/admin/media/{id}/takedown {reason}`:
   - `publication_status=unpublished`; removed from public API, search and playback;
   - `media.unpublished` outbox removes all search documents (incl. transcripts);
   - audited; retention applied.
4. Notify affected parties per policy; provide a counter-notice process; restore only
   on valid review.

## Retention
Define retention for rejected content, abandoned drafts and takedown evidence;
honour legal-hold. Nothing here is legal advice.
