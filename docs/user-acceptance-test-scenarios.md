# User Acceptance Test Scenarios

These scenarios are for manual testing on a device or emulator. Each scenario
includes the user action and the result the user should observe. Record Pass or
Fail, the app build, device/OS, and any screenshot or error message for each
run. Use a test install or test data only; do not delete operational records.

## Test setup

1. Install and launch the app.
2. The first screen is **Select Trailer**. A new database includes **Trailer
   04** and **Trailer 12**. Use these or create test records with the values
   below.
3. Use unique IDs for test pallets so they do not conflict with existing
   records. Suggested pallet IDs: `91001`, `91002`, and `91003`.
4. Open fleet management using the history icon and the **Manage fleet and
   history** tooltip. Its tabs are **Trailers**, **Pallets**, and **Tractors**.
5. To see archived or deleted records, select the history icon in **Fleet &
   History**. It switches between active records and historical records.
6. If a scenario changes or archives records, use the restore steps to return
   them to active use before running a dependent scenario.

## Scenarios

### UAT-01 — Create a trailer

**Steps**

1. Open **Fleet & History** and select **Trailers**.
2. Select **Add trailer**.
3. Enter `UAT Trailer A` as the trailer name and save.

**Expected results**

- `UAT Trailer A` appears in the active trailer list.
- A success message confirms the trailer was added.
- Return to **Select Trailer**; the new trailer is available for selection.

### UAT-02 — Create, edit, and validate a tractor unit

**Steps**

1. In **Fleet & History**, select **Tractors**, then **Add tractor unit**.
2. Enter registration `UAT-TRACTOR-01`, status `Available`, and save.
3. Open its menu, select **Edit**, change the registration to
   `UAT-TRACTOR-02` and status to `In service`, then save.
4. Add another tractor using registration `uat-tractor-02` (different letter
   case), then save.

**Expected results**

- The first tractor appears with its new registration and `In service` status.
- The second tractor is rejected because registration must be unique regardless
  of letter case.
- An error message is shown, and the original tractor remains unchanged.

### UAT-03 — Assign or remove a tractor from a trailer

**Steps**

1. In **Fleet & History** > **Trailers**, assign `UAT-TRACTOR-02` to
   `UAT Trailer A`.
2. Return to **Select Trailer**, select `UAT Trailer A`, and inspect
   **Assigned tractor unit**.
3. Select **No tractor assigned**, then select **Proceed to Stops**.
4. Return to the trailer selection screen and select `UAT Trailer A` again.

**Expected results**

- The selected tractor is saved for the trailer and shown in the selection
  screen.
- Removing the assignment and proceeding clears the assignment.
- Reopening the trailer shows **No tractor assigned**.

### UAT-04 — Add a pallet and reject invalid or duplicate IDs

**Steps**

1. From **Select Trailer**, open **Manage leftover pallets**.
2. Expand **Add a pallet**.
3. Choose `UAT Trailer A`, enter pallet ID `91001`, address
   `100 Test Street`, status **Undelivered**, then select **Add Pallet**.
4. Try adding another pallet with ID `91001`.
5. Try adding a new pallet with a non-numeric ID or a blank address.

**Expected results**

- The first pallet is added and the app confirms the operation.
- The duplicate ID is rejected; it does not create a second pallet.
- Invalid ID and blank address are rejected with validation feedback.
- Failed additions do not clear or corrupt existing pallet records.

### UAT-05 — Update pallet delivery status

**Steps**

1. Select the trailer containing pallet `91001` and proceed to its stops.
2. Expand `100 Test Street`.
3. Change pallet `91001` from **Undelivered** to **Delivered**.
4. Change it to **Returned**, then leave the screen and reopen the same stop.
5. Open **Manage leftover pallets**.

**Expected results**

- The selected status is displayed for the pallet and remains after reopening
  the stop.
- **Returned** pallets appear in the leftover-pallet pool.
- Changing the status to **Delivered** removes the pallet from that pool.

### UAT-06 — Arrange and save pallet loading layout

**Steps**

1. From a trailer’s stops, choose **Arrange pallet layout**.
2. Change a pallet’s side, position, and stack level.
3. Move it up or down in the load order and select **Save Layout**.
4. Leave and reopen the layout screen.

**Expected results**

- The selected side, position, stack level, and load sequence remain saved.
- Load sequence `1` is loaded first; the highest number unloads first (LIFO).
- The app confirms **Pallet layout saved.**

### UAT-07 — Rollover pallet(s) to an existing trailer

**Steps**

1. Ensure `91001` is **Returned** or **Undelivered**.
2. Open **Manage leftover pallets** and select `91001`.
3. Choose **Existing trailer**, select `Trailer 12`, then confirm rollover.
4. Open `Trailer 12` and find the pallet at the corresponding stop.
5. Open the pallet’s history from **Fleet & History** > **Pallets**.

**Expected results**

- The pallet is removed from the source trailer and assigned to `Trailer 12`.
- It no longer appears in the source trailer’s stop.
- Its history contains a trailer-assignment change with the destination trailer.

### UAT-08 — Rollover pallet(s) to a new trailer

**Steps**

1. Select an eligible **Returned** or **Undelivered** pallet.
2. Choose **Create a new trailer**, enter `UAT Rollover Trailer`, and confirm.
3. Select a different eligible pallet and choose **Create a new trailer** again.
   Leave the new trailer name blank and confirm.

**Expected results**

- The pallet is assigned to the newly created trailer, which becomes available in
  trailer selection.
- A blank name is rejected with validation feedback; no empty-name trailer or
  rollover is created.
- The pallet’s history records the new trailer assignment.
- The pallet from the blank-name attempt remains on its original trailer and
  remains selectable for rollover.

### UAT-09 — Archive and restore a pallet

**Steps**

1. In **Fleet & History** > **Pallets**, select a test pallet.
2. Choose **Archive** and confirm.
3. Verify it is absent from the active pallet list.
4. Switch to historical records and select **Restore pallet** for that record.

**Expected results**

- The pallet is removed from active use but its pallet data and history remain.
- In the historical view it is identified as archived.
- Restore returns it to the active list.
- The pallet history contains archive and restore events.

### UAT-10 — Delete one pallet and bulk-delete multiple pallets

**Steps**

1. In **Fleet & History** > **Pallets**, select a test pallet and choose
   **Delete**.
2. Cancel the confirmation once; confirm that the pallet remains active.
3. Repeat and select **Continue**.
4. Select two other test pallets and use bulk **Delete**; confirm.
5. Switch to historical records, inspect the affected pallets, and restore one.

**Expected results**

- Cancel makes no changes.
- Confirmed delete removes the selected pallet(s) from active use but keeps
  their records and history.
- Bulk delete affects only the selected pallets.
- The restored pallet is active again; un-restored records remain historical.
- Deletion and restoration events are visible in pallet history.

### UAT-11 — Archive and delete a trailer without losing pallet history

**Steps**

1. Ensure a test trailer has at least one pallet.
2. In **Fleet & History** > **Trailers**, choose **Archive** for that trailer.
3. Check **Select Trailer**, then open historical records in Fleet & History.
4. Restore the trailer. Then use **Delete** on the same trailer and confirm.
5. Restore it from the historical trailer list.

**Expected results**

- Archived or deleted trailers are not offered for active trailer selection.
- The trailer’s pallet records are retained and appear in historical records
  while the trailer is inactive.
- Trailer lifecycle events are included in each associated pallet’s history.
- Restoring the trailer makes it active again; its existing pallet records and
  history remain available.

### UAT-12 — Archive or delete a tractor unit

**Steps**

1. Assign a tractor to a trailer that has at least one pallet.
2. Archive the tractor from **Fleet & History** > **Tractors**.
3. Inspect the active trailer assignment, the historical tractor list, and the
   pallet history.
4. Restore the tractor and confirm it is available for assignment again.
5. Repeat with **Delete**, confirm, and inspect historical records.

**Expected results**

- An archived or deleted tractor is removed from active tractor choices.
- Its assignment to trailers is cleared so an inactive tractor is not left
  assigned.
- Pallet history retains the tractor registration snapshot from before
  unassignment, as well as the tractor lifecycle event.
- Restoring the tractor makes it active again; assign it to a trailer again if
  required.

### UAT-13 — Inspect per-pallet history and snapshot accuracy

**Steps**

1. Create a test tractor and assign it to a trailer.
2. Add a pallet, change its status, and roll it over to another trailer.
3. Edit the tractor registration.
4. Change the pallet status again, then archive and restore the pallet.
5. Open **Fleet & History** > **Pallets** and select the history icon on that
   pallet.

**Expected results**

- Events are shown newest first.
- Each entry shows its event type, timestamp, pallet status, trailer name/ID,
  and tractor registration when one was assigned.
- Earlier entries retain the earlier trailer/tractor assignment even after the
  pallet is rolled over or the tractor registration is edited.
- Archive and restore appear as distinct events.

### UAT-14 — Verify data persists after app restart

**Steps**

1. Create a tractor, assign it to a trailer, add a pallet, and change the
   pallet’s status.
2. Close and reopen the app.
3. Reopen trailer selection, the delivery stop, Fleet & History, and that
   pallet’s history.

**Expected results**

- The trailer and tractor remain available and their assignment is unchanged.
- The pallet’s latest status remains unchanged.
- The pallet’s history remains present with its previous assignments and
  timestamps.

### UAT-15 — Verify existing database migration

**Steps**

1. Use an install that contains trailer and pallet data from an earlier app
   version.
2. Install/update to the build under test without clearing app data.
3. Open trailers and pallets, then inspect history for a pre-existing pallet.

**Expected results**

- The app opens without a database migration error.
- Existing trailers, stops, pallets, statuses, and layouts remain available.
- Existing pallets have an initial `record imported` history event with their
  existing trailer and status.
- New operations continue to append history normally.

### UAT-16 — Verify empty states and recoverable load errors

**Steps**

1. Use a dedicated test database configured with no records in the screen under
   test. A normal fresh install may contain seeded trailers and pallets.
2. Open the Fleet & History tabs and the delivery-stop and rollover screens.
3. If a database/load failure can be induced in the test environment, trigger
   it and use **Retry**.

**Expected results**

- Empty lists show a clear empty-state message rather than a blank or broken
  screen.
- A load error is shown with a **Retry** action.
- After the underlying issue is resolved and **Retry** is selected, the screen
  loads records successfully.

### UAT-17 — Rollover multiple pallets and exclude delivered pallets

**Steps**

1. Create three test pallets on one trailer, with statuses **Returned**,
   **Undelivered**, and **Delivered**.
2. Open **Manage leftover pallets** and select the **Returned** and
   **Undelivered** pallets.
3. Confirm rollover to an existing trailer.
4. Open the destination trailer and the leftover-pallet pool.

**Expected results**

- Both selected eligible pallets move to the destination trailer.
- The **Delivered** pallet is not offered in the leftover-pallet pool and is
  not moved.
- No unselected pallet is moved.
- Each moved pallet has a history event showing the destination trailer.

### UAT-18 — Reuse a delivery stop and prevent reuse of a deleted pallet ID

**Steps**

1. Add pallet `91002` to `UAT Trailer A` at `100 Test Street`.
2. Add another pallet with a new ID at the same address.
3. Delete pallet `91002` and confirm.
4. Try to add another pallet using ID `91002`.
5. Switch to historical records and inspect pallet `91002`.

**Expected results**

- Pallets added to the same trailer and address appear under the same delivery
  stop.
- The deleted pallet ID cannot be reused because its record is retained for
  history.
- The failed duplicate-ID attempt does not create another pallet or overwrite
  the deleted pallet's history.
- The deleted pallet remains visible in historical records and can be restored.

## Test run record

| Scenario | Pass/Fail | Notes / issue reference |
|---|---|---|
| UAT-01 | | |
| UAT-02 | | |
| UAT-03 | | |
| UAT-04 | | |
| UAT-05 | | |
| UAT-06 | | |
| UAT-07 | | |
| UAT-08 | | |
| UAT-09 | | |
| UAT-10 | | |
| UAT-11 | | |
| UAT-12 | | |
| UAT-13 | | |
| UAT-14 | | |
| UAT-15 | | |
| UAT-16 | | |
| UAT-17 | | |
| UAT-18 | | |
