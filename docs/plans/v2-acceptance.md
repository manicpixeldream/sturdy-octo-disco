# Gavel v2 acceptance record

Use the [live checklist](v2-firebase-firestore.md#live-database-acceptance-checklist) and [notices plan](v2-spark-notices.md). Keep test identities, invite codes, private links and credentials out of this file. Record the build commit, platform, account role, result and any failure for each run. Pending means unverified.

## Automated results

The notices implementation rebased onto main at `14ef7c9` passed Flutter analysis, 286 Flutter tests (including the team and account switch regression), all 10 Firestore emulator tests on Java 21, the Chrome Playwright reload workflow and the production web build. The Chrome workflow uses demo data. Live Firebase checks remain separate.

## Live run

Use the production web build on localhost with three separate browser profiles. A is the captain, B is a regular member and C belongs to a different team. Use dedicated test accounts and a fresh test team. A seed includes roster entries, so use a separate unrostered applicant to check pending approval.

| Check | Platform and role | Result |
|---|---|---|
| Confirm the reviewed rules release on gavel-21e6a and the test team’s roles, tasks and schedule | Firebase console | Pending |
| Verify email, Google login, reset, invalid and expired invites, one request per valid invite, reload and private draft isolation | Chrome A/B | Pending |
| Create a team, share a short-lived invite, approve and decline requests, disable invite, verify captain dashboard per team and SMS draft | Chrome and phone | Pending |
| Compare all six views with Harmon, observe live brief and exhibit edits, check HTTPS links and edit permissions | Chrome A/B | Pending |
| Complete and reopen own tasks, compare readiness, deny another member’s edit | Chrome A/B | Pending |
| Send text, task and exhibit links, verify timestamp and one copy after retry | Chrome A/B | Pending |
| Check atomic role assignment, concurrent attempts, member denial and participant-only practice follow-ups with due date and agenda | Chrome A/B | Pending |
| Open role, chat and upcoming practice notices, verify read and dismissal state, switch teams and accounts | Chrome A/B | Pending |
| Verify team isolation and denial of outsider access | Chrome C | Pending |
| Perform offline checks below and confirm revocation closes the workspace | Web and physical phone B, online observer A | Pending |
| Disable test invites and remove temporary access | Firebase console | Pending |

## Offline run

1. While online, open Case, Team and Profile as B. Disconnect only B with the app open. Confirm recent data remains readable and the cached-data notice appears.
2. Attempt a message or task update. Check it stays unconfirmed while offline. Reconnect, retry if needed and verify A sees one change and B’s warning clears.
3. Disconnect again and reload or sign out. Check that cached membership alone cannot open the team.
4. Reconnect and reopen the workspace. Disable the test invite and revoke B’s test membership. Check the open workspace closes on server confirmation.

Record failures before retrying. Release v2.0 only after all required checks pass and tagging is approved.
