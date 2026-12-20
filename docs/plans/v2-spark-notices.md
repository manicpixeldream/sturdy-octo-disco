# v2 — In-app notices on Firebase Spark

**Status:** Implemented. Live two-account verification is pending.

Gavel will show role assignments, incoming chat messages, and upcoming practices inside the signed-in workspace. Derive notices from data the workspace already loads. Keep Firebase on Spark and use device-local state for dismissals and read markers. Automatic push would require a trusted sender and is outside this slice.

1. **Role and practice notices on Home.** Use the current account’s role assignments and practice schedule. Show a notice when a role is assigned to the account and show scheduled practices the account participates in within the next 24 hours. Open the existing role detail or practice agenda when selected. Update when an assignment changes, a practice is rescheduled, or the session clock advances.
2. **Chat notice from the existing Team Chat subscription.** Track the last seen confirmed message for the active case and ignore the current account’s own messages. Mark messages seen while Team Chat is open. The existing chat controller subscribes for the active case when the workspace loads. Use its server-confirmed snapshots and mark messages seen when the Team Chat route is visible. Do not start a second listener or fetch chat history from Home.
3. **Keep notice state local.** Scope dismissals and read markers by account, team, and case. Use stable record IDs and avoid re-announcing the first cached snapshot or duplicating a notice on reconnect. Browser state can use the existing scoped workspace storage. Native state can remain session-only where persistent private storage is unavailable. Clear in-memory notices when switching workspaces or signing out.

The slice requires no new Firestore collections, writes, or listeners. External case links remain in Firestore, and the existing prepared AI features stay in place. A future live AI design must preserve Spark and keep credentials server-side.

## Verification before rollout

- [x] Cover account, team and case isolation, role reassignment, practice rescheduling, and duplicate or cached chat snapshots with Flutter tests.
- [x] Flutter analysis, all 286 Flutter tests, 10 emulator rules tests, Chrome Playwright and the production web build passed. See the [acceptance record](v2-acceptance.md).
- [ ] Verify with two team accounts that notices open the expected screens, read state behaves as described, and switching accounts clears the previous account’s notices.
- [x] Reuse the existing Firestore queries and keep notices local, with no billing requirements or new deployed services.
