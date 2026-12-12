# Firebase update: Mac setup and free Spark plan

Open Claude Code on the Mac, in the folder where you keep projects, and paste in the prompt below. You need access to the GitHub repo.

````text
Set up this Mac for the Gavel project, then change Gavel's plan and features so everything fits Firebase's free Spark plan.

Repo: https://github.com/manicpixeldream/sturdy-octo-disco

RULES
- Do NOT run any tests: no flutter test, no npm test, no Firebase emulators, no Playwright. Don't start servers or open the app. You may run flutter analyze, because it only checks the code.
- Don't deploy anything, change the live Firebase project, or upgrade its billing plan.
- If a step needs a password, a login, or a license agreement, stop and let me do it.
- Don't change the app ID com.manicpixeldream.gavel. Never commit secrets.

PART 1: INSTALL SOFTWARE
Check what is already installed and whether this Mac is Apple Silicon or Intel. Show me the list of what's missing and wait for my OK. Then install only what's missing, from official sources or Homebrew:
1. Xcode Command Line Tools (these include git and python3)
2. Homebrew
3. Node.js 22
4. Java 21 (Temurin). Make it the Java my terminal uses.
5. Firebase CLI 15.36.0: npm install -g firebase-tools@15.36.0
6. Flutter 3.50.0 exactly, which includes Dart 3.14.0, from the official Flutter SDK archive. Don't use the newest version. Add it to my PATH.
7. Google Chrome (the browser tests use it)
Skip full Xcode, CocoaPods, and Android Studio. They're only needed later for phone builds.

Clone the repo if it isn't here. If it is, stop and ask me if there are uncommitted changes, otherwise pull main. Create a branch named spark-plan. Then run:
- flutter pub get --enforce-lockfile
- npm ci --prefix firestore_test
- npm ci --prefix integration_test
Confirm the setup by printing versions only (git, node, java, firebase, flutter, Chrome).

PART 2: EDIT THE PLAN
Read plan.md, README.md, docs/PROJECT-HANDOFF.md, and everything in docs/plans/ first. Then update them so they agree on the following:
- Add a guiding rule to plan.md: Gavel must run on the free Spark plan. Nothing may require Blaze. Firebase Storage and Cloud Functions are therefore out.
- Record the Firestore free daily limits in the v2 plan, after checking the current numbers on firebase.google.com/pricing. Note that listeners should stay narrow to save reads.
- v2 Storage slice: replace file uploads with links. Files stay in a place the team already uses, such as Google Drive, and Gavel saves only the https link. Don't store file contents in Firestore. Note that the file's own sharing settings control who can open it.
- v2 notifications slice: replace FCM push with in-app notices (new role, new chat messages, upcoming practice) built from data the app already loads. Explain that automatic push needs a trusted server to send it. Update the v3 push notes to match.
- v4: keep the AI features as the prepared demos they are now. Mark live AI as deferred until the team picks a way to run it without Cloud Functions, and list that as an open decision. Keep the rule that no AI key goes in the app. Remove v4's dependency on Storage.
- v5: remove the assumption that Cloud Functions will exist.
- Leave finished history and unchecked manual tests as they are. Don't check off anything that hasn't been done.

PART 3: EDIT THE FEATURES
Follow the existing code patterns: pages, then controllers, then repository interfaces, with mock and Firestore versions. Keep one page per file, and put stable ValueKeys on interactive widgets.
1. Remove the unused firebase_storage package from pubspec.yaml, then run flutter pub get so the lockfile and generated plugin files update. First confirm nothing in lib/ uses it.
2. Add an optional fileUrl to Exhibit and an optional packetUrl to CaseFile, including fromMap, toMap, copyWith, equality, and hashCode. Old records without these fields must still load. Leave the field out of toMap when it's empty.
3. On the Case page, show "Open file" on an exhibit and "Open case packet" on the case only when a link exists. Use the url_launcher package that's already installed.
4. In the shared workspace, let captains and coaches add an exhibit (number, title, description, optional link) and add, change, or remove the exhibit and packet links. Teams created by a captain start with no exhibits, so this is how they add them. Regular members can only view. If a save fails, keep what was typed and offer retry.
5. Update firestore.rules narrowly. Only a captain or coach on that team may create an exhibit or change a link, only the expected fields are allowed, and links must be https with a length limit. Keep every other rule as strict as it is now.
6. Write Flutter tests for the new code and add allow and deny cases to firestore_test/invites.test.js. Write them, but do NOT run them.
Don't build the in-app notices yet. They're the next slice in the plan.

FINISH
Run flutter analyze and fix any problems it finds. Commit to the spark-plan branch, but don't push until I say so. Then tell me:
- what was installed, with versions
- what changed in the plan and in the app
- that the tests are written but have not been run, with the exact commands to run them later
- 3 to 5 short steps for checking the new features by hand
````
