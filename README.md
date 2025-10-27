Solo 4 — Local Data Storage

What the app stores & why:
A simple list of to-do notes. This demonstrates local persistence across app launches and basic CRUD with feedback.

Storage used:
	•	SQLite for the items table (todos)
	•	shared_preferences for small settings (sortAscending) and first-run seeding (seeded)

How to run & test persistence:
	1.	Add dependencies in pubspec.yaml (see above), then flutter pub get.
	2.	flutter run on a device/emulator.
	3.	Add a few items. Close the app completely and relaunch, your items persist.
	4.	Pull down to refresh (or use the sort button), toggle checkboxes to mark done, swipe/delete, or Clear All from the AppBar.
	5.	Toggle sort order via the AppBar arrow icon; it’s remembered via shared_preferences.

Data format:
	•	SQLite table todos: id INTEGER PK, title TEXT, isDone INTEGER(0/1), createdAt INTEGER
	•	Items are materialized as a Dart TodoItem model.

Edge case handled:
	•	Corrupted database: if opening the database throws a DatabaseException, the app deletes and recreates the DB, avoiding crashes (users get a clean slate).
	•	Empty/first run: app seeds 5 starter items one time via shared_preferences flag.