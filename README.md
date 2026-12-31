# Silkscreen 1.0

Open **Silkscreen.xcodeproj** with Xcode 27.3. Choose the **Silkscreen** scheme and an iPad running iPadOS 26 or later. The iPad simulator runs the studio and the room preview. Camera placement requires an ARKit-capable iPad. The app uses Apple frameworks and includes its tutorial photographs. Drawing, tutorial, printing and rendering work locally. Photo credit links open the source pages when tapped.

## Make a first impression

1. Select **Tutorial** and swipe through the workshop photographs and animated steps. Choose **Start tutorial print** on the last page or **Try it now** on the first. Draw a short ray above the sun. Pick **Make screen** and pull the loose mesh down to the near rail.
2. Draw the metal coater up. A transparent gap is bare mesh. Pass over it again if you want it sealed. Move to the UV machine, slide the film, close the lid and switch it on.
3. Lift the film. Rinse the pale areas. Use **Check light** to see where the mesh has opened. Dry the screen, open the pot and lay down ink.
4. Push the blade away to fill the mesh. Slide in a sheet and lower the frame. Pull only to the middle of the sun, then lift by the lower rail. Lower again to finish the stroke, or keep it short.
5. Choose **Print blue waves**, align the two crosses, then ink, flood and pull again. Keep the print, sign the bottom margin if you like, and save.

On the finished print, **Print another** reuses a screen, including its unwashed spots. **Share** exports just the paper, deposited ink, signature and edition as a 3277 × 4096 PNG. **On my wall** adds an optional frame and mat, changes paper height from 20 to 90 cm, and shares a separate framed PNG with a 4096-pixel long edge. The camera is requested only after selecting AR. Scan a vertical wall and tap to place the print. Pinch or use the size control.

## Drawing on film

Choose **Studio → New Print** for blank film. In **Reference**, select Photos or Files. Move the image with one finger. Pinch or turn with two. The paper can extend beyond the clear film. Start at 45% opacity and adjust it to see the lines. **Done** locks the layers together. Reopen **Reference** to reposition, replace or remove the image. A resized copy stays with the unfinished drawing. Making a screen removes the reference and undoing that step restores it.

Pinch, pan and turn the film with two fingers. The full sheet stays clear of the controls. Tap the magnifier for detail work, pinch up to 8× and tap the inward arrows to fit again. Drag the width slider to preview the actual size of the tip in the centre of the film. The pen and pixel eraser remember independent widths. The eraser cuts through drawn lines and starter designs. Undo restores a single pass.

## Making a photo print

Tap **Photo print** on the bench or beside the tools on a blank film. Select an image from Photos or Files, reuse the reference or open **Noon**, **Hibiscus** or **Coast Road**. The examples were made for this app from three original AI-generated study photographs. The same separation code processes these and imported photographs locally.

1. Choose **Black & white** and drag **Threshold** to decide where shadows become solid black. **Grain** introduces fine broken edges. Turn off **Fill the paper** to fit the entire photograph.
2. **Print black base** pulls the first black screen automatically. **Use as film** instead makes a black stencil to edit, expose and pull by hand.
3. After the automatic black pull, choose **Colour layers**. Tap an area in the proof to select its ink, change the swatch or turn the layer off. **Print colours** pulls the chosen screens. The black areas remain open in these colour screens. For freehand work, choose **Add colour** from the press.
4. **Keep print** leads to the signature and edition. The print can then be saved, shared at 4K, framed or placed on a wall. **Print another** lets you reuse an individual screen.

The brush and eraser operate directly on a film. The automatic workflow uses a thresholded luminance map with deterministic grain and up to five spot-colour separations. A saved black proof retains its colour map locally. Reopen it and tap **Colour a copy** to try a new palette. The new impression keeps the original black ink and gets its own signature and edition. When you start a photo print from a film that already has a design or a tracing reference, the original stays on the bench. A photo stencil stores compressed single-channel masks. Standard PNG export contains the printed paper and signature.

## Earth in Sight

Choose **Studio → New Print → Designs → Earth in Sight**. Stop the rotation or move the angle slider. Use that angle on the film. Print the carbon-black sky, the blue oceans, then the green land. The station is the unprinted paper showing through two concentric rims, trusses and a central hub. The geometry is original and inspired by the artist's memory of a screen-printing class. No movie still or third-party model is included.

## Working independently

The house button returns to the bench. The upper row scrolls sideways through unfinished work. Drag a sheet onto the glass trash target and confirm to delete it. In-progress prints and kept sheets live in Application Support on this iPad. There is no cloud backup inside the app. Export PNGs before removing it. Undo and redo work in the current session. Shortcuts are ⌘Z, ⇧⌘Z and ⌘, for Settings. Settings includes handedness, guidance, a cutting mat, step controls and practice. The music note toggles the workshop sounds independently of the silent switch. **Two pulls** compares two runs with the same screen and ink. Drag over either sheet to inspect where the blade stopped. Practice works on a copy.

For an alternative to a long drag, open **Settings → Step controls**. Set a coating, flood or pull distance, rinse a region, or nudge a stencil. Standard taps also operate the latch, paper, pot and frame. A pressure slider is available for fingers and pointers. The app observes Reduce Motion and uses a light interface with interactive regular glass.

## Implementation map

- `Artwork.swift` and `Orbit.swift` describe vector designs and marks in normalized 4:5 film coordinates. A touch surface accepts coalesced Pencil and finger points. The original paths are rasterized again at export.
- `Materials.swift` stores 480 × 600 fields for coating, opaque artwork, remaining soft binder, aperture, surface ink, ink held in the mesh, and deposits per colour. Each crossed row is integrated once per pass. A lift only changes the presentation. An offset maps each screen to paper.
- `PrintRenderer.swift` synthesizes the fibre relief from a fixed seed for each sheet. The relief modulates local absorption and the spread of edge ink. The renderer processes the print one separation at a time. The model uses optimized Swift and Core Graphics. SwiftUI Canvas draws the moving weave. Metal shades the liquid on top.
- `Impression.swift` owns the sheet, stencils and file format. `Studio.swift` handles transitions, local atomic files, undo and practice. `Handwork.swift` converts touch and pressure into tool motion. `WorkSurface.swift` and `Objects*.swift` display the physical tools and press.
- `FilmTools.swift` handles the independent film and tracing transformations. `FrameDepth.swift` projects the rail edges as the frame lifts. `WetSurface.swift` and `WetShader.swift` use Metal for a time-varying free surface, wet highlights, ink ridges, rinse droplets and runoff. The press fields remain the source of truth for ink transfer. The shader source is compiled locally by Metal during warm-up.
- `StudioSound.swift` synthesizes project-specific material sounds with AVFoundation. `Wall*.swift` implements the room, frame renderer and vertical-plane placement using ARKit and RealityKit.

## Authorship and assets

The studio idea, teaching sequence, creative direction and class recollection came from the user and supplied Silkscreen brief. The brief describes earlier AI assistance. OpenAI Codex assisted extensively with design decisions, implementation, original procedural illustrations, sound synthesis, debugging, tests and these notes. The visual direction draws on the user's By Hand and BitSchool references. The interface uses Apple system type, SF Symbols and SwiftUI materials. The icon is an output of the same printing engine. The BHwalnut texture comes from the project owner’s By Hand asset catalog and is lightened at display time. The tutorial credits are available from its information button.

This is an AI-assisted development project. The project owner should review and understand the code, make their own substantive contributions, document the assistance accurately, and write any application essays personally. This package does not certify competition eligibility.

## Tutorial photographs

The tutorial displays these Wikimedia Commons images in cropped frames. Their licenses apply to the respective photographs.

- Scrud123, [Register a screen print using acetate](https://commons.wikimedia.org/wiki/File:Register_a_screen_print_using_acetate.jpg), [Screen print squeegee hand bench](https://commons.wikimedia.org/wiki/File:Screen_print_squeegee_hand_bench.jpg) and [Squeegee and ink for screen printing](https://commons.wikimedia.org/wiki/File:Squeegee_and_ink_for_screen_printing.jpg), [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
- Ahmad Ali Karim, [Screen printing demonstration at TEDxUTM](https://commons.wikimedia.org/wiki/File:Screen_printing_demonstration_at_TEDxUTM.jpg), [CC0](https://creativecommons.org/publicdomain/zero/1.0/), resized.
- Manolis Angelakis, [OSCAL 2017 silkscreen printed materials 28](https://commons.wikimedia.org/wiki/File:OSCAL_2017_silkscreen_printed_materials_28.jpg), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), resized.
