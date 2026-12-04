# Feedback form with attachments (MVP task 2)

Branch `feature/feedback-form` from `main` @ 739fcac. Approved design: [feedback-form/mockups.html](feedback-form/mockups.html), variant A.
Target/scheme names on this branch are still `Remember` / `RememberUnitTests` / `RememberE2E` /
`RememberTests` / `RememberUITests` (the rename PR #40 is not merged). Use those names.

## Goal

A signed-in user opens Account › Support › "Feedback", picks a category, writes a message (≤ 2000
characters), attaches up to 5 screenshots and at most 1 short video (≤ 5 MB) from Photos, and sends it.
The app creates a `public.feedback` row with automatic, non-personal context, uploads the attachments to a
private Storage bucket, then marks the row complete. Progress, retry (only missing files) and a thank-you
state are shown; the draft survives an accidental dismiss within the session. Account also gets a
"Privacy policy" row that opens the hosted policy in the browser.

## Constraints (user instructions, verbatim)

> Task 2 of the MVP in .codex/plans/feedback-todo.md: in-app feedback form with attachments.
> Scope
> - Entry: Account › "Feedback" / «Обратная связь» row → form sheet.
> - Fields: category (bug / idea / content-translation / other), message text (required, length cap 2000), up to 5 screenshots and at most 1 short video (≤ 5 MB) from the photo library (PhotosPicker; no camera). Remove attachment before sending; show size error for a too-large video.
> - Auto context (no user text): app version/build, iOS version, device model, locale, active language pair codes.
> - Send: create the feedback row, upload attachments, then mark it complete; progress state, retry on failure, success confirmation. Draft survives an accidental dismiss within the session.
> Backend (Backend/ only imports Supabase; new migration files only)
> - Table public.feedback: id uuid, user_id (default auth.uid()), category (CHECK), message (CHECK length), context jsonb, attachment_count, status, created_at. RLS: insert/select own rows only, `(select auth.uid()) = user_id` with WITH CHECK; no update/delete from clients (marking complete must therefore go through a safe path — propose one, e.g. a narrowly-scoped column-level UPDATE grant on status only with RLS, or a SECURITY INVOKER function; no SECURITY DEFINER in public); no anon grants.
> - Private Storage bucket `feedback` with file_size_limit and allowed_mime_types (image/jpeg, image/png, image/heic, video/mp4, video/quicktime). Path `<user_id>/<feedback_id>/<n>.<ext>`; storage.objects policies: insert/select only under the caller's own user_id folder, no update/delete. Enforce limits server-side too (≤ 5 images, ≤ 1 video ≤ 5 MB), not only in the UI.
> - Rolled-back DB test in supabase/tests (own rows, foreign rows denied, anon denied, limits); run scripts/test-db.sh; apply to Supabase and run security + performance advisors.
> - Images: downscale/compress before upload (JPEG, max 2048 px) and strip EXIF location. Video: reject > 5 MB.
> Invariants: logic in Stores/Services, not Views; AppLog only enum keys/counts — never message text, file names or paths; every string en + ru in String Catalogs; tests: unit tests for the validation/limits and the send pipeline (mocked backend); XCUITest on a UITEST_FIXTURE for open form → fill → attach-limit messaging → send (stubbed backend). Update docs/architecture.md and tick task 2 in feedback-todo.md. Manual checks: real upload on device, HEIC/video from Photos.

## Decisions

- **D1** Feedback requires sign-in. Signed-out users see a "Sign in to write to us" state with the shared
  `SignInButtons` inside the sheet; no mailto fallback.
- **D2** Design variant A (card form: category chips, message card with counter "N / 2000", 3-column
  attachment grid with "+" tile and limits hint, one accent "Send" button at the bottom, disabled until the
  text is non-blank). Shared states: signed-out, sending (per-file progress, interactive dismiss disabled),
  failure (draft kept, "Retry" uploads only missing files), success ("Thank you!", Done).
- **D3** Account gets a "Support" section with two rows: "Feedback" (opens the sheet; icon
  `bubble.left.and.text.bubble.right`) and "Privacy policy" opening
  `https://kirilltk.github.io/Remember/privacy.html` (Russian UI → `https://kirilltk.github.io/Remember/ru/privacy.html`)
  directly in the browser (icon `hand.raised`, external-link affordance). Checked: `AccountView` has no
  privacy/support link today (grep over `Views/`), so nothing is replaced; the new section is the only one.
- **D4 (planner, completion path)** Marking complete = **column-level `UPDATE (status)` grant + RLS UPDATE
  policy** (`USING` own row and `status = 'pending'`, `WITH CHECK` own row and `status = 'complete'`), plus a
  `BEFORE UPDATE` trigger (function in schema `private`, SECURITY INVOKER) that rejects completion unless the
  number of stored objects under `<user_id>/<id>/` equals `attachment_count`. Clients can therefore change
  only `status`, only `pending → complete`, only on own rows; no other update or delete. Chosen over an RPC
  because it needs no function in `public` and PostgREST's plain `update` is enough.
- **D5 (planner, server-side limits)** Limits are enforced by **slot names**, not counting queries: object
  names are `1.jpg`…`5.jpg` (images) and `6.mp4` / `6.mov` (the only video slot). Storage object names are
  unique per bucket and clients cannot update/delete, so ≤ 5 images and ≤ 1 video hold by construction.
  Bucket `file_size_limit = 5242880` (5 MB) caps every file; the insert policy also requires the parent
  feedback row to be the caller's and still `pending`. Slot numbers are not compared with
  `attachment_count` (slots can be sparse); the completion trigger checks the object count instead.
  All images are re-encoded to JPEG on device, so the path regex allows only `jpg` for slots 1–5; the bucket
  still lists the five MIME types the user specified.

- **D10 (user)** Video metadata (including location) is accepted for the MVP; videos upload unchanged.
  Screenshots are still re-encoded with all metadata stripped (AC-6).
- **D11 (user)** No rate limit for the beta.
- **D12 (user)** Stale `pending` rows and partial objects are cleaned manually (dashboard query); no cron.
- **D13 (user)** No reply is promised anywhere in the copy (en + ru). The signed-out text is neutral:
  "Sign in to send feedback" / "Your words stay on this device."
  (D1's "Sign in to write to us" title is replaced by this wording.)

## Acceptance criteria

- **AC-1** Account (signed in or out) shows a "Support" / «Поддержка» section with rows "Feedback" (subtitle
  "Bug, idea or wrong translation") and "Privacy policy" (subtitle `kirilltk.github.io/Remember`, trailing
  `arrow.up.right`). Placement: after the Study plan section (signed out) / after the sync card, before
  "Sign out" (signed in).
- **AC-2** "Privacy policy" opens the English URL when the app's UI language is not Russian and the `/ru/`
  URL when it is Russian (`Bundle.main.preferredLocalizations.first == "ru"`), via `openURL` (Safari).
- **AC-3** "Feedback" opens a sheet titled "Feedback". Signed out → the sign-in state (icon, "Sign in to
  send feedback", body text, `SignInButtons`, `AuthErrorLine`); a successful sign-in replaces it with the form
  without closing the sheet.
- **AC-4** Form: category chips Bug / Idea / Translation / Other (default Bug, exactly one selected,
  selection not colour-only: checkmark + `.isSelected` trait); message editor with placeholder "What happened
  or what could be better?" and counter "N / 2000" (`.monospacedDigit()`); length is counted in Unicode scalars
  (same unit as Postgres `char_length`), the counter shows the scalar count, input beyond 2000 scalars is truncated; Send is disabled while the trimmed message is empty.
- **AC-5** Attachments: the "+" tile opens `PhotosPicker` (images + videos, no camera) limited to the
  remaining slots. Each tile has a remove (✕) button with label "Remove attachment"; videos show a play badge
  and duration. Hint reads "Up to 5 screenshots and 1 video up to 5 MB"; with 5 images: "Screenshots: 5 of
  5. You can add 1 video"; with 5 images and a video the "+" tile is hidden and the hint reads "Attachment
  limit reached". Extra picked items beyond the limits are dropped with the notice "Some items were not
  added: limit is 5 screenshots and 1 video". A video > 5 MB is not added and shows the warning line "Video
  is larger than 5 MB — pick a shorter clip".
- **AC-6** Images are downscaled to ≤ 2048 px on the long side, re-encoded as JPEG (quality 0.8, lowered
  stepwise to 0.5 if still > 5 MB) with all metadata except orientation removed (no GPS, no EXIF/TIFF
  maker data). Images that cannot be decoded are skipped with notice "Could not add this item".
- **AC-7** Send: inserts the row (client-generated `id`, category, message, context, attachment_count),
  uploads files sequentially to `<user_id>/<id>/<slot>.<ext>`, then updates `status = 'complete'`. While
  sending, the form is replaced by the sending state "Sending…" / "Uploaded N of M" with a determinate
  progress bar, Cancel/Done and interactive dismiss are disabled.
- **AC-8** Failure at any step shows the form again with the calm warning "Couldn't send. Check your
  connection — your text and files are kept." and a "Retry" button in place of Send. Retry skips the row
  insert if it succeeded, skips already uploaded slots (and treats a "resource already exists" answer as
  uploaded), then completes. Editing message, category or attachments after a successful row insert
  starts a fresh submission (new id) on the next Send.
- **AC-8a** A server `23514` (check_violation) on create/complete is a non-retryable failure: phase
  `.rejected`, calm note "This message can't be sent. Shorten or change it and try again." (ru: «Это
  сообщение нельзя отправить. Сократите или измените его и попробуйте снова.»), no Retry; any edit returns to
  `.editing` with a fresh submission.
- **AC-9** Success shows "Thank you!" and "We received your message and N files." (plural forms; "We
  received your message." for 0) with a "Done" button that closes the sheet and clears the draft.
- **AC-10** Closing the sheet with Cancel or a swipe keeps the draft (category, text, attachments) for the
  app session; reopening shows it. Sign-out clears the draft. App relaunch starts empty.
- **AC-11** Context JSON contains only: `app_version` ("1.0"), `build` ("1"), `os_version`, `device_model`
  (hw identifier, e.g. "iPhone17,1"), `locale` (e.g. "ru_RU"), `ui_language`, `pair` (`{"term":"pl","translation":"ru"}`
  or absent). No user text, names or paths.
- **AC-12** Server: anon has no access; a user can insert/select only own feedback rows and own-folder
  objects; cannot update anything except `status` pending→complete with matching object count; cannot
  delete; cannot upload a 6th image slot, a 2nd video, a non-jpg image name, into another user's folder,
  or into another user's / completed feedback.
- **AC-13** AppLog records `feedback.sent` (`category`, `count`) and `feedback.failed` (`operation` =
  `create|upload|complete`, `count` = uploaded so far); no text, names or paths.
- **AC-14** All new strings exist in `en` and `ru` (plurals complete); `scripts/check-localization.sh` passes.

## Changes by file

### Database (new files only)

`supabase/migrations/20261204120000_feedback.sql`:

- `create table public.feedback (`
  `id uuid primary key,` (client-generated; no default so retries are idempotent)
  `user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,`
  `category text not null check (category in ('bug','idea','translation','other')),`
  `message text not null check (char_length(btrim(message)) between 1 and 2000),`
  `context jsonb not null default '{}' check (jsonb_typeof(context) = 'object' and pg_column_size(context) <= 1024),`
  `attachment_count smallint not null default 0 check (attachment_count between 0 and 6),`
  `status text not null default 'pending' check (status in ('pending','complete')),`
  `created_at timestamptz not null default now(),`
  `completed_at timestamptz)`.
- Index `feedback_user_id_created_at_idx (user_id, created_at)` (covers the FK and the RLS filter).
- `alter table … enable row level security; revoke all … from anon, authenticated;`
  `grant insert (id, category, message, context, attachment_count) … to authenticated;`
  `grant select … to authenticated; grant update (status) … to authenticated;`
- Policies (all `to authenticated`):
  `feedback_insert_own` with check `(select auth.uid()) = user_id`;
  `feedback_select_own` using `(select auth.uid()) = user_id`;
  `feedback_complete_own` for update using `(select auth.uid()) = user_id and status = 'pending'`
  with check `(select auth.uid()) = user_id and status = 'complete'`.
- `create schema if not exists private;` (exists in prod already from backups; keep `if not exists`)
  `private.feedback_before_complete()` returns trigger, `language plpgsql security invoker set search_path = ''`:
  if `new.status = 'complete'` and `old.status = 'pending'`: count `storage.objects` where
  `bucket_id = 'feedback' and name like old.user_id::text || '/' || old.id::text || '/%'`; raise
  `check_violation` if ≠ `old.attachment_count`; set `new.completed_at = now()`. Also raise if any column
  other than status changed (defence in depth). `revoke all on function … from public, anon, authenticated`
  (trigger functions are not called by clients). Trigger `feedback_before_complete before update on public.feedback`.
- Bucket: `insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('feedback','feedback', false, 5242880, array['image/jpeg','image/png','image/heic','video/mp4','video/quicktime'])
  on conflict (id) do nothing;`
- `storage.objects` policies (to authenticated, no update/delete policy):
  `feedback_objects_insert_own` with check: `bucket_id = 'feedback'`
  `and (storage.foldername(name))[1] = (select auth.uid())::text`
  `and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/([1-5]\.jpg|6\.(mp4|mov))$'`
  `and exists (select 1 from public.feedback f where f.id::text = (storage.foldername(name))[2] and f.user_id = (select auth.uid()) and f.status = 'pending')`;
  `feedback_objects_select_own` using `bucket_id = 'feedback' and (storage.foldername(name))[1] = (select auth.uid())::text`
  (select is needed by the completion trigger running as invoker and by the SDK's duplicate detection).
- Comment header explaining the security model (like `app_logs`).

`supabase/ci/storage_stub.sql` (new, CI/local only): minimal `storage` schema — `storage.buckets(id text pk,
name text, public bool, file_size_limit bigint, allowed_mime_types text[])`, `storage.objects(id uuid default
gen_random_uuid(), bucket_id text references storage.buckets, name text, owner uuid default auth.uid(),
created_at timestamptz default now(), metadata jsonb, unique (bucket_id, name))` with RLS enabled,
`grant select, insert, update, delete on storage.objects to authenticated, anon` (Supabase's real grants;
policies are what restrict) and `storage.foldername(name text) returns text[]` (`string_to_array(name,'/')`
without the last element). `scripts/test-db.sh`: run it right after `auth_stub.sql`.

`supabase/tests/feedback.sql` (rolled back): two users A/B; as A: insert own row (user_id from default),
select sees it; insert with `user_id = B` → denied; insert with `status`/`created_at` → insufficient_privilege;
message of 2001 chars / blank / unknown category / attachment_count 7 → check_violation; B cannot see A's row;
update `message` → insufficient_privilege; update status to `complete` with 2 declared, 1 object → error;
upload objects `A/id/1.jpg`, `A/id/6.mp4` ok; `A/id/7.jpg`, `A/id/6.jpg`, `A/id/1.png`, `B/id/1.jpg`, A's object
into B's feedback id → denied (RLS `42501`); second insert of `A/id/1.jpg` → unique_violation; complete with
matching count succeeds and sets `completed_at`; after completion uploading `A/id/2.jpg` denied, update back
to `pending` denied; delete row / object → 0 rows or denied; as `anon`: select/insert on feedback and
objects denied. Assert bucket row: `public = false`, `file_size_limit = 5242880`, mime list equals the five types.

### Edge Function

`supabase/functions/delete-account/index.ts` — after `auth.getUser` validates the bearer token and **before**
`auth.admin.deleteUser`, with the existing service-role client: list bucket `feedback` prefix `<uid>` via the
Storage API (`storage.from('feedback').list(uid, {limit: 100, offset})`, paginate until a page has < 100
entries) → feedback-id folders; list each `<uid>/<feedbackId>` the same paginated way; `remove()` the collected
paths in batches of ≤ 100. Any list/remove error → respond 500 and do **not** call `deleteUser` (the app shows
the existing deletion failure; retry is idempotent, an empty prefix is a no-op). Log counts only, never paths
or the uid. Redeploy with `verify_jwt: true` (steps in `.codex/plans/account-deletion.md`).

### Services

- `Services/Feedback/FeedbackDraft.swift` — pure value types:
  `enum FeedbackCategory: String, CaseIterable { case bug, idea, translation, other }` (raw = DB value; `title: LocalizedStringResource`);
  `struct FeedbackAttachment: Identifiable, Equatable { id: UUID; kind: .image/.video; data: Data (images) or fileURL (video); byteCount; mimeType; fileExtension; thumbnail: Data?; duration: TimeInterval? }`;
  `struct FeedbackLimits { static let maxMessage = 2000, maxImages = 5, maxVideos = 1, maxVideoBytes = 5 * 1024 * 1024, maxImageSide = 2048 }`;
  `struct FeedbackDraft { category = .bug; message = ""; attachments: [FeedbackAttachment] }` with
  `canSend` (trimmed non-empty), `setMessage(_:)` (clamps to 2000 **Unicode scalars**, i.e.
  `message.unicodeScalars.count`, matching Postgres `char_length`; truncation cuts at the last whole `Character`
  whose scalars fit), `messageLength` (scalar count, used by the UI counter), `remainingImages/remainingVideos`,
  `add(_:) -> FeedbackAddOutcome` (`.added`, `.overLimit`, `.videoTooLarge`), `remove(id:)`, and
  `slots() -> [(slot: Int, attachment)]` (images in order → 1…5, video → 6).
- `Services/Feedback/FeedbackMediaProcessor.swift` — ImageIO only:
  `static func prepareImage(_ data: Data) throws -> FeedbackAttachment` (`CGImageSourceCreateThumbnailAtIndex`
  with `kCGImageSourceThumbnailMaxPixelSize: 2048`, `kCGImageSourceCreateThumbnailWithTransform: true` so
  orientation is baked in; write with `CGImageDestination` JPEG, properties only
  `kCGImageDestinationLossyCompressionQuality` → no EXIF/GPS/TIFF carried over; quality 0.8 → 0.65 → 0.5
  until ≤ 5 MB; thumbnail at 300 px) and `static func prepareVideo(fileURL: URL, contentType: UTType) async throws -> FeedbackAttachment`
  (size via `resourceValues(.fileSizeKey)`; > 5 MB → `FeedbackMediaError.videoTooLarge`; mp4 → `video/mp4`/`mp4`,
  otherwise `video/quicktime`/`mov`; duration and poster via `AVURLAsset`/`AVAssetImageGenerator`).
  Video bytes are uploaded unchanged (the user accepted "reject > 5 MB"; location metadata in a video
  container is accepted for the MVP, see D10).
- `Services/Feedback/FeedbackVideoFile.swift` — `Transferable` with `FileRepresentation(contentType: .movie)`
  that copies the received file into `FileManager.temporaryDirectory/feedback/<UUID>.<ext>` (the picker's
  URL is only valid inside the closure). Temp files are deleted on draft clear/remove.
- `Services/Feedback/FeedbackContext.swift` — `struct FeedbackContext: Encodable` (keys per AC-11, snake_case)
  with `static func current(pair: LanguagePair?, bundle:, locale:) -> FeedbackContext`; device model from
  `utsname.machine` (simulator: `SIMULATOR_MODEL_IDENTIFIER`). All values ASCII, each ≤ 32 chars (truncate).
- `Services/Feedback/FeedbackSubmitting.swift` — protocol used by the store (no Supabase types):
  ```swift
  @MainActor protocol FeedbackSubmitting: AnyObject {
      func createFeedback(_ row: FeedbackRow) async throws          // id, category, message, context, attachmentCount
      func upload(_ file: FeedbackUpload, userID: UUID) async throws // slot, data or fileURL, mimeType, ext, feedbackID
      func complete(feedbackID: UUID) async throws
  }
  enum FeedbackUploadError: Error { case alreadyExists }  // treated as success by the store
  enum FeedbackSendError: Error { case rejected }          // server check_violation (23514), not retryable
  ```
  plus `StaticFeedbackBackend` (DEBUG/preview/UI tests: records calls, optional `failsOnceAt: Operation?` (UI-test
  `failsOnce` = `.create`), optional `rejectAt: Operation?`,
  `uploadDelay` 0 by default).
- `Services/Account/SupportLinks.swift` — `enum SupportLinks { static func privacyPolicy(preferredLocalization: String?) -> URL }`
  (`ru` → `/ru/privacy.html`, everything else → `/privacy.html`).
- `Services/Logging/AppLog.swift` — add `case feedbackSent = "feedback.sent"`, `case feedbackFailed = "feedback.failed"`
  (existing keys `category`, `count`, `operation` are reused).
- `Services/UITestSupport/UITestLaunchConfiguration.swift` — new key `UITEST_FEEDBACK` with
  `enum UITestFeedbackState: String { case normal, fullImages, failsOnce }` (unknown name throws, like
  `UITEST_GAMES`). `fullImages` pre-fills the session draft with 5 generated 1×1 JPEG attachments;
  `failsOnce` makes the first `createFeedback` throw (so it fails even with 0 attachments). `AppResources.uiTest` wires `StaticFeedbackBackend`.
  Typed ASCII text is enough for the message; no fixture data in SwiftData is needed, so the scenarios use
  fixture `empty` plus `UITEST_AUTH=signedIn`.

### Backend

- `Backend/SupabaseFeedbackBackend.swift` — `FeedbackSubmitting` over `SupabaseClientProvider`:
  `from("feedback").insert(row, returning: .minimal)` (a `23505` duplicate-key answer on retry = success);
  `storage.from("feedback").upload("\(userID.lowercased)/\(id.lowercased)/\(slot).\(ext)", data:/fileURL:,
  options: FileOptions(contentType: mime, upsert: false))` — map storage "Duplicate"/409 to
  `FeedbackUploadError.alreadyExists` through the pure, nonisolated
  `static func classifyStorage(statusCode: String?, message: String?) -> Error?` (supabase-swift
  `StorageError.statusCode` is `String?`; parse with `Int(_:)`, non-numeric/nil → decide by message only) (409, or message "Duplicate" /
  "already exists" → `.alreadyExists`; else nil = rethrow the original); PostgREST code `23514` →
  `FeedbackSendError.rejected` via `static func classifyPostgrest(code: String?) -> Error?` (`23505` on insert → success); `from("feedback").update(["status": "complete"]).eq("id", value: id)`.
  Paths are lowercase UUID strings (the policy regex is lowercase hex).
- `RememberApp.swift` (`AppResources`): own a `FeedbackStore`; production uses `SupabaseFeedbackBackend(provider:)`;
  preview / unit-test host / UI tests use `StaticFeedbackBackend`. Inject with `.environment(feedback)`.
  Sign-out hook clears the draft (subscribe like the other auth hooks, or `FeedbackStore` observes `AuthStore.state`
  in `AccountView`'s existing `onChange(of: auth.state)` → call `feedback.signedOut()`; choose the existing hook
  style in `AppResources`).

### Stores

`Stores/FeedbackStore.swift` — `@MainActor @Observable final class FeedbackStore`:

- State: `draft: FeedbackDraft`, `phase: Phase` (`.editing`, `.sending(uploaded: Int, total: Int)`,
  `.failed`, `.rejected`, `.sent(fileCount: Int)`), `notice: Notice?` (`.overLimit`, `.videoTooLarge`, `.unreadable`),
  private `submission: Submission?` (`feedbackID`, `rowCreated`, `uploadedSlots: Set<Int>`).
- `init(backend: FeedbackSubmitting, log: AppLogging, contextProvider: () -> FeedbackContext)`.
- `func addPicked(_ items: [PhotosPickerItem]) async` — classifies each item by `supportedContentTypes`
  (`.movie` conforming → video via `FeedbackVideoFile`, else image via `Data`), processes through
  `FeedbackMediaProcessor`, adds via `draft.add`, sets `notice` (last relevant). Testable core:
  `func add(_ outcome: Result<FeedbackAttachment, FeedbackMediaError>)` so unit tests do not need Photos.
- `func remove(_ id: UUID)`, `func select(_ category:)`, `var message` get/set — any edit sets
  `submission = nil` if not sending, and clears `.failed` back to `.editing` (keeps notice cleared).
- `func send(userID: UUID) async` — guard `canSend` and not sending; reuse `submission` if present else new
  UUID; `.sending(uploaded: uploadedSlots.count, total)`; create (if `!rowCreated`) → for each slot not in
  `uploadedSlots`: upload (alreadyExists = ok), insert slot, update progress → complete → `.sent(count)`,
  log `feedbackSent`; on error: `FeedbackSendError.rejected` → `.rejected`, otherwise `.failed`; log
  `feedbackFailed(operation, count)` (+ `reason` = `rejected|transient`); never log the error text.
  The work runs in a stored `sendTask: Task<Void, Never>?` with a `generation: Int` token captured at start;
  after **every** await the store checks `Task.isCancelled || generation != captured` and returns without
  touching state.
- `func finish()` (Done after success) and `func signedOut()` — `signedOut()` first cancels `sendTask` and
  bumps `generation`; both reset draft, phase, submission, delete temp video files.
- `var isSending: Bool`, `var limitHint: LocalizedStringResource`, `var canAddMore: Bool`, `var pickerLimit: Int`
  (remaining images + remaining videos), `var pickerFilter: PHPickerFilter` (`.images` when no video slot
  left, `.videos` when no image slot left, else `.any(of: [.images, .videos])`).
- The user id comes from `AuthStore.state` (`.signedIn(account).userID`), passed by the view.

### Views

- `Views/Account/AccountView.swift` — add `supportSection` (header style identical to the Study plan header,
  `.isHeader`), a card with two rows separated by the existing 1-pt `appBorder` divider. Row component: a
  `supportRow(icon:title:subtitle:trailing:identifier:action:)` with a 36-pt `appAccentSoft` icon tile
  (`AppRadius` small), title `.body` `appInk`, subtitle `.footnote` `subtleText`, trailing `chevron.right`
  (Feedback) or `arrow.up.right` (Privacy policy), ≥ 44 pt, AX sizes stack title/subtitle (already
  vertical) and keep the icon. Feedback row sets `@State showingFeedback = true`; the `.sheet(isPresented: $showingFeedback) { FeedbackView() }`
  is attached to the `ScrollView` inside the `NavigationStack`, **outside** the `signedOut`/`signedIn` switch (so
  it survives the auth state change). The existing sign-in handler (AccountView.swift:45-47) becomes
  `if state.completesSignIn(from: previous), !showingFeedback { dismiss() }` — signing in from the Feedback
  sheet keeps both sheets open and the form appears;
  Privacy row calls `@Environment(\.openURL)` with `SupportLinks.privacyPolicy(...)`. Accessibility: Privacy
  row hint "Opens in Safari". Identifiers `supportFeedbackRow`, `supportPrivacyRow`.
- `Views/Account/FeedbackView.swift` (new) — `NavigationStack`, title "Feedback", inline; leading toolbar
  "Cancel" (signed in) / "Close" (signed out), disabled while sending; `.interactiveDismissDisabled(feedback.isSending)`.
  Switch on `auth.state` then `feedback.phase`: `signedOutState`, `form` (editing/failed), `sendingState`,
  `sentState`. The `onChange(of: auth.state)` sign-in completion does NOT dismiss this sheet.
  - Form sections (each a card with uppercase footnote header like Study plan): "Topic" chips (reuse
    `Views/Components/ChipStyle.swift`); "Message" `TextEditor` (min height 140 pt scaled, placeholder overlay,
    counter bottom-trailing `.footnote.monospacedDigit()` `subtleText`, `appError` + "limit reached" a11y value only
    at 2000); "Screenshots and video" `LazyVGrid` 3 flexible columns of square tiles (thumbnail `scaledToFill`,
    clipped `AppRadius.card`, ✕ button 44-pt hit area top-trailing with `appInverseSurface` circle, video badge
    `play.fill` + `m:ss`), last tile "+ Add" as a `PhotosPicker(selection:maxSelectionCount: feedback.pickerLimit,
    selectionBehavior: .ordered, matching: feedback.pickerFilter, photoLibrary: .shared())` with dashed
    `appBorder` stroke; `onChange(of: selection)` → `Task { await feedback.addPicked(items) }` then reset
    selection. Hint line `info.circle` + `feedback.limitHint`; notice line `exclamationmark.triangle` in
    `appWarning`-style calm pattern (text + icon, not colour only).
  - Bottom: `.safeAreaInset(edge: .bottom)` with full-width Send using `PrimaryButtonStyle` (accent fill,
    `appOnAccent` text), disabled until `canSend`; in `.failed` phase the same slot shows the calm failure note
    above and the button label "Retry".
  - `sendingState`: `ProgressView(value: uploaded, total: max(total,1))` tinted `appAccentStrong`, "Sending…",
    "Uploaded N of M" (`.monospacedDigit()`); hidden counter when M = 0. VoiceOver announcement on start.
  - `sentState`: `checkmark.circle.fill` in `mastery` tile, "Thank you!" `.title3.bold()`, body plural text, Done
    (`PrimaryButtonStyle`) → `feedback.finish(); dismiss()`; `.sensoryFeedback(.success, trigger:)`;
    announcement posted.
  - `signedOutState`: mirrors AccountView's signed-out header with icon `bubble.left.and.text.bubble.right`,
    "Sign in to send feedback", "Sign in to send feedback with screenshots. Your words stay on this
    device.", `SignInButtons()`, `AuthErrorLine()`.
  - Identifiers: `feedbackSheet`, `feedbackCategory_<raw>`, `feedbackMessage`, `feedbackCounter`,
    `feedbackAddAttachment`, `feedbackAttachment` (each tile; ✕ = `feedbackRemoveAttachment`), `feedbackLimitHint`,
    `feedbackNotice`, `feedbackSend`, `feedbackSending`, `feedbackFailure`, `feedbackThanks`, `feedbackDone`,
    `feedbackSignIn`.
- `Localizable.xcstrings` — all strings below in en + ru (plurals: "We received your message and %lld files.",
  "Uploaded %lld of %lld" uses numbers only, no plural needed).
- `PrivacyInfo.xcprivacy` — add collected data types `NSPrivacyCollectedDataTypePhotosorVideos` and
  `NSPrivacyCollectedDataTypeCustomerSupport` (linked, not tracking, purpose App Functionality). The message
  text is customer support data.

## Design spec

Variant A from `feedback-form/mockups.html`, built only from existing tokens (`Theme.swift`, DESIGN.md).

| Element | Spec |
|---|---|
| Account › Support | Section header "SUPPORT" (`.footnote.bold`, uppercase, tracking 0.6, `subtleText`, `.isHeader`); `cardStyle()` card, two rows, 1-pt `appBorder` divider inset `AppSpacing.m` |
| Support row | 36-pt icon tile `appAccentSoft` bg, `appInk` symbol; title `.body` `appInk`; subtitle `.footnote` `subtleText`; trailing `chevron.right` / `arrow.up.right` `.caption.semibold` `subtleText`; padding `AppSpacing.m`, min 44 pt; one combined a11y element with `.isButton` (Privacy: `.isLink`) |
| Sheet | `appBackground`, `ScrollView`, horizontal padding `AppSpacing.l`, section spacing `AppSpacing.m`; toolbar tint `appAccentText` |
| Section header | Same style as Account section headers ("TOPIC", "MESSAGE", "SCREENSHOTS AND VIDEO") |
| Category chips | `ChipStyle` (existing), selected = accent soft fill + `checkmark` + `.isSelected`; wrap to two rows when narrow (use `ViewThatFits`, vertical list at AX sizes) |
| Message card | `cardStyle()`, `TextEditor` `.body`, placeholder `subtleText`, counter trailing `.footnote.monospacedDigit()` |
| Attachment grid | 3 columns, spacing `AppSpacing.s`, square tiles radius `AppRadius.card`; "+" tile: `plus` + "Add" (`.footnote.semibold` `appAccentText`), dashed 1.5-pt `appBorder`; at AX sizes 2 columns |
| Hint / notice | `info.circle` hint `.footnote subtleText`; notice `exclamationmark.triangle` + text, `warning` on `warningSurface` rounded (calm recoverable pattern, never red) |
| Send | Single primary action, `PrimaryButtonStyle`, full width, min 50 pt, pinned in bottom safe-area inset over `appBackground` |
| Sending | Centered; `ProgressView` linear `appAccentStrong`; texts `.headline` / `.subheadline.monospacedDigit()` |
| Failure | Calm note (same as notice style) above Retry; no red |
| Success | 64-pt `masterySurface` tile with `mastery` `checkmark`; `.title3.bold`; body `subtleText`; Done primary |
| Motion | Phase changes `.animation(reduceMotion ? nil : .snappy, value: phase)`; tile insert/remove `.transition(.scale.combined(with: .opacity))` → `.opacity` under Reduce Motion |
| Haptics | `.sensoryFeedback(.success)` on sent only; `.warning` on video-too-large notice |
| Dark mode / contrast | Only existing token pairs (already checked in DESIGN.md); no new colour pairs |

Copy (en / ru):

| Key (en) | ru |
|---|---|
| Support | Поддержка |
| Feedback | Обратная связь |
| Bug, idea or wrong translation | Ошибка, идея или неточный перевод |
| Privacy policy | Политика конфиденциальности |
| Opens in Safari | Откроется в Safari |
| Topic | Тема |
| Bug / Idea / Translation / Other | Ошибка / Идея / Перевод / Другое |
| Message | Сообщение |
| What happened or what could be better? | Что случилось или что улучшить? |
| %lld / 2000 | %lld / 2000 |
| Screenshots and video | Скриншоты и видео |
| Add | Добавить |
| Remove attachment | Удалить вложение |
| Video, %@ | Видео, %@ |
| Screenshot %lld | Скриншот %lld |
| Up to 5 screenshots and 1 video up to 5 MB | До 5 скриншотов и 1 видео до 5 МБ |
| Screenshots: 5 of 5. You can add 1 video | Скриншоты: 5 из 5. Можно добавить 1 видео |
| Attachment limit reached | Достигнут лимит вложений |
| Video is larger than 5 MB — pick a shorter clip | Видео больше 5 МБ — выберите ролик короче |
| Some items were not added: limit is 5 screenshots and 1 video | Часть файлов не добавлена: лимит — 5 скриншотов и 1 видео |
| Could not add this item | Не удалось добавить файл |
| Send | Отправить |
| Sending… | Отправляем… |
| Uploaded %lld of %lld | Загружено %lld из %lld |
| This message can't be sent. Shorten or change it and try again. | Это сообщение нельзя отправить. Сократите или измените его и попробуйте снова. |
| Couldn't send. Check your connection — your text and files are kept. | Не удалось отправить. Проверьте интернет — текст и файлы сохранены. |
| Retry | Повторить |
| Thank you! | Спасибо! |
| We received your message. | Мы получили сообщение. |
| We received your message and %lld files. (plural) | one: …и %lld файл. few: …и %lld файла. many/other: …и %lld файлов. |
| Sign in to send feedback | Войдите, чтобы отправить отзыв |
| Your words stay on this device. | Слова останутся на устройстве. |
| Cancel / Close / Done | existing catalog entries |

## Reuse

- `SignInButtons`, `AuthErrorLine`, `ChipStyle`, `PrimaryButtonStyle`, `cardStyle()`, `AppSpacing`/`AppRadius`,
  colour tokens; AccountView's section header/divider/calm-note patterns (extract `calmNote` to a shared
  helper only if FeedbackView needs it verbatim; otherwise copy its 10 lines — prefer moving it to
  `Views/Components/CalmNote.swift` since two screens now use it).
- `SupabaseClientProvider` (one client), `AuthStore` for user id and sign-in, `AppLogging` and existing log keys,
  `WorkspaceStore.active?.pair` for the pair codes, `UITestLaunchConfiguration` pattern for the new key,
  `SupabaseLogUploader` as the reference for error mapping.

## Data compatibility

- No SwiftData model changes; the draft is in-memory only (session scope, by requirement). No local data is
  touched; sign-out clears only the feedback draft.
- Server: new table and bucket only; existing tables untouched. `on delete cascade` from `auth.users`
  removes feedback rows on account deletion. Storage objects are not cascaded, so the `delete-account`
  Edge Function removes them first (see Edge Function).

## Verification

Unit tests (`RememberTests`, scheme `RememberUnitTests`):

- `FeedbackDraftTests`: message clamp at 2000 **scalars**; parity test: for ASCII, Cyrillic, a flag emoji
  (2 scalars), a ZWJ family emoji and combining accents, `messageLength == unicodeScalars.count`, and the clamp
  never exceeds 2000 scalars nor splits a `Character` (`supabase/tests/feedback.sql` asserts `char_length` of the
  same strings equals their scalar count, and 2000 passes / 2001 fails), `canSend`
  false for blank/whitespace; add 5 images ok, 6th `.overLimit`; one video ok, second `.overLimit`;
  `videoTooLarge` not added; remove frees a slot; `slots()` maps images 1…n and video to 6 after removals.
- `FeedbackMediaProcessorTests`: a generated 4000×3000 JPEG with GPS + EXIF dictionaries → output ≤ 2048
  px long side, UTType JPEG, `CGImageSourceCopyPropertiesAtIndex` has no `{GPS}` and no `{Exif}` maker data;
  PNG input becomes JPEG; unreadable data throws; video file of 5 MB + 1 byte → `videoTooLarge`, exactly 5 MB ok,
  `.mov` → `video/quicktime`/`mov`.
- `FeedbackContextTests`: keys exactly as AC-11, all values ASCII ≤ 32 chars, pair absent when nil; encoded JSON
  ≤ 1024 bytes.
- `FeedbackStoreTests` (with `StaticFeedbackBackend` + `AppLogSpy`): happy path call order create → uploads
  (slots, paths' feedback id equal) → complete, phase `.sent(n)`, `feedback.sent` with category/count and no
  string values except category; failure at upload 2 of 3 → `.failed`, retry does not re-create, uploads only
  missing slots, completes; `alreadyExists` counts as uploaded; failure at complete → retry calls only complete;
  edit after failure → new feedback id; `rejectAt: .create` → `.rejected`, no retry, edit → `.editing`;
  **signedOut during send**: continuation-gated stub suspends in upload, `signedOut()` → draft empty, phase
  `.editing`; releasing the stub then causes no `complete` call, no state change and no `feedback.sent`; `signedOut()` and `finish()` reset; send ignored while sending or blank;
  `feedback.failed` operation values.
- `SupportLinksTests`: `ru` → `/ru/privacy.html`; `en`, `de`, nil → `/privacy.html`.
- `UITestLaunchConfigurationTests`: `UITEST_FEEDBACK` parse (known, unknown throws, implies fixture `empty`).
- `SupabaseFeedbackBackendTests` (contract, no network): `classifyStorage` — "409" → alreadyExists, "abc"/nil with a neutral message → nil, message
  "The resource already exists"/"Duplicate" → alreadyExists, 400/413/500/nil → nil; `classifyPostgrest` —
  `23514` → rejected, `23505` → success marker, others → nil; insert body keys are exactly
  `id, category, message, context, attachment_count` (never `user_id`/`status`), object path format matches
  the policy regex (lowercase).
- `AppLogTests`: new events pass the event-name regex.

E2E (`RememberUITests/FeedbackFlowTests.swift`, `final class FeedbackFlowTests: E2ETestCase`, catch-all
`dictionary` shard; extend `E2ETestCase.launch` with `feedback: FeedbackState? = nil` → `UITEST_FEEDBACK`):

All tests pass `language: .english` explicitly (the default is `.russian`), so visible-text
assertions use the en strings.

1. `testSignInFromFeedbackKeepsSheetOpen` — `launch(.empty, language: .english)` (signed out), open Account,
   tap `supportFeedbackRow`, assert `feedbackSignIn` exists, tap the Apple button (StaticAuthBackend signs in),
   assert `feedbackSheet` still exists and `feedbackSend` appears.
2. `testSendFeedbackShowsThanks` — `launch(.empty, auth: .signedIn, language: .english)`, open Account → Feedback, assert
   `feedbackSend` disabled, tap `feedbackCategory_idea`, type ASCII into `feedbackMessage`, assert counter label
   and `feedbackSend` enabled, tap Send, wait `feedbackThanks`, tap `feedbackDone`, assert sheet gone.
3. `testFullScreenshotsShowLimitAndRemoveFreesSlot` — `launch(.empty, auth: .signedIn, feedback: .fullImages, language: .english)`,
   open Feedback, assert `feedbackLimitHint` label is the en text "Screenshots: 5 of 5. You can add 1 video" (visible text is what is checked), tap
   one `feedbackRemoveAttachment`, assert hint returns to the default text.
4. `testFailedSendKeepsDraftAndRetrySends` — `auth: .signedIn, feedback: .failsOnce, language: .english` (first `createFeedback` throws; no
   attachments needed), type message, Send, wait `feedbackFailure`,
   assert message still present, tap `feedbackSend` (Retry), wait `feedbackThanks`.
Also add to `AccountFlowTests` nothing (privacy row opens Safari; checked by unit test + manual). Picking
from the real Photos picker is not automated (out-of-process, flaky) — manual check.
Run locally: `-scheme RememberE2E -only-testing:RememberUITests/FeedbackFlowTests`, plus
`AccountFlowTests` (Account layout changed). `bash .github/scripts/check-e2e-shards.sh`.

DB: `scripts/test-db.sh` in `postgres:17` Docker (memory: never skip). Then apply the migration to Supabase
(MCP `apply_migration`, same file name), run `get_advisors` security and performance, fix any finding with a
new migration; verify the bucket config in the dashboard SQL.

Build: `xcodegen generate`; `xcodebuild -scheme Remember … build` zero warnings;
`scripts/check-localization.sh <DerivedData>`; `scripts/check-secrets.sh`; unit tests with
`-parallel-testing-enabled NO`. Restore `InfoPlist.xcstrings` if Xcode rewrites it (memory).

Edge Function: `deno check supabase/functions/delete-account/index.ts`; if the function has tests, add
pagination (2 pages) and error-aborts-before-deleteUser cases with a stubbed client.

Docs: `docs/architecture.md` — Account deletion paragraph (feedback objects removed before `deleteUser`,
errors abort), Backend row (add `SupabaseFeedbackBackend.swift`), Account row (Support section,
FeedbackStore, draft lifetime), Backend Readiness (table `feedback`, bucket `feedback`, completion trigger,
slot naming), Privacy (new data types), E2E class list, UI-test key `UITEST_FEEDBACK`.
`.codex/plans/feedback-todo.md` — tick task 2 with branch/PR/plan link.

Manual checks (device): real upload end-to-end (row + objects in dashboard, status `complete`); HEIC photo
from Photos → JPEG ≤ 2048 px without GPS (download from dashboard, `mdls`/`exiftool`); short `.mov` video
uploads, > 5 MB video shows the warning; airplane mode mid-upload → failure → Retry uploads only missing
files (object list); swipe-dismiss during send is blocked, swipe-dismiss while editing keeps the draft;
duplicate upload: after a slot uploaded, force a retry of the same slot (debug breakpoint skipping
the `uploadedSlots` insert) → 409 treated as uploaded, row completes; account deletion with feedback files →
`feedback/<uid>/` empty in the dashboard and the user gone; deletion with Storage failing (local `supabase
functions serve` with a wrong bucket) → 500, user still exists; Privacy row opens Safari with the ru page in Russian UI; VoiceOver walk-through; AX5 layout; dark mode;
Reduce Motion.

## Risks

- **Storage stub fidelity**: CI tests policies against a stub of `storage.objects`; real Supabase adds the
  Storage API layer (owner, size and MIME checks). Mitigation: the manual device upload and a dashboard
  check that the policies exist on `storage.objects` after applying; size/MIME limits are bucket config,
  asserted by the DB test and enforced by the Storage API (not testable in plain Postgres).
- **Migration privileges on Supabase**: creating policies on `storage.objects` and inserting into
  `storage.buckets` from a migration works via `apply_migration` (role `postgres`); if denied, create the
  bucket in the dashboard with the same settings and keep only the policies in SQL (record in the plan).
- **Trigger as invoker** reads `storage.objects` through the caller's select policy — correct only while the
  select policy covers the caller's own folder; the DB test covers the count check.
- **PhotosPicker transfer** of large/iCloud videos can be slow or fail; loading shows a placeholder tile and
  failures become the "Could not add this item" notice.
- **Deletion coupling**: a Storage outage now blocks account deletion (by design, so no files are orphaned);
  the user sees the existing retryable failure.
- **Abuse/spam**: no rate limit (D11); 5 MB × 6 files per row.
- **Orphans**: a failed session leaves `pending` rows and partial objects; harmless, visible as pending (D12).

## Open decisions

None.

## Approval

2026-12-04: approved by user.
