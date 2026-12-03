# App store readiness checklist (Phase 12)

## Prerequisites
- Apple Developer + Google Play accounts; signing keys/certificates in a secrets
  store; no secrets committed.
- `flutter doctor` clean for Android SDK; Xcode + CocoaPods for iOS (currently
  Xcode incomplete in this env — must be completed for iOS).
- Android SDK licenses accepted.

## Builds
- `flutter build appbundle` (Play, release) / `flutter build apk`.
- `flutter build ipa` / `flutter build ios` (release); archive + upload.
- Release mode; no debug banner; `app-name`, `org`, bundle ids (`com.prayvotion.*`).

## Assets
- App icons (seed icons present; replace with final branded assets); splash; store
  screenshots per device class; feature graphic; short/long descriptions; privacy URL;
  support URL; age rating; category.

## Compliance
- Privacy policy + terms URLs; data-safety / privacy manifest; permissions rationale
  (mic/storage only as needed); `PrivacyInfo.xcprivacy`; no tracking without consent.
- Accessibility statement; content-policy acknowledgment; **no paid third-party
  dependency where self-hosted suffices**; license review for pinned deps.

## Rollout
- Signed release; staged rollout; crash monitoring (GlitchTip/Sentry); versioned
  releases; retain `CHANGELOG`; have a rollback path.

## Environment note
No store accounts/credentials and no device builds here; verify on real devices and
in the stores before submission. See `docs/operations/backup-restore.md` and
`docs/operations/monitoring.md`.
