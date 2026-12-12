# Trailer Loading

A Flutter app for managing trailers, delivery stops, pallet status and loading
layouts, tractor assignments, and historical records.

## Fleet and history

From the trailer selection screen, open **Fleet & History** to add trailers,
create or edit tractor registrations and statuses, assign tractor units, and
manage pallets. Active pallets can be archived or deleted individually or in
bulk. Trailer, pallet, and tractor records can be restored from the history
view. Deleting removes a record from active use but preserves its history.

Pallet history records each pallet's status and assigned trailer and tractor
when it is created, reassigned, updated, archived, deleted, or restored.
Existing databases are migrated and their current pallet records are retained
in the history timeline.

## Tests

Run all unit, SQLite persistence, migration, and UI user-flow tests with:

```shell
flutter test
```

The fleet management UI flows are tested in
[`test/fleet_history_screen_test.dart`](test/fleet_history_screen_test.dart).

For manual device testing, see the
[user acceptance test scenarios](docs/user-acceptance-test-scenarios.md).
