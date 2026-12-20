# Gavel v2 acceptance record

Use the [live checklist](v2-firebase-firestore.md#live-database-acceptance-checklist) and [notices plan](v2-spark-notices.md). Keep test identities, invite codes, private links and credentials out of this file. Record the build commit, platform, account role, result and any failure for each run. Pending means unverified.

## Automated results

The notices implementation rebased onto main at `14ef7c9` passed Flutter analysis, 286 Flutter tests (including the team and account switch regression), all 10 Firestore emulator tests on Java 21, the Chrome Playwright reload workflow and the production web build. The Chrome workflow uses demo data. Live Firebase checks remain separate.

## Rollout

- Pushed main at `4cca61a`. Firebase CLI compiled and released the Firestore rules to `gavel-21e6a`. The deployed rules already matched, so Firebase skipped uploading a duplicate.
- The production build served the entry page and JavaScript with HTTP 200 on localhost. No authenticated browser result is implied.
- Firebase Rules API readback for the prior release showed an update time of `2026-12-20T03:14:43.166824Z`. The active rules matched `firestore.rules` at `4cca61a` byte for byte.
- **Pass** — Rules-only deployment to `gavel-21e6a` at `2026-12-20T03:29:47.376391Z` (Firebase Rules API release update time, UTC). The CLI compiled and released the existing rules without a duplicate upload. The released source matched `firestore.rules` at `4cca61a` byte for byte.

## Device build checks

At `4cca61a`, Flutter doctor reported no issues. The unsigned iOS release and debug APK passed in a local checkout outside iCloud. Both artifacts use `com.manicpixeldream.gavel`. CocoaPods found no Podfile because this workspace uses Swift Package Manager. Device execution is pending.

### iPhone sign-in retest

- **Fail** — On iPhone 15 Pro, build `4cca61a` omitted Google sign-in. The original implementation enabled the provider only on web.
- Added the iOS account picker and Firebase credential exchange. Analysis and 289 Flutter tests passed, including native token handoff, cancellation and missing-token handling.
- **Pass** — Signed iOS, production web and Android debug builds succeeded. The packaged iOS client and callback matched Firebase. Xcode installed and launched the update on the iPhone 15 Pro.
- **Pending** — On the updated iPhone build, choose Google, complete sign-in and verify the expected team opens. Sign out, cancel the Google picker and check that email sign-in remains usable.

## Seed verification

On gavel-21e6a the fresh Harmon Practice team was created in one commit of 77 records. Firestore readback confirmed that the verified account owns the team and holds the captain roster role, State v. Harmon is active, and the captain is assigned a task and included in practice. The seed maps four tasks and eight practices to the captain. A second real account and live app checks are pending.

## Live run

Build `4cca61a` on main. Record each observation below with its platform and role. Keep untested checks pending. If a check fails, retain its failure and add a separate retest result after the fix.

Use the production web build on localhost with three separate browser profiles. A is the captain, B is a regular member and C belongs to a different team. Use dedicated test accounts and a fresh test team. A seed includes roster entries, so use a separate unrostered applicant to check pending approval.

| Check | Platform and role | Result | Notes |
|---|---|---|---|
| Confirm the reviewed rules release on gavel-21e6a and the test team’s roles, tasks and schedule | Firebase API, A/B | Pending | Rules release passed. A owns the team and has captain access, four tasks and eight practices. No real B is on the roster. Verify B’s regular role, assigned task and practice after joining. |
| Verify email, Google login, reset, invalid and expired invites, one request per valid invite, reload and private draft isolation | Chrome A/B | Pending | |
| Create a team, share a short-lived invite, approve and decline requests, disable invite, verify captain dashboard per team and SMS draft | Chrome and phone | Pending | |
| Compare all six views with Harmon, observe live brief and exhibit edits, check HTTPS links and edit permissions | Chrome A/B | Pending | |
| Complete and reopen own tasks, compare readiness, deny another member’s edit | Chrome A/B | Pending | |
| Send text, task and exhibit links, verify timestamp and one copy after retry | Chrome A/B | Pending | |
| Check atomic role assignment, concurrent attempts, member denial and participant-only practice follow-ups with due date and agenda | Chrome A/B | Pending | |
| Open role, chat and upcoming practice notices, verify read and dismissal state, switch teams and accounts | Chrome A/B | Pending | |
| Verify team isolation and denial of outsider access | Chrome C | Pending | |
| Perform offline checks below and confirm revocation closes the workspace | Web and physical phone B, online observer A | Pending | |
| Disable test invites and remove temporary access | Firebase console | Pending | |

## Offline run

| Observation | Web B | Phone B | Notes from A and B |
|---|---|---|---|
| Cached views and warning | Pending | Pending | |
| Unconfirmed write, reconnect and one delivery | Pending | Pending | |
| Offline restart blocks workspace entry | Pending | Pending | |
| Revocation closes open workspace | Pending | Pending | |


1. While online, open Case, Team and Profile as B. Disconnect only B with the app open. Confirm recent data remains readable and the cached-data notice appears.
2. Attempt a message or task update. Check it stays unconfirmed while offline. Reconnect, retry if needed and verify A sees one change and B’s warning clears.
3. Disconnect again and reload or sign out. Check that cached membership alone cannot open the team.
4. Reconnect and reopen the workspace. Disable the test invite and revoke B’s test membership. Check the open workspace closes on server confirmation.

Record failures before retrying. Release v2.0 only after all required checks pass and tagging is approved.
