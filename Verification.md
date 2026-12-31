# Silkscreen 1.0 verification

## Scope

The signed Release build was installed and launched on a connected 12.9-inch iPad Pro (5th generation). Xcode reported version 1.0, build 1. Development provisioning expires on 7 January 2027. Rebuild with your development team to renew the installation. The shareable source ZIP omits local signing settings and user state.

The interaction tests use an iPad Pro 11-inch simulator running iPadOS 27.3 with Xcode 27.3. Each run starts in its own scratch directory so test prints never replace real prints. The test suite exercises three end-to-end flows, one window-resizing test and eighteen material, rendering, and model tests.

## Results

All 22 distinct automated tests passed across two verification runs on 31 December 2026. The complete first run passed 21 tests, including the system share sheet. Inspection of the washout screenshots identified an edge case when a long spray sweep arrived in one touch event. The revised build passed the first-print UI flow again, all five layout snapshots within the resize test, and all 18 model and rendering tests, including the new sparse-rinse regression. The final signed Release build was reinstalled and launched on the iPad.

## Scenarios

- **First print** — Add an off-centre mark. Stretch, coat, expose, rinse, check against light, ink and flood. Begin the pull on the wood above the screen, stop partway, lift by dragging the lower rail, lower and continue. Print blue on top, sign, save, change the mat, relaunch, reuse the sun and choose forest green.
- **Personal design and practice** — Open a blank studio. Select the rotating orbital design, choose its angle, enter Two pulls, compare a short and a full impression, and return to the editable design.
- **Alternative input** — Use the tap controls to stretch, coat, rinse, flood and pull. Rotate after lifting the frame. Save the print and request the 4K PNG through the system share sheet.
- **Window sizes** — Host one partial print in a 728 × 568, 568 × 728 and 340 × 660 point workspace. Lift the screen, then check the narrow reveal and larger accessibility text. Compare the sheet ID, deposited ink, blade position, bounds and aspect ratio.
- **Materials** — Check bare mesh, soft residue, a complete spray sweep delivered in just one motion event, a partly opaque film, pressure, ink supply, another pass, another sheet, 723 small pull updates against a single large one, repeated lifts, interrupted gestures, undo, a binary save and reload, and preservation of an imperfect screen.
- **Export** — Verify the PNG dimensions and sample the expected pixels of an off-centre ray after both position transforms. Exercise all frame finishes and mat combinations. The bare paper has 3277 × 4096 pixels. Oak with a mat uses 3409 × 4096 pixels. The app does not export the bench, interface or temporary screen shadows.

## Reproducing the checks

Choose Product → Test in Xcode with an iPad simulator selected. The UI tests retain screenshots in the Xcode test report. The layout test also attaches its five captures. The two 4K proofs next to the Desktop project use the real vector stencils, material simulation and paper renderer. They are examples and are excluded from the source ZIP.

## Hands-on checks still needed

- In a well-lit room, open a saved print, select **On my wall → View in AR**, allow camera access, scan a textured vertical wall and tap to place it. Check the scale against a measured span. The simulator only supports the studio wall preview.
- Use a pressure-sensitive Apple Pencil with a resting palm. Compare the rubber flex and deposit with a finger, and verify the pressure slider. Measure sustained frame rate with Instruments during slow and fast pulls.
- The app contains no network calls and all artwork and effects are local. A physical first launch in airplane mode was not measured. Test VoiceOver navigation, reduced transparency and increased contrast on the iPad.
- Time a new artist without prompting. Ask them to predict where the ink will pass before the first pull. The automated duration includes simulator and test-runner delays and cannot establish a first-time artist's completion time.
