# AI-BizWise

AI-BizWise is a Flutter app for a Malaysian micro-SME business management and
decision-support system. Sprint 1 provides Email/Password authentication and
private user profiles. Sprint 2 adds customer CRUD with per-user Firestore
ownership. Sprint 3 adds customer-linked appointments with per-user ownership.
Sprint 4 adds per-user task management with due dates, priorities, and
completion status. Sprint 5 adds per-user business records. Sprint 6 adds a
business dashboard with record-based period summaries and comparisons. Sales
and expenses are now individual transaction records with user-owned categories,
dates, amounts, and optional notes. Sprint 6 analysis uses the same
`businessRecords` collection and does not store duplicate analysis data or
generate AI insights. Sprint 7 adds AI Business Insight with Firebase AI Logic.
Sprint 8 adds AI Meeting Summaries with typed notes, optional device speech
dictation, and audio-file transcription, saved per user in Firestore.

## Project setup

- Flutter 3.41.4 / Dart 3.11.1
- Android application ID: `com.example.fyp2`
- Firebase project: `ai-bizwise-777d2`
- Firebase packages: `firebase_core`, `firebase_auth`, and `cloud_firestore`

Firebase was configured with FlutterFire CLI for Android and web. Firebase AI
Logic is used for Gemini generation, without a separate API key in the Flutter
client. The generated
`lib/firebase_options.dart` contains this app's public Firebase client
configuration. It does not contain a service-account credential or other
server secret. Do not put privileged credentials in a Flutter app.

## One-time Firebase Console setup

In the Firebase Console for `ai-bizwise-777d2`:

1. Open **Build → Authentication → Get started**, then enable the **Email /
   Password** sign-in provider.
2. Open **Build → Firestore Database → Create database** and create the
   database in the region appropriate for the project.
3. Open **Firestore Database → Rules**, replace the starter rules with the
   contents of [`firestore.rules`](./firestore.rules), and click **Publish**.
4. Confirm the Android app registered in Firebase uses package name
   `com.example.fyp2`.
5. Enable Firebase AI Logic and configure an available Gemini model for the
   Firebase project. Keep App Check configured for the app's Android and web
   clients as required by the Firebase Console setup.

Firestore access defaults to denied. An authenticated user may read their own
`users/{uid}` profile and create it with the fixed `businessUser` role. Users
cannot delete their profile or access another UID's document. Customer
documents are stored in `customers/{customerId}`. Each document includes the
authenticated `userId`; rules enforce ownership for reads, creates, updates,
and deletes. Customer ID, owner UID, and creation time cannot be changed by a
client. Appointments are stored in `appointments/{appointmentId}` and must
reference a customer owned by the same authenticated user. Appointment access
is owner-scoped; status is limited to `scheduled`, `completed`, or `cancelled`.
The date is stored as a Firestore timestamp (date only), time as 24-hour
`HH:mm`, and creation/update times as server timestamps. Cancelling preserves
the appointment record and sets its status to `cancelled`. Tasks are stored in
`tasks/{taskId}` with an owner UID, title, optional description, date-only due
date, `Low`/`Medium`/`High` priority, completion status, and server-managed
creation/update timestamps. Task access is scoped to the authenticated owner.
Categories are stored in `businessCategories/{categoryId}` with an owner UID,
name, type (`sales` or `expense`), and server-managed timestamps. Transactions
are stored in `businessRecords/{businessRecordId}` with an owner UID, type,
category ID/name snapshot, numeric amount, date-only Firestore timestamp,
optional note, and server-managed timestamps. Rules enforce ownership and
require a transaction's category to belong to the same user and transaction
type. The app blocks deleting categories that are referenced by transactions.
The Business Dashboard calculates sales, expenses, net profit, record counts,
period comparisons, and category breakdowns from the authenticated user's
records in memory; calculated analysis is not written to Firestore.
Meeting summaries are stored in `meetingSummaries` with their title, meeting
date, original notes, structured AI summary sections, owner UID, and server
timestamps. An input source (`text`, `voice`, `audio`, or `video`) is stored so
the summary history identifies how its notes were captured. Firestore rules
restrict meeting summary reads, writes, updates, and deletes to the authenticated
owner. Typed notes are sent to Gemini only when the user requests summary
generation; selected media is sent only when the user requests transcription.
The transcript and summary must be reviewed and saved explicitly. Changing
saved notes requires generating an updated AI summary.
The optional voice input uses the free `speech_to_text` plugin and the device
speech-recognition provider; it is for short dictation, not continuous full
meeting recording, and may stop after pauses or platform time limits. Android
requires microphone permission, and speech recognition may use the device or
its network speech provider. No audio file is saved by this feature. Typed
notes remain available if permission or speech recognition is unavailable.
Audio files can also be selected (MP3, M4A, WAV, AAC, or FLAC) up to 10 MB.
Video files are not accepted. The existing Firebase AI Logic Gemini service
receives audio bytes inline and returns an editable transcript; that transcript
then uses the existing meeting-summary method.
Inline processing stays within Firebase AI Logic's 20 MB request limit and
does not require Firebase Storage or persist the original file. Media is sent
to Google for processing and may incur Gemini usage charges. The user's
transcript is saved only when they generate and explicitly save the summary.
Legacy records with the previous `salesAmount`/`expenseAmount` structure are
preserved, included in totals, and shown as uncategorized. They are not
automatically migrated.
No administrator bypass is configured.

## Run and verify

From the project root:

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

The app is configured for Android and web. To use another browser, replace
`chrome` with the device ID shown by `flutter devices`. iOS has not been
configured. To add it later, register an iOS app with its intended bundle
identifier, then run
`flutterfire configure --project=ai-bizwise-777d2 --platforms=android,ios,web`
and complete any generated native iOS setup.

## Manual smoke test

1. Start the app in Chrome or on Android; the sign-in screen should appear
   when signed out.
2. Register with a full name, valid email, and password of at least six
   characters. A profile should appear in Firestore at `users/<Firebase UID>`.
3. Open **Customer Management**, add a customer, and confirm it appears in the
   list and Firestore under `customers/<generated document ID>`.
4. Open **Appointments**, create one for that customer, then verify its date,
   time, location, and scheduled status in the list and Firestore.
5. Open the appointment, edit its fields/status, then cancel it and confirm
   the cancellation dialog appears first.
6. Open **Tasks**, create a task with a due date and priority, then edit it,
   mark it complete/incomplete, and confirm the delete dialog before deletion.
7. Open **Business Records**, manage Sales and Expense categories, then add
    individual Sales and Expense records. Edit records and delete unused
    categories/records after confirming prompts.
8. Open **Business Dashboard** and check period totals, category filters,
    category breakdowns, and comparisons against the records you entered.
9. Open **Meeting Summaries**, type notes or use **Dictate notes** for a short
    phrase, correct the editable transcript, generate a summary, review it, and
    save it. Reopen it to compare the original notes with each AI section, edit
    the title/date, change the notes and generate a refreshed summary, then
    delete it after confirming the prompt.
10. Create a second business account and confirm it cannot see the first user's
    meeting summaries. Also test denied cross-user access in Rules Playground
    or the Emulator Suite.
11. Open the customer, edit the details, then delete it and confirm the delete
    dialog appears first.
12. Test empty required fields and invalid customer email values; each should be rejected
    without writing a document.
13. Try saving an appointment without customer, date, time, or location.
14. Create a second business account and confirm it cannot see the first user's
    customers, appointments, tasks, or business records. Also test denied cross-user access in Rules
    Playground or the Emulator Suite.
15. Open **My profile**, sign out, sign back in, and restart the app to confirm
    the user's own profile, customer records, appointments, tasks, and business
    records remain available.

Publish updated rules from the project root with
`firebase.cmd deploy --only firestore:rules --project ai-bizwise-777d2`.
Firebase Console must have Email/Password authentication enabled and an active
Firestore database before live CRUD flows can be tested.
