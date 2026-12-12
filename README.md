# Gavel

Gavel is a Flutter workspace for mock trial preparation. The browser demo
includes the complete alpha workflow. Firebase team workspaces are under
development on Firebase’s free Spark plan. See the [roadmap](plan.md) and [alpha completion record](docs/plans/v1-alpha.md).

## Run locally

Use **Flutter 3.50.0 / Dart 3.14.0**, matching `.github/workflows/ci.yml`.
Dependencies are pinned in the committed `pubspec.lock`.

```sh
flutter pub get --enforce-lockfile
flutter run -d chrome --dart-define=GAVEL_DEMO=true
```

The command above runs the local demo. To exercise account sign-in and team
invites, omit `--dart-define=GAVEL_DEMO=true` after completing the
[Firebase setup](docs/plans/v2-firebase-firestore.md#firebase-setup-and-manual-smoke).
From **Profile → Switch or join a team**, open a different workspace or join another team using an invite. Each team approves its own join requests. The Team tab shows **Captain dashboard** for the current team’s captain.

Signed-in members read their team workspace from Firestore. They can complete
or reopen their own tasks, and rostered members can post in Team Chat.
Shared messages can link tasks and exhibits. Captains and coaches can assign
trial roles and create the responsibility tasks in one operation. Rostered
practice participants can assign follow-ups to fellow participants. Shared
writes require the deployed Firestore rules and a connection. An open workspace
can show previously loaded team data during a connection interruption. Private
browser drafts stay on the device. See the
[team seed instructions](docs/plans/v2-firebase-firestore.md#seed-and-verify-a-team)
for a sample workspace.

In a shared workspace, captains and coaches can add exhibits and manage the HTTPS links for exhibits and the case packet. Members can open those links from Case. Keep files in your team’s usual file service and give teammates access there. Gavel stores only the link.

The UI supports phone, tablet, and desktop widths. Global navigation changes
from a bottom bar to a sidebar on wider screens. The bundled Fraunces and Inter
fonts work without a font service.

## Browser demo and private drafts

The first visit to the browser demo opens Welcome. Select **Enter the war room** to go to Home.
The browser remembers this choice for the same site and profile. If site
storage is unavailable, Welcome stays dismissed for the current session.

The demo saves workspace changes locally in the same browser profile and site.
Drafts, saved sources, research history, chat, tasks, role assignments, and
agendas survive reloads when browser storage is available. Clearing the site’s
data removes this local workspace. Signed-in accounts keep private drafts,
saved sources, and research history in separate browser storage for each
account and team. Shared task status and sent team messages live in Firestore.
Native builds do not yet persist those private drafts across restarts.

## Prep workflow

Open an assignment on Home to reach its linked work or task details. In
Examination Builder, use **Research** on a question to find and attach a source,
then use the review status menu to mark the script ready for review or rehearsal.
Case also opens Research from exhibits and argument drafts. In the demo,
Team Chat's **Drafts** picker links to a script or argument. Shared chat links
are limited to tasks and exhibits.

Open a practice agenda from **Profile → Practice Schedule**. Add scripts and
arguments, arrange the order, and check time limits and flagged questions.
Follow-up tasks carry a due date and link to the agenda. Shared follow-ups can
be assigned to fellow practice participants.

## Team Chat

Open Team → Open team chat. The single active-case demo channel supports text,
task, exhibit, and draft references, and message timestamps. Use Link item to search and
select up to five references; links can also be sent without accompanying text.
Plain typed names are not automatically converted into links.

Task references open a task detail view with the actual assignee, due status and
completion. Your own tasks offer a route to your Profile checklist; teammates'
tasks are read-only. Exhibit references open the existing Research source reader.
Mentioning an exhibit does not create an examination or brief citation.

The composer retains drafts and selected links after a failed send. Retrying an
unchanged draft reuses its message ID, preventing duplicate sends. Ctrl+Enter or
Cmd+Enter sends; Enter adds a newline. Loading errors have retry controls.

Demo messages stay in the browser. In a Firebase team workspace, rostered
members can send to the team's active case once the Firestore rules are deployed.
Shared messages receive a server timestamp. Drafts stay local. Notifications,
read receipts, and online presence are future work. Planned in-app notices will use data already loaded for roles, chat, and practice.

## Examination Builder in v0.9

Open a witness affidavit from Case, then choose Build direct examination or Build
cross examination. Each witness has separate scripts and goals for Direct/Cross.
Add/edit questions, set estimated question-and-answer seconds, mark review flags,
link exhibits, move questions up/down, or delete them with confirmation.

The timing panel uses the packet's actual rule. Shared allowances aggregate
across every witness script for the examining side: cross-examination uses the
opposite side from the witness's side. A warning appears when the combined
estimate exceeds that side's budget, even if each script fits individually.
Missing rules are shown as unavailable rather than replaced by guessed limits.

Exhibit chips open Research sources. Their “Cited in” entries link back to the
exact question and update when links/questions change. Linking an exhibit
records preparation usage; it does not establish admissibility.

“Suggest with AI” supplies prepared demo prompts, not a live AI response. Adding
a suggestion is explicit and flags it for review. Scripts, goals, and review status are saved in this browser. Failed saves preserve the saved script and
keep an editor draft available for retry.

## Profile and Practice Schedule in v0.8

Profile shows the demo teammate, assigned/complete/remaining task counts, a
personal completion bar and a checkbox checklist. Completion changes are saved
through TaskRepository, update Home and Team, and can be reversed. Role
responsibility task completion survives controller reloads in the same session.
A failed save keeps the previous checkbox value and offers retry.

Quick access opens Schedule, Case, Research, Team and the existing theme gallery.
Practice Schedule includes a trial countdown, previous/next week controls, a
Monday–Sunday day strip, upcoming/ongoing personal sessions and a weekly planning
goal. The goal counts scheduled minutes for the entire selected week, including
earlier sessions; selecting a day only filters the list. It does not measure
attendance. Times use the device's local time. The sample goal is 180 minutes.

Practice dates and participants are fixed in the demo. Agenda edits, task
completion, and assignments are saved in this browser.

## Team roles in the browser demo

Team separates role coverage from task completion. Filter prosecution/defense sides, each with attorney and witness groups, open a role, review its responsibilities, select
a teammate, and assign it. Each responsibility becomes an unfinished task due on
the demo trial date. Home and Team share the updated completion percentage.
Expand a roster member to inspect their task queue.

Suggestions use a deterministic workload ranking (fewest unfinished tasks, then
name and ID), not live AI or inferred skills. Multiple roles per teammate are
allowed; users must review trial scheduling and conflicts. Filled roles are
read-only in this slice. Assignments and their tasks are saved in this browser,
and teammates are not notified. Firebase teams use the same role views with assignment limited to captains and coaches.

## Research in v0.6

- **Ask:** use a suggestion or enter a question. Responses are prepared,
  keyword-matched demonstrations with numbered points and citations in the
  browser demo. Firebase teams receive general training references and can read
  their own case materials in the Library. Live AI is deferred pending a backend design that preserves Spark.
- **Library:** browse the source catalogue, save references, and search saved
  sources by title/citation. Saves and research history are stored in this browser.
- **Sources:** read the source summary or original sample packet text, copy an
  official reference URL, and follow actual “Cited in” entries back to a Research
  answer or Case brief fact. Saving a reference does not claim it was cited.
- Reference summaries identify their federal/historical scope. They are not
  assumed to govern the fictional state case or a competition's rulebook.

## Opening and closing drafts

Open Case → More → Arguments. The opening statement and closing argument save
separately as you type and are available when you return to the section during
the same browser, including after a reload.

## Demo data and dates

State v. Harmon is a fictional training packet: 14 exhibit descriptions, six
witnesses, six sample affidavits, stipulations, a mock brief, and timing rules.
There are no original exhibit PDFs or images attached. Research references are
separate from case facts; the case materials have not been rewritten.

The demo trial is 23 days from the first visit. Task deadlines and practice
dates use that same starting date so they stay tied to your saved workspace. While the app stays open, calendar labels refresh as time advances
and when the app resumes. Firebase workspaces use dates stored with the team
records.

## Verification

```sh
flutter analyze
flutter test
flutter build web
```

CI analyzes, tests, and builds the web app on Ubuntu. It also runs the Firestore
rules tests in an isolated emulator. On macOS, it compares phone-sized
golden snapshots and checks an unsigned iOS build. Run the pixel comparisons
locally on macOS with `flutter test test/golden`. For intentional visual
changes, run `flutter test --update-goldens test/golden` and review the PNG
changes in `test/golden/baselines`.

Browser smoke tests are performed by developers, per
`.cursor/rules/no-agent-ui-testing.mdc`.

The automated prep workflow runs against the release build in headless Google
Chrome. With Chrome, Node.js 20 or newer, and Python 3 installed, run from the
repository root:

```sh
flutter build web --no-web-resources-cdn --dart-define=GAVEL_DEMO=true
npm --prefix integration_test ci
npm --prefix integration_test test
```

The test launches its own local server on port 7351 and uses a fresh browser
context. Failure traces go to `integration_test/test-results`.

## Versions and notes

- **v0.1–v0.4:** themes, global navigation, immutable models/mock repositories,
  Home, and task-based preparation completion.
- **v0.5:** Case workspace, evidence-linked mock brief, sample affidavits and
  timing rules, followed by the editorial UI redesign and affidavit reader.
- **v0.6:** Ask/Library, source details, saving and citation tracking, plus
  repository error recovery, date-label refresh, explicit demo date behavior,
  aligned SDK configuration, and updated release documentation.

- **v0.7:** Team roster, trial roles, workload suggestions, atomic local role
  assignments and responsibility task queues.

- **v0.8:** Profile checklists, shared task completion, quick access, and a
  personal practice schedule with day/week filtering and weekly planning goals.

- **v0.9:** Examination goals, question editing/reordering, exhibit citations,
  prepared suggestions, and shared per-side timing checks.

- **v0.10:** Local Team Chat, task/exhibit references, linked task details,
  draft-preserving retry and idempotent message persistence.

See [v0.10 notes](docs/v0.10-review.md), [v0.9 notes](docs/v0.9-review.md), [v0.8 notes](docs/v0.8-review.md), [v0.7 notes](docs/v0.7-review.md), [v0.6 notes](docs/v0.6-review.md), the
[original review](docs/v0.5-review.md), and the
[design notes](docs/ui-redesign.md). Release tags are created after the manual
smoke test; the package build version in `pubspec.yaml` is still `0.11.0+11`. The v1.0
alpha verification is complete and its release tag remains pending.
