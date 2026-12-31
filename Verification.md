# Silkscreen 1.0 verification

## Scope

On 31 December 2026 Xcode 27.3 built the signed Release version of Silkscreen 1.0, build 4. The app passed code signature verification. Apple's device tools reported the app installed and running on the connected 12.9-inch iPad Pro (5th generation). Development provisioning expires on 7 January 2027. The source ZIP omits the local signing team, user state and rendered proofs.

The interaction checks use an iPad Pro 11-inch simulator with iPadOS 27.3. Each UI test creates a separate directory for prints. The device checks cover installation and launch. The simulator checks cover the interactions below.

## Results

All 37 distinct tests in the project passed across the verification runs on 31 December 2026. Build 4 passed 25 Swift Testing cases, five XCTest layout and photo cases, and three UI flows for practice, photo layers and a saved colour copy. The remaining four UI flows passed on build 3. They covered a full edition, tutorial and bench, the drawing tools, and the alternate controls with rotation and sharing. An earlier portrait practice run could not reach the sixth practice button. The grid now fits all six at the tested width. The updated test scrolls to the section, selects My design and checks the comparison.

Two additional one-off simulator checks used an Earth in Sight PNG in the simulator photo library. Those checks are excluded from the portable tests to avoid depending on anyone's library. The file importer was not separately exercised.

## Scenarios

- **Photo print** — Select an example, switch to a two-tone proof, print black, change an ink, print the colour screens and save. Reopen a saved black print, choose Colour a copy and verify both editions remain on the bench. Check the luminance threshold, repeatable grain, mask orientation, hidden inks, compressed round trip and the original black deposit. Render the three studies at 3277 × 4096 pixels. A separate simulator check imported a test image through Photos, changed threshold and grain, used it as editable film, erased a stroke and verified the earlier drawing remained a separate draft.
- **Drawing** — Pinch into detail, change the nib width, draw, erase through part of the line, undo, redo, fit and mount. Test small taps and the final erased dot. Check the nib preview, eraser and transformed reference in narrow and high-zoom layouts. A separate simulator run used the Photos picker with a test image, changed opacity, moved and turned the reference, drew on it, rotated the locked film, mounted, undid and removed the reference.
- **Bench and tutorial** — Swipe and advance through the workshop, start the tutorial print, return to the bench, reopen the draft and drag it to the trash. Cancel in the confirmation alert and verify the print remains. This interaction check does not confirm permanent deletion.
- **Wet surfaces** — Build the Metal compute and render pipelines. Review recorded simulator frames during rinsing, loading, pulling and lifting. The simulation uses a height field, lit droplets, relief shading and projected frame edges. Physical fluid accuracy and a sustained frame rate on the device have not been measured.
- **First print** — Add an off-centre mark. Stretch, coat, expose, rinse, check against light, ink and flood. Begin the pull on the wood above the screen, stop partway, lift by dragging the lower rail, lower and continue. Print blue on top, sign, save, change the mat, relaunch, reuse the sun and choose forest green.
- **Personal design and practice** — Open a blank studio. Select the rotating orbital design, choose its angle, enter Two pulls, compare a short and a full impression, and return to the editable design.
- **Alternative input** — Use the tap controls to stretch, coat, rinse, flood and pull. Rotate after lifting the frame. Save the print and request the 4K PNG through the system share sheet.
- **Window sizes** — Host one partial print in a 728 × 568, 568 × 728 and 340 × 660 point workspace. Lift the screen, then check the narrow reveal and larger accessibility text. Compare the sheet ID, deposited ink, blade position, bounds and aspect ratio.
- **Materials** — Check bare mesh, soft residue, a complete spray sweep delivered in just one motion event, a partly opaque film, pressure, ink supply, another pass, another sheet, 723 small pull updates against a single large one, repeated lifts, interrupted gestures, undo, a binary save and reload, and preservation of an imperfect screen.
- **Export** — Verify the PNG dimensions and sample the expected pixels of an off-centre ray after both position transforms. Exercise all frame finishes and mat combinations. The bare paper has 3277 × 4096 pixels. Oak with a mat uses 3409 × 4096 pixels. The app does not export the bench, interface or temporary screen shadows.

## Reproducing the checks

Choose Product → Test in Xcode with an iPad simulator selected. The UI tests retain screenshots in the Xcode test report. The layout test also attaches its five captures. The Proofs folder contains five renders from the app. Sun and Water and Earth in Sight use vector stencils. Noon, Hibiscus and Coast Road use the photo workflow. The three study images that drive the interactive examples are bundled with the source.

## Hands-on checks still needed

- In a well-lit room, open a saved print, select **On my wall → View in AR**, allow camera access, scan a textured vertical wall and tap to place it. Check the scale against a measured span. The simulator only supports the studio wall preview.
- Use a pressure-sensitive Apple Pencil with a resting palm. Compare the rubber flex and deposit with a finger, and verify the pressure slider. Measure sustained frame rate with Instruments during slow and fast pulls.
- Verify the studio sounds with the iPad silenced and independently with the in-app mute enabled. First launch in airplane mode was not measured. Test VoiceOver navigation, reduced transparency and increased contrast on the iPad.
- Time a new artist without prompting. Ask them to predict where the ink will pass before the first pull. The automated duration includes simulator and test-runner delays and cannot establish a first-time artist's completion time.
