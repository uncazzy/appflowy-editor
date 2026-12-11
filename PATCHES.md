# Patches on appflowy_editor 6.2.0

This branch is appflowy_editor 6.2.0 as published on pub.dev (upstream commit
`580399be`, with the version set to 6.2.0) plus the changes below. The
package stays dual-licensed AGPL-3.0 or MPL-2.0 (see `LICENSE`); the changed
files are published here under those licences. New code is marked `Patch:`.

## 1. iOS selection handles

`lib/src/render/selection/mobile_selection_handle.dart` and
`mobile_basic_handle.dart`. In 6.2.0 the left and right handles on iOS took
touches only on their 8pt ball column, part of it outside its parent's bounds
where it did not hit-test, and dragged with a plain pan. Holding a handle for
500 ms let the editor's long press win and collapse the selection to a caret,
and a vertical drag inside a scrolling page scrolled the page, because a
scrollable wins after 18pt and a pan needs 36pt.

`_IOSSelectionHandle` replaces them:

- a touch target of at least 44x44 pt centred on the drawn bar, which is
  drawn exactly where 6.2.0 drew it;
- a pan recognizer that claims the pointer on touch (`_HandleGrabRecognizer`),
  so no long press, tap or scrollable can take it;
- the selection edge moves by the finger's travel from where it landed,
  instead of to the finger, so grabbing the target off centre does not make
  the edge jump and the finger need not cover the text;
- `HapticFeedback.selectionClick` each time the selection reaches a new
  position.

The collapsed caret handle and everything on Android are unchanged.

## 2. A platform seam for tests

`lib/src/editor/util/platform_extension.dart` adds `isIOSTarget` and
`isAndroidTarget`, which read `defaultTargetPlatform`. The selection service
choice (`selection_service_widget.dart`), the mobile selection service and
the three handle files read them instead of the `dart:io` getters, so a
widget test can run the iOS selection code with
`debugDefaultTargetPlatformOverride` on any host. On a device they agree with
the getters they replace.

## 3. The iOS loupe

`lib/src/editor/editor_component/service/selection/ios_loupe.dart`, used by
`mobile_selection_service.dart`. 6.2.0 drew its lens centred on the finger
with no rim and a 1.5pt shadow, so it was hard to find and showed whatever
was under the finger. On iOS the lens now magnifies the caret at the edge
being dragged (a handle's edge, or the caret during a long-press drag),
1.25x, centred over it and 24pt above its line (40pt for the start handle,
whose finger sits above the line). It draws in the nearest `Overlay`, so a
scroll view never clips it and the handles show inside it, and it fades in
and glides between lines. Android keeps 6.2.0's lens.

## 4. Drag mode exported

`lib/src/editor/editor_component/editor_component.dart` exports
`MobileSelectionDragMode` and `selectionDragModeKey`, which 6.2.0 already
puts in `selectionExtraInfo` on every step of a handle or caret drag, so an
app can keep its own selection menu hidden until the drag ends.

## 5. Text input on iOS: values applied as they arrive

`lib/src/editor/editor_component/service/ime/non_delta_input_service.dart`.
6.2.0 held each value the platform sent for 10 ms on mobile, to merge
several into one edit. On iOS a hardware key reaches the platform's text
field only after the framework has answered its key event, and the
framework answers inside that wait. So when an edit rewrote the text the
platform holds (Return starting a new line, a markdown shortcut), the new
value reached the platform after it had already typed the next key into its
old text. The service then read that stale text against the new line and
inserted all of it: Return then a quick letter at the end of a line pasted
the line, a newline and the letter into the new line. A Return and a letter
merged inside one wait also came through as one two-character insertion and
missed the Return shortcut.

- On iOS (`isIOSTarget`, patch 2) each value is applied on arrival, so the
  value an edit sends back goes out before the framework reads its next
  message. Android keeps the 10 ms merge, since its keyboards send several
  values per keystroke; desktop keeps applying at once.
- On iOS the values are applied one after another. Everywhere, a value an
  interceptor refused is rolled back only while it is still the latest one,
  and not at all once `close()` has dropped the value to roll back to; 6.2.0
  could roll back out of order, or crash on the missing value.
