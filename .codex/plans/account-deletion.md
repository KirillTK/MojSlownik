# In-app account deletion (LITE)

Branch `feature/account-deletion`, base `4226e05`. Tracker: `.codex/plans/feedback-todo.md` › MVP item 1
(App Store guideline 5.1.1(v)). User decisions 2026-12-03 are in the task; this plan implements them.

## Goal

A signed-in user can delete their account from Account: the server deletes the auth user and, by
cascade, every synced row (workspaces, folders, words, word_folders, review_logs, app_logs). The words
stay on this iPhone, the app continues signed out (local-only), and a later sign-in (any account) starts
like a first sign-in: auto-link, no "Merge dictionaries" prompt, local words uploaded to the new
account. Offline/server failure keeps the account and offers a retry. Sign in with Apple token
revocation is a follow-up (needs the Apple `.p8` key), not part of this change.

## Acceptance criteria

- AC-1 Account (signed in) shows a "Delete account" / «Удалить аккаунт» row below "Sign out"
  (id `deleteAccountButton`, red destructive text). Signed out: no row.
- AC-2 Tapping it opens a `confirmationDialog` «Удалить аккаунт?» with the message (en + ru) that the
  account and all synced data are deleted from the server permanently, words stay on this iPhone and the
  app continues without an account; actions «Удалить навсегда» (destructive) and «Отмена».
- AC-3 While the request runs: the row shows a `ProgressView` (VoiceOver «Удаляем аккаунт»), sign-in/out
  and delete are disabled, the sheet cannot be swiped away; no sync cycle runs.
- AC-4 Success: the sheet stays open in the signed-out state with the calm notice «Аккаунт удалён. Слова
  остались на этом iPhone.» (id `accountDeletedNotice`, also announced to VoiceOver); after «Готово» the
  dictionary shows the same words as before. No final sync, no log flush runs for the deleted account.
- AC-5 Success resets `sync.v1` to `SyncState()` (no `linkedAccountID`, cursors, `heldIDs`,
  `lastSyncedAt`, `linkedAt`). The next sign-in links automatically (no `accountMismatch`) and uploads the
  local words (existing `prepareLink` path). No local Word/Folder/Membership is deleted or modified by the
  deletion itself.
- AC-6 Failure (offline, 4xx/5xx, relay error): still signed in, account card and sync card unchanged,
  calm `AuthErrorLine` «Не удалось удалить аккаунт. Ничего не изменилось — проверьте подключение и
  попробуйте ещё раз.»; the "Delete account" row stays enabled (= retry); sync resumes for the account.
  Logged as `auth.failed` with `operation=delete_account` and error domain/code only.
- AC-7 Edge Function `delete-account`: POST only; no/invalid bearer token → 401 and nothing deleted;
  valid user JWT → that user (and only that user) is hard-deleted; an already-deleted user → 200
  (idempotent retry). The service-role key is read only from the function's environment.
- AC-8 Migration drops `private.words_backup_20261121` / `private.folders_backup_20261121`; a rolled-back
  DB test proves deleting an `auth.users` row removes all of that user's rows in every public table and
  leaves another user's rows intact.
- AC-9 en + ru strings for every new copy; `check-localization.sh`, `check-secrets.sh`, `test-db.sh` pass.

## Changes by file

### Server

1. **New `supabase/functions/delete-account/index.ts`** (Deno). Exact behavior:
   ```ts
   import { createClient } from "jsr:@supabase/supabase-js@2.<x.y>"; // pin the latest exact 2.x at implementation
   // json(status, body) helper with Content-Type: application/json
   Deno.serve(async (req) => {
     if (req.method !== "POST") return json(405, { error: "method_not_allowed" });
     const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
     if (!token) return json(401, { error: "unauthorized" });
     const url = Deno.env.get("SUPABASE_URL"), key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
     if (!url || !key) return json(500, { error: "misconfigured" });
     const admin = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
     const { data, error } = await admin.auth.getUser(token);        // server-validated JWT
     if (error) return error.code === "user_not_found" ? json(200, { deleted: true }) : json(401, { error: "unauthorized" });
     const { error: del } = await admin.auth.admin.deleteUser(data.user.id); // hard delete → FK cascades
     if (del && del.code !== "user_not_found") { console.error("delete_failed", del.status ?? 0); return json(500, { error: "delete_failed" }); }
     return json(200, { deleted: true });
   });
   ```
   - The user id comes only from the validated token, never from the request body (there is none).
   - Function logs carry no user id, email or token (status/code only, same spirit as AppLog).
   - `SUPABASE_URL` / `SUPABASE_SERVICE_ROLE_KEY` are injected by Supabase into hosted functions; nothing
     is set by hand and nothing is committed. Do not name variables in a way that matches
     `scripts/check-secrets.sh` (e.g. no `service_role_key = "<literal>"`).
   - Deployed with gateway `verify_jwt: true` (default) as defense in depth; `getUser` is the
     authoritative check.
2. **New migration `supabase/migrations/20261203120000_drop_workspace_backups.sql`**:
   `drop table private.words_backup_20261121, private.folders_backup_20261121;` with a header comment:
   one-off backups of the 2026-11-21 workspaces migration, superseded (workspaces have been in use since,
   app not in production); they have no FK to `auth.users`, so they would keep a deleted user's words
   forever. Schema `private` and `private.set_server_updated_at()` stay.
   **Decision (drop, not per-user delete):** the tables were created "until a later migration drops
   them"; a per-user delete would need the function to reach schema `private` (not exposed to the API),
   i.e. a new Postgres function callable by `service_role` or exposing the schema — extra surface
   (and AGENTS.md discourages SECURITY DEFINER in `public`) for data that has no further use. Requires the
   user's confirmation (Open decision 1).
3. **Delete `supabase/tests/workspaces_backup.sql`** (its header already says it goes with the drop
   migration). **New `supabase/tests/workspace_backups_dropped.sql`**: `to_regclass(...) is null` for both
   tables; `to_regprocedure('private.set_server_updated_at()') is not null`. Update the comment in
   `supabase/ci/seeds/20261121090000_language_workspaces.sql` that names `workspaces_backup.sql`.
4. **New `supabase/tests/account_deletion.sql`** (begin … rollback, as postgres): two `auth.users`
   (A, B); for each insert one workspace, folder, word, word_folder, review_log and app_log (copy valid
   row shapes from `workspaces_rls.sql`, `review_logs.sql`, `rls_app_logs.sql`); `delete from auth.users
   where id = A` (what `auth.admin.deleteUser` does); assert 0 rows for A in all six tables (proves the
   composite NO ACTION FKs between `word_folders`/`words`/`folders`/`workspaces` do not block the
   cascade) and B's six rows remain.
5. **`.gitignore`**: add `supabase/.env*` and `supabase/functions/.env*` (local function secrets for
   `supabase functions serve` must never be committed).

### Model / services

6. **`Services/Account/Auth.swift`**:
   - `AuthBackend` gains `func deleteAccount() async throws` (doc: deletes the signed-in account on the
     server; does not sign out locally).
   - `struct AccountDeletionFailure: Error, CustomNSError { static var errorDomain: String { "AccountDeletion" }; let errorCode: Int }`
     — HTTP status of a non-2xx answer, `0` for a relay error. Logged as domain/code only.
   - `StaticAuthBackend`: `init(account:failsSignIn:failsDeleteAccount: Bool = false)`;
     `deleteAccount()` throws `AccountDeletionFailure(errorCode: 503)` when `failsDeleteAccount`, else
     returns (the store's following `signOut()` publishes nil).
7. **`Backend/SupabaseAuthBackend.swift`**: `deleteAccount()` calls
   `provider.client.functions.invoke("delete-account")` (default POST; the client's fetch adds the
   session's bearer token and refreshes it first) and rethrows through
   `nonisolated static func deletionError(_ error: Error) -> Error`: `FunctionsError.httpError(code, _)`
   → `AccountDeletionFailure(errorCode: code)`, `.relayError` → `AccountDeletionFailure(errorCode: 0)`,
   anything else (URLError, AuthError) unchanged.
8. **`Services/Logging/AppLog.swift`**: `LogEvent.authAccountDeleted = "auth.account_deleted"`;
   `AppLogging` gains `func discardPending(accountID: UUID)` with a no-op default in the extension.
9. **`Services/Logging/AppLogQueue.swift`**: implement `discardPending(accountID:)`: remove entries whose
   `accountID` equals it, mark dirty, `persistNow()` (rows of a deleted account can never upload; they
   must not sit in the queue).

### Stores

10. **`Stores/AuthStore.swift`**:
    - `private(set) var isDeletingAccount = false`; `isBusy` includes it.
    - `private(set) var showsAccountDeletedNotice = false`; cleared by `dismissError()` and by any
      sign-in state change (where `errorMessage` is cleared).
    - Hooks (set in `AppResources`): `@ObservationIgnored var beforeAccountDeletion: (@MainActor () -> Void)?`
      and `@ObservationIgnored var afterAccountDeletion: (@MainActor (_ deleted: Bool) -> Void)?`.
    - `func deleteAccount() async`:
      ```
      guard !isBusy, let account else { return }
      errorMessage = nil; isDeletingAccount = true; defer { isDeletingAccount = false }
      beforeAccountDeletion?()
      do { try await backend.deleteAccount() } catch {
          afterAccountDeletion?(false)
          errorMessage = String(localized: "Couldn’t delete the account. Nothing was changed — check the connection and try again.")
          logger.log(.authFailed, error: error, [.operation: .name("delete_account")])
          return
      }
      afterAccountDeletion?(true)            // resets sync state while sync is suspended
      logger.discardPending(accountID: account.userID)
      do { try await backend.signOut() } catch { /* expected: the server session is gone; SDK cleared it locally */ }
      if state != .signedOut { state = .signedOut; onAccountChange?(nil) }   // deterministic; the stream's later nil is a no-op
      showsAccountDeletedNotice = true
      logger.log(.authAccountDeleted)        // after sign-out: not attributed to the deleted account
      ```
      No `logger.flush()` and no `beforeSignOut` (the final sync) on this path.
    - Cancellation (`AppLog.isCancellation`) is treated like any failure (account kept).
11. **`Stores/SyncStore.swift`**:
    - `@ObservationIgnored private var isSuspendedForAccountDeletion = false`; `canRun` returns false
      while it is set.
    - `func suspendForAccountDeletion()`: set the flag, `cancelRunning()`, `status = restingStatus()`
      if the status was `.syncing` (the cancelled cycle no longer updates it because the generation
      changed).
    - `func finishAccountDeletion(deleted: Bool)`: clear the flag; if `deleted`:
      `cancelRunning()`, `try? state.save(SyncState())` (encoding an empty state cannot fail), `account =
      nil`, `workspacePullFinished = false`, `lastFailure = nil`, `status = engine == nil ? .unavailable :
      .signedOut`; else `if let account { accountDidChange(account) }` (re-validates the link and starts an
      `.account` cycle).
    - No change to `SyncEngine`, `SwiftDataSyncStore`, `RemoteMergePolicy`: the next sign-in goes through
      `accountDidChange` → `linkedAccountID == nil` → `engine.link` → `prepareLink` (clean synced rows get
      the sentinel; the new account lacks them, so they push).
12. **`MojSlownikApp.swift` (`AppResources.init`)**: next to the existing hooks,
    `auth.beforeAccountDeletion = { [weak sync] in sync?.suspendForAccountDeletion() }` and
    `auth.afterAccountDeletion = { [weak sync] deleted in sync?.finishAccountDeletion(deleted: deleted) }`.
13. **`Services/UITestSupport/UITestLaunchConfiguration.swift`**: `UITestAuthState.deleteFailing`
    (signed in as `testAccount`, `deleteAccount` fails) →
    `StaticAuthBackend(account: .testAccount, failsDeleteAccount: true)`. No new fixture.

### Views

14. **`Views/Account/AccountView.swift`** (signed-in branch, after the "Sign out" button, before
    `AuthErrorLine`):
    - `@State private var confirmingDeletion = false`.
    - Button (same layout as Sign out: `.body.weight(.semibold)`, `frame(minHeight: 44)`) with label
      "Delete account", `.foregroundStyle(Color.appError)` (DESIGN.md: red is for destructive actions),
      `ProgressView` + `.accessibilityLabel("Deleting account")` while `auth.isDeletingAccount`,
      `.disabled(auth.isBusy)`, id `deleteAccountButton`, opens the dialog.
    - `.confirmationDialog("Delete account?", isPresented: $confirmingDeletion, titleVisibility: .visible)`
      with `Button("Delete permanently", role: .destructive) { Task { await auth.deleteAccount() } }`,
      `Button("Cancel", role: .cancel) {}`, message "Your account and all data synced to it will be
      permanently deleted from the server. Your words stay on this iPhone, and the app keeps working
      without an account." (Same pattern as the Merge dialog.)
    - Signed-out branch: below `AuthErrorLine()`, if `auth.showsAccountDeletedNotice`, the calm
      `info.circle` footnote (`calmNote` helper) "Account deleted. Your words stay on this iPhone."
      with id `accountDeletedNotice`.
    - `.interactiveDismissDisabled(auth.isDeletingAccount)` on the NavigationStack; the "Done" button
      is `.disabled(auth.isDeletingAccount)`.
    - `.onChange(of: auth.showsAccountDeletedNotice)` → when it becomes true post
      `AccessibilityNotification.Announcement` with the notice text.
    - The existing `.onDisappear { auth.dismissError() }` clears the notice too.
15. **`Resources/Localizable.xcstrings`**: en + ru for: "Delete account" «Удалить аккаунт»; "Delete
    account?" «Удалить аккаунт?»; "Delete permanently" «Удалить навсегда»; the dialog message «Аккаунт и
    все синхронизированные данные будут навсегда удалены с сервера. Слова останутся на этом iPhone, а
    приложение продолжит работать без аккаунта.»; "Deleting account" «Удаляем аккаунт»; "Account
    deleted. Your words stay on this iPhone." «Аккаунт удалён. Слова остались на этом iPhone.»; the error
    line (AC-6). "Cancel" already exists.

### Docs

16. **`DESIGN.md`** › Account sheet: the red "Удалить аккаунт" text row below "Выйти" (signed in only),
    the dialog, the busy state, the post-deletion calm notice.
17. **`docs/architecture.md`**: Account row (deletion flow and hooks); Sync › Linking ("Account deletion
    clears the link: the next sign-in links like a first sign-in"); Remote schema (backups dropped by
    `20261203120000`; new `supabase/functions/delete-account`, service role only from the function env,
    deploy/verify steps below; Apple token revocation is an open gap).
18. **`.codex/plans/feedback-todo.md`**: item 1 — mark account deletion done when merged; add a
    follow-up "Sign in with Apple token revocation on deletion (needs Apple .p8 key, REST
    `/auth/revoke`)".

## Verification

Unit tests (MojSlownikTests):
- `AuthStoreTests` (extend `ScriptedAuthBackend` with `deleteAccount` results and a call log):
  `testDeleteAccountSignsOutAndShowsNotice` (order: beforeAccountDeletion → backend.deleteAccount →
  afterAccountDeletion(true) → backend.signOut; state `.signedOut`; `onAccountChange(nil)` exactly once;
  no `flush`, no `beforeSignOut`; `discardPending(userID)`; `auth.account_deleted` logged);
  `testDeleteAccountFailureKeepsAccountAndLogsCodeOnly` (state signed in, `errorMessage` set,
  afterAccountDeletion(false), `auth.failed` with `operation=delete_account` and domain/code only,
  signOut not called); `testDeleteAccountSucceedsEvenIfServerSignOutFails`;
  `testDeleteAccountIgnoredWhenSignedOutOrBusy`; `testDeletedNoticeClearedOnDismiss`; extend
  `testUITestAuthStateParsing` / `testUITestBackendsMatchStates` with `deleteFailing`.
- `SyncStoreTests` (fakes from `SyncTestSupport.swift`): `testSuspendForAccountDeletionStopsCycles`
  (running cycle cancelled; `localDataChanged`, `syncNow`, `sceneDidBecomeActive` start nothing);
  `testFinishedDeletionResetsSyncStateAndNextSignInLinksAutomatically` (state == `SyncState()`, status
  `.signedOut`; then `accountDidChange(otherAccount)` → no `accountMismatch`, local words pushed, local
  word count unchanged); `testFailedDeletionResumesSyncForTheAccount` (state unchanged, a cycle runs).
- `AppLogQueueTests`: `testDiscardPendingRemovesOnlyThatAccountsRows` (+ persisted file reflects it).
- `SupabaseAdapterTests`: `testDeletionErrorMapping` (httpError 500 → `AccountDeletion`#500, relayError →
  #0, URLError unchanged).
- AppLogSpy: record `discardPending` calls.

E2E (`MojSlownikUITests/AccountFlowTests`, existing shard; fixtures reused, no new fixture):
- `E2ETestCase.AuthState` gains `deleteFailing`.
- `testDeleteAccountSignsOutAndKeepsWords`: `launch(.basicVocabulary, auth: .signedIn)`; «кот» visible;
  `openAccount()`; `waitForHittable(element("deleteAccountButton"))` (swipe up once only if not hittable)
  → tap; assert `app.staticTexts["Удалить аккаунт?"]`; tap `app.buttons["Удалить навсегда"]`; assert
  `accountDeletedNotice` exists, `signIn.apple` hittable, `accountCard` gone; «Готово»;
  `waitForDictionary()`; «кот» still visible.
- `testFailedAccountDeletionKeepsAccount`: `launch(.empty, auth: .deleteFailing)`; open; delete; confirm;
  `accountError` label contains «Не удалось удалить аккаунт»; `accountCard` exists;
  `waitForEnabled(element("deleteAccountButton"))`.
- In `testSignInWithGoogleClosesSheetThenSignOut` add `XCTAssertFalse(element("deleteAccountButton").exists)`
  in the signed-out part (no extra steps).
- All waits use `E2ETestCase.defaultTimeout` helpers; the dialog may render as a popover on iOS 26
  (query buttons by label, as SyncFlowTests does).

Build and checks:
- `xcodegen generate` (no new Swift files expected; run anyway if any are added), zero-warning build,
  `scripts/check-localization.sh <DerivedData>`, unit tests (MojSlownikUnitTests), E2E
  `-only-testing:MojSlownikUITests/AccountFlowTests` (MojSlownikE2E, one simulator, iOS 26 sim by id).
- `scripts/check-secrets.sh` (covers `supabase/functions` automatically: `git grep --untracked` over the
  repo); `scripts/test-db.sh` in Docker `postgres:17` (CI `backend-checks` runs it too).
- If Deno is available locally: `deno check supabase/functions/delete-account/index.ts`. CI gets no Deno
  job in this change (Open decision 4). `.github/scripts/e2e-needed.sh` treats the new paths as code
  (E2E runs) — no change needed.

Deploy (production project; ask the user before each step):
1. Supabase MCP `apply_migration` with name `drop_workspace_backups` and the file's SQL (or
   `supabase db push`), then `get_advisors` (security) and fix/report findings.
2. MCP `deploy_edge_function` name `delete-account`, file `index.ts`, `verify_jwt: true` (CLI
   alternative: `supabase functions deploy delete-account --project-ref <ref>`). No secrets to set.
3. Smoke: `curl -X POST <url>/functions/v1/delete-account` without auth → 401; with only the
   publishable key as `apikey` and no user JWT → 401; GET → 405 (or gateway 401).
4. Manual end-to-end with a throwaway Google account on the simulator/iPhone (Release-like build): sign
   in, add a word, sync, delete account → app signed out, words kept; MCP `execute_sql`:
   `select count(*) from auth.users where id = '<id>'` = 0 and 0 rows for that id in `workspaces`,
   `folders`, `words`, `word_folders`, `review_logs`, `app_logs`; `get_logs` (edge-function) shows 200.
   Sign in again with the same Google account → a new user id, no merge prompt, words uploaded.

Manual checks the implementer cannot run: steps 3–4 above, Apple sign-in deletion on a device,
VoiceOver announcement, the dialog on a physical iPhone.

## Risks

- **Lost response after a successful delete**: the client stays signed in with a dead account; a retry
  within the JWT lifetime hits the idempotent `user_not_found` → 200 path. If the token can no longer be
  refreshed, the SDK signs out by itself; the sync state is then not reset (the next sign-in shows the
  merge prompt once) — acceptable edge case. Implementer verifies the GoTrue error code string
  (`user_not_found`) during smoke test 4.
- **Gateway `verify_jwt` vs new JWT signing keys**: if the gateway rejects valid user tokens (401 before
  the function runs), redeploy with `verify_jwt: false`; `getUser` still authenticates every call.
- **Access tokens outlive the user** (Supabase): a stale JWT cannot write after deletion because every
  table's `user_id` FK to `auth.users` rejects inserts; the client drops its session immediately.
- **Drop of backups is irreversible**: gated on the user's confirmation (Open decision 1).
- **Concurrent cycle**: a push already in flight when deletion starts may fail against the deleted
  account; it is cancelled and its result ignored (generation check), no local data changes.
- **`auth.account_deleted` row** is queued unattributed and uploads with the next signed-in account
  (content-free; no ids).
- **Apple guideline**: Apple also expects Sign in with Apple token revocation; tracked as follow-up.

## Open decisions

1. **Drop the 2026-11-21 backup tables** (recommended; plan assumes yes). The original migration says
   they are dropped "after the user confirms the data". Alternative: keep them and add a per-user delete
   (needs a `service_role`-only function in `private`, more surface). Confirm before the migration is
   applied to the project.
2. **After success the sheet stays open** in the signed-out state with a calm notice (recommended:
   visible confirmation of what happened) vs closing the sheet automatically.
3. **Log the success event** `auth.account_deleted` (unattributed, uploads with a later account)
   vs not logging success at all.
4. **CI type-check for Edge Functions** (`deno check` job): not added now; propose as a follow-up if more
   functions appear.

## Plan review corrections (plan-reviewer, 2026-12-03; verdict: approve)

These override the matching items above.

1. Catalog path is `MojSlownik/Localizable.xcstrings` (not `Resources/`); reuse the existing "Cancel" key.
2. `AuthStore.signIn(with:)` and `signOut()` also clear `showsAccountDeletedNotice` (a cancelled sign-in
   after deletion must not keep the notice); extend `testDeletedNoticeClearedOnDismiss` with that case.
3. Call `discardPending(accountID:)` after the state becomes `.signedOut` (rows logged during
   `backend.signOut()` would otherwise stay attributed to the deleted account); log
   `auth.account_deleted` after that.
4. Disable the mismatch "Merge" button while deleting: `.disabled(auth.isDeletingAccount)`.
5. E2E: assert `accountCard` disappearance with `waitForNonExistence(timeout: E2ETestCase.defaultTimeout)`;
   new code uses `E2ETestCase.defaultTimeout`, never numeric timeouts; put
   `.accessibilityIdentifier("accountDeletedNotice")` on the `calmNote` call site.
6. Sign in with Apple token revocation stays a **release blocker** in feedback-todo.md (not an optional
   follow-up): App Review may reject account deletion for Apple accounts without it.

## Decisions (user 2026-12-03)

1. Drop the 2026-11-21 backup tables (new migration).
2. After success the sheet stays open, signed out, with a short notice: just "Account deleted." /
   «Аккаунт удалён.» (no extra sentence).
3. Log the success event `auth.account_deleted` (unattributed, after `discardPending`).
4. No `deno check` CI job now.

## Approval

2026-12-03: approved by user (with the Decisions above and the review corrections).
