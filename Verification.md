# Silkscreen 1.0 · Build 5 verification

January 1, 2027 · Xcode 27.3 · iPad Pro 11-inch (M5) Simulator · iPadOS 27.3

## Results

The complete simulator suite passed all 52 tests with no skipped tests. It includes 44 Swift Testing cases, two hosted layout checks and six XCUITest walkthroughs. A separate photo-picker check passed using a tutorial photograph imported into the simulator. The portable suite excludes that photo-library fixture. Each walkthrough uses its own temporary collection of prints.

The signed Release build passed code signature verification. Apple’s device tools confirmed that version 1.0, build 5 was installed over build 4 on the connected 12.9-inch iPad Pro. The development profile expires on January 7, 2027 at 03:21 UTC. The iPad was locked during the launch attempt, so a physical launch is unverified.

The source ZIP omits signing identities, user settings, test results and proof images. A clean extraction built the app, unit tests and UI tests with signing disabled. To rerun the suite, open the project in Xcode, select the Silkscreen scheme and an iPad simulator, then choose Product → Test. Open a test result to inspect its attached screenshots.

## Interaction checks

| Task | What the check covered |
| --- | --- |
| Start a film | Open a blank film, try Fill on an open shape, pinch without drawing, change the width, draw, erase a strip, undo, redo and mount. Separate pixel checks cover a closed outline and an opening cut by the eraser. |
| Trace an image | Choose an image in Photos, change opacity, turn and move it beyond the film, lock it, trace, turn the sheet, mount, undo and remove the photo. Test that further layers and fresh sheets retain placement and that exports exclude the reference. |
| Make an edition | Use the tutorial sun. Stretch, coat, position, close and expose. Peel, drag the hose from its dock, rinse, lift the pot lid, place ink and flood. Start a pull, lift early, lower and continue. Add waves, sign, save, frame, reopen after relaunch and reuse a screen. |
| Leave a gap | Offset the coater, stop, inspect the missed edge and coat again. Use a shifted second screen, leave the middle of the ink line clear, interrupt the flood and finish it. Confirm a full stroke leaves the dry lane visible and explains the gap. |
| Practice | Long-press New Print, choose Earth in Sight, set an angle, compare a short pull and a full pull, then return to the original film. |
| Share | Rotate the simulator during the workflow, save a practice copy, reopen it and wait for the system share actions. The test stops before sending a file. |
| Manage prints | Swipe the tutorial, resume a draft and return to the bench. A quick drag leaves the draft alone. A long press and drag reveals the deletion confirmation. Cancel to retain the print. |

## Visual and rendering checks

- Inspected simulator screenshots and motion samples for frame corners, the tilted UV bed, the hose and jet, the pot lid, the two passes, the lift and the wall preview. The studio uses projected geometry and a finite-grid ink model with Metal surface effects.
- Window checks include 340-point width, portrait and landscape, increased text size, zoomed drawing, nib preview, erasing and reference editing. They verify that the workspace preserves the same print and partial deposit through layout changes.
- The Metal test closes the valve after five frames, checks downward travel and measures less than 2% of initial water mass after 60 frames. Further tests cover ink conservation, short regrips at a rail, shifted ink placement, undo, storage, pen pressure and the sound model’s pitch and gain.
- Decoded PNGs measure 3277 × 4096 for bare paper and 3409 × 4096 for the default oak frame with mat. Other checks exercise all frame and mat choices, thumbnail consistency, paper texture, signature bounds and a 22-character wide title.
- Xcode emitted simulator framework diagnostics including an internal UIKit context-menu warning. The menu opened and selected the station. The Release build also reported skipped App Intents metadata extraction. Silkscreen does not use App Intents.

## Physical checks still open

Simulator tests cannot establish how a Pencil feels, how the iPad speakers respond to different speeds or the silent switch, or how the camera tracks a real wall. AR placement, physical scale and capture together with the camera scene still need a compatible unlocked iPad in a room. The walkthroughs use scripted input and visual review. They do not measure how quickly an unfamiliar artist learns the process.
