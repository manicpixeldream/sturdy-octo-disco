# v2 — Firebase and Firestore

**Status:** FlutterFire bootstrap, email Auth + team invites, and the Firestore read path are implemented. Firebase setup and browser smoke are pending. Shared writes are implemented in code and await rollout. Offline reads are enabled for a workspace opened online. Live device smoke is pending.

**Purpose:** Accounts, shared team data, real-time sync, external file links, and in-app notices.

Root roadmap: [`plan.md`](../../plan.md).

## Goal

Replace browser-local mock data with Firebase so teammates share cases, tasks, chat, and readiness in real time, with Auth, security rules, external file links, and in-app notices.

Gavel runs on the free Spark plan. [Firebase’s Standard edition Firestore pricing](https://firebase.google.com/pricing) lists 50,000 document reads, 20,000 writes, and 20,000 deletes per day, plus 1 GiB of stored data and 10 GiB of monthly egress. Keep listeners scoped to the active team and case and reuse loaded data to conserve reads.

## Non-goals

- No live ChatGPT / OpenAI (v4). Keep `ResearchService` / `CaseBriefService` mocks until then, or leave stubs behind the same interfaces.
- No full hardware release gate (v3). CI unsigned iOS build continues; physical device smoke is v3.
- No coach/judge/scrimmage product expansions (v5).

## Prerequisites

- v1.0 alpha finishing or complete: stable repository/service interfaces and `toMap`/`fromMap` shapes.
- The iOS bundle ID and Android application ID are both `com.manicpixeldream.gavel`.
- Firebase project access; FlutterFire CLI available.
- iOS deployment target remains 15.0+ (meets Firebase minimum).

## Bootstrap progress

- [x] Installed and verified Firebase CLI 15.36.0 and FlutterFire CLI 1.5.0.
- [x] Added and locked the Core, Auth, Cloud Firestore, and Storage Flutter plugins.
- [x] Set the iOS and Android app display name to Gavel.
- [x] Sign in with `firebase login` and select `gavel-21e6a`.
- [x] Apply `com.manicpixeldream.gavel` to the iOS Runner and Android app.
- [x] Register iOS, Android, and web with FlutterFire and initialize Firebase from the generated options at startup.

FlutterFire is installed in the Dart pub cache. To refresh generated settings
with Flutter 3.50.0 on PATH, run this command from the app repository.

```sh
dart pub global run flutterfire_cli:flutterfire configure \
  --project=gavel-21e6a --platforms=ios,android,web \
  --ios-bundle-id=com.manicpixeldream.gavel \
  --android-package-name=com.manicpixeldream.gavel
```

## Architecture / swap-in strategy

v1 already routes UI → controllers → **interfaces** → mocks. v2 adds implementations that satisfy those interfaces:

- Add `Firestore*Repository` (and Auth-backed session) using streams for live updates.
- Wire providers to Firestore impls in production; keep mocks for unit tests and local demos.
- Keep an already authorized workspace readable from the Firestore cache during a connection interruption.
- Team chat, task queues, and readiness sync across teammates’ devices.

### Data model (maps from v1 `toMap`/`fromMap`)

- `teams/{teamId}` stores `activeCaseId` and has `members`, `cases`, `tasks`, `sessions`, and `chat` subcollections.
- The active case document has `exhibits`, `witnesses`, `affidavits`, `stipulations`, `timingRules`, and `brief/current`. Research builds its sample source catalogue from the case materials.
- Record document IDs match model IDs. Chat records carry `caseId`. Roster IDs and the IDs referenced by task assignees and practice participants match Firebase Auth UIDs for real members.
- Administrators configure trial roles under `teams/{teamId}/cases/{caseId}/roles`, with one to three responsibilities per role. They set the optional `teamRole` field on roster entries to `captain` or `coach` to grant assignment authority. Members cannot edit roster permissions.
- A role assignment fills the role's `assigneeId` and creates the exact responsibility tasks in one transaction. A practice follow-up stores its `sessionId` and links to that session's agenda.

### Auth model

- Accounts can use verified email/password or Google sign-in on the web. Google uses the same team invite and membership checks. Native apps use email/password.
- New clients write one request per account and team at `teamMemberships/{uid}~{teamId}`. The account can list its own requests, and captains can manage requests for their current team. An invite creates a request. A captain approves it by adding the applicant to that team’s roster. Legacy `memberships/{uid}` records continue to work during rollout, including requests created by older builds.
- Firebase Auth and a server-confirmed membership gate the normal web, iOS, and Android entry points. Demo builds use the original Welcome flow. The shared workspace reads Firestore data. Private draft storage remains scoped to account and team in the browser.

## Ordered iterations

Suggested tags: `v2.1`, `v2.2`, … (or keep working on a `v2` branch until a release tag).

1. **Bundle ID and FlutterFire bootstrap** — complete. The app initializes Firebase on web, iOS, and Android. The guest demo continues to use demo repositories.

2. **Auth + team invite** — implemented.
   Account creation, sign-in, email verification, password reset, invite redemption, membership restoration, and sign-out. Cloud setup and browser smoke remain on the checklist.

3. **Firestore repositories (read path)** — implemented.
   Signed-in members read their team's case, roster, task status, practice schedule, and active-case chat history via Firestore subscriptions. The case brief and packet materials update from Firestore. Private drafts stay local. An administrator can seed State v. Harmon for one team using the commands below.

4. **Write path + real-time UX** — in progress.
   Task completion, shared chat, captain/coach role assignments, and participant
   follow-ups are implemented. Task snapshots update shared readiness.
   Transactions require a connection. An already authorized workspace can display cached data with a connection notice.

5. **External case and exhibit links**
   Captains and coaches add exhibits and manage optional HTTPS links to case packets and exhibit files. Keep files in the team’s existing service (such as Google Drive). Firestore holds only the links. The file’s own sharing settings determine who can open it.

6. **Security rules**  
   Only team members read/write their team; only captain/coach assign roles. Test with Firebase Emulator Suite.

7. **In-app notices**
   Show new role assignments, new chat messages, and upcoming practice using the data the app already loads. Automatic push delivery needs a trusted server to send messages. Push is outside this slice. See the [implementation plan](v2-spark-notices.md).

## Auth + team invite checklist

- [x] Add Firebase Auth and membership gates on web, iOS, and Android.
- [x] Enforce verified email, valid invites, and one request per account and team in Firestore rules.
- [x] Keep the guest demo and isolate account workspace storage.
- [x] Add account widget coverage and Firestore emulator rules tests.
- [x] `flutter analyze` passes.
- [x] `flutter test` passes (267 tests).
- [x] Production web build passes.
- [x] Firestore emulator rules tests pass.
- [x] Enable Email/Password and Google Auth in the Firebase project and authorize localhost.
- [ ] Provision Firestore and test invites, and deploy the reviewed rules to the target project.
- [ ] Complete manual Auth smoke in Edge or Chrome.
- [x] Commit the implementation.
- [ ] Tag after manual verification.

### Firebase setup and manual smoke

Enable Email/Password in Firebase Authentication. For web Google sign-in, enable
Google under **Authentication → Sign-in method**, set Gavel's public display
name and support email, and add the web app's domain under **Authorized
domains**. Add `localhost` if you need to test with Flutter locally.

The default Firestore database was created in `nam5` on December 5, 2026.
The live acceptance checklist still requires test accounts and a seeded or
captain-created team. A successful Google sign-in only verifies the Auth step.

Set up Firestore and review
`firestore.rules` against the project's existing rules before deploying it. Using
the Firebase console or Admin SDK, create a document at `teams/{teamId}` and
another at `teamInvites/{code}` with `teamId` (string), `active` (boolean), and
`expiresAt` (Firestore timestamp). Use a random URL-safe code of 24–64 characters
(for example, `openssl rand -hex 16`). The code is reusable until it expires or
an administrator disables it. For access removal, disable the invite used and
delete the membership. The client has no invite administration UI.

1. In an incognito window, open a workspace URL. Create an account, send and
   open the verification email, then select **I verified my email**.
2. Try an invalid invite, then a valid one. Check that only the valid invite
   creates a team request. Confirm the workspace opens after roster approval.
3. Reload to confirm membership persists. Sign out from Profile and sign in
   again. Check that a different account cannot see the first account's
   browser drafts.
4. Request a password reset, follow the email link, and sign in with the new
   password.

Run the rules tests in an isolated project with Node.js, Java 21, and Firebase CLI:

```sh
npm ci --prefix firestore_test
firebase emulators:exec --project demo-gavel --only firestore "npm --prefix firestore_test test"
```

## Firestore read checklist

- [x] Connect case, roster, tasks, practice schedule, and chat to Firestore reads.
- [x] Limit reads to the signed-in member's own team.
- [x] Keep the guest demo and browser-local drafts.
- [x] Verify the Harmon seed import and team access rules in the emulator (62 seed records, two rules tests).
- [x] Run Flutter analysis, tests (268 passed), and a production web build.
- [ ] Deploy the reviewed rules and seed the target team.
- [ ] Complete manual browser smoke with a seeded team.

### Seed and verify a team

Create the test account in Firebase Auth and note its UID. Export the fictional
case and map the demo user's assignments to that UID. Then run the import with
Firestore administrator Application Default Credentials. Use a fresh test team
or a team that has no Harmon records. The import sets its active case and creates
the seed records in one commit. It aborts if any seed record already exists. The export
includes trial roles and gives the supplied test account captain authority in
the sample roster.

```sh
flutter test tool/export_harmon.dart \
  --dart-define=HARMON_OUTPUT=/tmp/gavel-harmon.json \
  --dart-define=HARMON_MEMBER_UID=YOUR_TEST_USER_UID
node tool/import_harmon.mjs YOUR_FIREBASE_PROJECT YOUR_TEAM_ID /tmp/gavel-harmon.json
```

1. Sign in with a verified account and redeem an invite for the seeded team.
2. Check that Case shows Harmon, Team shows the roster, Profile shows the mapped
   tasks, and Practice Schedule and Team Chat show imported records.
3. Change a task title or status in the Firebase console. Confirm it updates in
   Gavel without a reload. Use Profile to complete or reopen a task assigned to your account.
4. Sign in as a member of a different team and confirm the Harmon data is unavailable.

## Shared write checklist

- [x] Let verified team members complete or reopen their own tasks. Rules allow only the completion field to change.
- [x] Keep task status and readiness in sync through Firestore snapshots.
- [x] Preserve the previous task state on a failed write and offer retry.
- [x] Verify task writes with Flutter analysis, 270 Flutter tests, and three Firestore rules tests.
- [ ] Deploy the reviewed rules and check task completion across two signed-in team accounts.
- [x] Let rostered members send messages with task and exhibit links in their team's active case.
- [x] Preserve failed drafts and retry the same message ID. Confirmed chat messages use the server timestamp.
- [x] Verify shared sends with Flutter analysis, 271 Flutter tests, the production web build, and four Firestore rules tests.
- [ ] Deploy the reviewed rules and check sending and receiving across two team accounts.
- [x] Let captains and coaches assign a role and create all responsibility tasks atomically.
- [x] Let rostered participants assign practice follow-ups to fellow participants and keep the draft on failure.
- [x] Verify role assignments and follow-ups with Flutter analysis, 276 Flutter tests, the web build, and seven emulator rules tests. The Harmon seed imported 76 records.
- [ ] Deploy the reviewed rules and verify assignments and follow-ups across two signed-in team accounts.
- [x] Configure Firestore disk persistence on iOS and Android and keep web team data in memory. Hold the active workspace open on cached snapshots after server confirmation.
- [ ] Smoke test offline reads and reconnect on a configured team and a physical device.

### Offline smoke

1. Sign in online and open Case, Team, and Profile for a seeded team. Turn off
   the connection while Gavel stays open. Check that recently viewed data is
   still readable and the cached-data notice appears when Firestore detects the interruption.
2. Try completing an assigned task or sending a message. Check that it is not
   shown as confirmed, and that a failed write can be retried after reconnecting.
3. Reconnect and confirm the notice clears. Use a second signed-in team account
   to verify that a retried write appears only once.
4. Reload or sign out while offline. Confirm cached membership does not admit
   anyone to a team. On reconnect, a server-confirmed removal closes the workspace.

Only records already cached are available during an interruption. Web uses an
in-memory team cache. Native uses Firestore disk persistence. A new app session
still needs a server-confirmed membership before it opens a shared workspace.

## Live database acceptance checklist

Run this checklist against a dedicated test team. External file links and in-app notices are separate v2 slices.

### Prepare the test environment

- [x] Confirm the default Firestore database exists in `gavel-21e6a` in `nam5`.
- [ ] Run Flutter analysis, the Flutter test suite, and the Firestore emulator
  rules suite. Deploy `firestore.rules` to that project and confirm the rules
  release in the console.
- [ ] Create two verified test accounts. Seed a fresh test team with both UIDs
  using the export below. Confirm the captain's roster entry has
  `teamRole: captain`, the teammate has no elevated role, and both UIDs are
  present in the seeded schedule and task records.
- [ ] Create a short-lived invite for the test team. Use separate browser
  profiles for the captain, teammate, and an outsider or second-team account.

```sh
flutter test tool/export_harmon.dart \
  --dart-define=HARMON_OUTPUT=/tmp/gavel-harmon.json \
  --dart-define=HARMON_MEMBER_UID=CAPTAIN_AUTH_UID \
  --dart-define=HARMON_TEAMMATE_UID=TEAMMATE_AUTH_UID
node tool/import_harmon.mjs gavel-21e6a TEST_TEAM_ID /tmp/gavel-harmon.json
```

### Verify permissions and behavior

- [ ] Sign in with email and with Google on the web. An unverified email
  cannot join. Wrong, expired, and disabled invites fail. A valid invite
  creates exactly one membership with the correct team ID.
- [ ] Reload and sign out/in. Membership restores after sign-in, and the
  second account cannot see the first account's private drafts.
- [ ] Compare Case, Research, Team, Profile, Schedule, and Chat with the
  seeded data. Edit an exhibit and a case brief in Firestore and see the
  change appear without reloading.
- [ ] Complete and reopen an assigned task. Check Firestore's `isDone` and
  the readiness percentage in both profiles. Verify a teammate cannot change
  someone else's task.
- [ ] Send a text message and a message with task and exhibit links. Verify
  receipt and working links in the second profile, a server timestamp in
  Firestore, and one message when retrying a failed send.
- [ ] Assign a trial role as captain. Confirm the role and all its unfinished
  responsibility tasks appear together. A regular member cannot assign the
  role, and simultaneous attempts cannot assign it twice.
- [ ] Create a practice follow-up for another participant. Verify the due
  date, agenda link, and recipient's checklist. A non-participant cannot
  create or receive the follow-up.
- [ ] Verify that an outsider or member of a separate team cannot access
  this team's records. Run the emulator denial tests for direct unauthorized
  writes, forged chat authors, and partial role assignments.
- [ ] Run the offline smoke steps above. Revoke the test member's access by
  disabling the invite and removing the membership. Confirm the open
  workspace closes when the server update arrives.
- [ ] Record results by platform and account. Disable the invite and remove
  temporary test access after verification.

## Captain onboarding smoke

- Sign in with a new verified account, choose **Team captain**, create a team
  with a case and trial date, and confirm the app opens the team's workspace.
  Open **Team → Captain dashboard** and check the captain's roster entry.
- Create an invite, copy its link, and open it in another browser profile.
  After signing in and verifying, check that the link automatically submits a
  request. Separately paste a link or code into **Join your team**. Confirm
  the workspace stays closed while approval is pending.
- Refresh the team's invites and requests on the dashboard, accept the
  applicant, and check that the member's workspace opens. Decline another
  applicant and verify that their request disappears. Deactivate the invite
  and verify that it cannot be redeemed again.
- On a device with a messaging app, use **Text** to open the SMS composer
  and check that the link is in the draft. Open it on a second device using
  your deployed app URL. If building the app on localhost, specify a deployed
  URL with `--dart-define=GAVEL_INVITE_URL=https://YOUR_APP_HOST/` before
  sharing across devices. The app does not send the message.

## Done checklist (per slice)

- [ ] `flutter analyze` passes
- [ ] `flutter test` passes (fakes/mocks for Firebase where needed)
- [ ] Manual smoke in Edge/Chrome for web Auth/data paths touched by the slice
- [ ] Emulator or rules tests updated when rules/repos change
- [ ] Commit; tag when the slice is reviewable

## Testing notes

- Unit tests: `fake_cloud_firestore`, `firebase_auth_mocks` (or project equivalents).
- CI: run integration tests against Firebase emulators when added.
- Do not put secrets in the repo; use FlutterFire / CI secrets for config that must not be committed.

## Risks / ordering notes (v2 ↔ v3)

- **Bundle ID first.** Finalize iOS bundle ID and Android `applicationId` before or in slice 1. v3 device installs and push certs assume that ID is stable.
- Original plan put device Beta before Firebase for this reason; the roadmap now does Firebase next, so the ID work moves into v2 prerequisites/slice 1 instead of waiting for v3.
- Avoid changing application IDs between FlutterFire configure (v2) and App Store / Play device testing (v3).
- Validate in-app notices on devices after the v2 notice slice is implemented.
- Keep OpenAI keys out of the client; live AI is deferred in v4 pending a Spark-compatible design.
