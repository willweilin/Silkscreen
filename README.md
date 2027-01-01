# Silkscreen 1.0 · Build 5

Silkscreen is an iPad screen-printing studio. Open **Silkscreen.xcodeproj** in Xcode 27.3, select **Silkscreen** and choose an iPad running iPadOS 26 or later. The simulator supports the studio and the room preview. Live wall placement needs a compatible iPad with a camera. The source ZIP omits the developer team. Select a team for a device build from the ZIP.

## A first print

1. Open **Tutorial**. Swipe through the five photographs and animated demonstrations. On the last page, choose **Start tutorial print**. Add a ray to the sun and tap **Make screen**.
2. Stretch the mesh down to the lower rail. Pull the coater up. If the blade misses an edge, the emulsion stays where the blade last touched it. Use **Coat again** to go back over it.
3. Tap **UV machine**, position the film, drag the lid shut and press the dark switch. After exposure, lift the film. Drag the hose over the pale areas, then tap **Dry screen**. Any soft emulsion you leave behind can block ink.
4. Pick an ink from the tray and lift the pot lid. Dab or drag the knife along the dotted line. You can return to add more ink before pushing the squeegee up. A gap in the bead can leave a gap in the print.
5. Slide in paper. Pull the blade toward you, then lift the lower rail. Try stopping halfway through the sun. **Lower again** lets you finish that stroke on the same sheet.
6. Choose **Print blue waves** to place a second screen. Line up the crosses or intentionally leave the colors a little out of register. Lay down blue ink, push up, pull down and lift.
7. Tap **Keep print**. Add a name and sign in the lower right corner, then **Save print**. **Print another** reuses a screen on fresh paper, including the imperfections in the stencil.

## Your own film

**Studio → New Print** starts with a blank transparent sheet. Use two fingers to move, rotate and zoom up to 500%. The film can pass behind the controls. One finger or Apple Pencil draws. The technical pen has subtle pressure variation. The width control previews the tip. **Fill** adds black inside a closed outline. If the area reaches the edge, close the outline first. The pixel eraser has its own width.

Tap **Image** to choose a reference in Photos. Move it with one finger or pinch and turn it with two. The photo may extend past the sheet. Adjust opacity and tap **Done** to lock it to the film. Tap **Image** again to move, replace or remove it. A resized copy stays with the work for future layers and sheets. The reference is excluded from the stencil and PNG. **Add layer** opens fresh film over your previous ink.

Press and hold **New Print** for starter films. **Earth in Sight** draws on a memory from the artist’s screen-printing class. Pause the station or use the rotation slider to pick its angle. Print the black sky, blue oceans and green land. The station appears where the paper shows through the ink. The geometry is original.

## Bench and practice

**Bench** returns to the library. Scroll sideways through drafts or down through finished prints. To delete, hold a sheet briefly, drag it onto the glass trash target, then confirm. Tap **Info** to switch handedness, change guidance or practice a step. Practice uses a copy of the current film or a sun when the film is blank. **Two pulls** compares two attempts. Close practice to return to the original. The speaker toggles workshop sounds. Keyboard shortcuts include ⌘Z, ⇧⌘Z and ⌘, for Info.

Drafts, reference copies and saved prints live in Application Support on this iPad. Undo and redo last for the current session. Export important prints before removing the app. The app does not include a cloud backup.

## Sharing and wall placement

**Share** on a saved print exports a 3277 × 4096 PNG with the paper, ink, title and signature. **On my wall** offers bare paper, oak, black and white frames, an optional mat and a paper height of 20–90 cm. The chosen finish appears on the bench. **Share** in the room exports the finished artwork with a 4096-pixel long edge. The room stays out of both exports.

For **View in AR**, grant camera access, slowly scan a vertical wall and tap to place the print. Pinch to resize. The camera button opens a share sheet for a snapshot of the camera view and virtual artwork. This snapshot uses the AR view’s resolution.

## Implementation

- `PixelFilm.swift` stores compressed 8-bit coverage at 3277 × 4096. `Handwork.swift` handles coalesced touch samples and tool movement. `FilmTools.swift` separates the film and photo transforms.
- `Materials.swift` tracks the coating, stencil, ink and paper deposits on a 480 × 600 grid, with a separate ink supply for each column. `WetSurface.swift` and `WetShader.swift` run the real-time Metal effects. Liquid behavior is an approximation. `StudioSound.swift` synthesizes sound effects on a dedicated audio queue.
- `FrameDepth.swift` projects the rails about a shared hinge. `ObjectUVPress.swift` draws the exposure unit. The workshop combines projected objects, textures and shading. `WallCamera.swift` uses ARKit and RealityKit.
- `PrintRenderer.swift` uses the sheet’s seed for paper fibers and ink absorption. `Impression.swift` handles paper, signatures and local files. `LegacyPlate.swift` reads earlier saved plates. See [Verification.md](Verification.md) for test coverage and limitations.

## Authorship and assets

The concept, teaching sequence, creative direction and classroom recollection came from the project owner and the supplied Silkscreen brief. The brief describes earlier AI assistance. OpenAI Codex contributed extensively to design decisions, implementation, procedural illustrations, sound synthesis, debugging, tests and documentation. The visual direction draws on By Hand and BitSchool. The interface uses Apple system type, SF Symbols, a custom fill icon and SwiftUI materials. The app icon comes from the printing engine.

The worktop uses the [White Maple Veneer](https://polyhaven.com/a/white_maple_veneer) photograph from Poly Haven. The room uses [Rachel Claire’s sofa photograph](https://www.pexels.com/photo/interior-of-sofa-with-pillows-in-room-4846459/). See [WallCredits.md](WallCredits.md) for its source and license. Tutorial photo credits are also available in the app.

Review the code and document AI assistance accurately before any submission. This project does not certify competition eligibility.

## Tutorial photographs

The tutorial displays these Wikimedia Commons images in cropped frames. Their licenses apply to the respective photographs.

- Scrud123, [Register a screen print using acetate](https://commons.wikimedia.org/wiki/File:Register_a_screen_print_using_acetate.jpg), [Screen print squeegee hand bench](https://commons.wikimedia.org/wiki/File:Screen_print_squeegee_hand_bench.jpg) and [Squeegee and ink for screen printing](https://commons.wikimedia.org/wiki/File:Squeegee_and_ink_for_screen_printing.jpg), [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
- Ahmad Ali Karim, [Screen printing demonstration at TEDxUTM](https://commons.wikimedia.org/wiki/File:Screen_printing_demonstration_at_TEDxUTM.jpg), [CC0](https://creativecommons.org/publicdomain/zero/1.0/), resized.
- Manolis Angelakis, [OSCAL 2017 silkscreen printed materials 28](https://commons.wikimedia.org/wiki/File:OSCAL_2017_silkscreen_printed_materials_28.jpg), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), resized.
