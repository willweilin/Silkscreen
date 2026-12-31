# Silkscreen 1.0

Open **Silkscreen.xcodeproj** with Xcode 27.3. Choose the **Silkscreen** scheme and an iPad running iPadOS 26 or later. The iPad simulator runs the studio and the room preview. Camera placement requires an ARKit-capable iPad. The source package has no third-party dependencies, network services, downloaded fonts or media.

## Make a first impression

1. Select **Make my first print**. Draw a short ray above the sun. Pick **Make screen** and pull the loose mesh down to the near rail.
2. Draw the metal coater up. A transparent gap is bare mesh. Pass over it again if you want it sealed. Move to the UV machine, slide the film, close the lid and switch it on.
3. Lift the film. Rinse the pale areas. Use **Check light** to see where the mesh has opened. Dry the screen, open the pot and lay down ink.
4. Push the blade away to fill the mesh. Slide in a sheet and lower the frame. Pull only to the middle of the sun, then lift by the lower rail. Lower again to finish the stroke, or keep it short.
5. Choose **Print blue waves**, align the two crosses, then ink, flood and pull again. Keep the print, sign the bottom margin if you like, and save.

On the finished print, **Print another** reuses a screen, including its unwashed spots. **Share 4K** exports just the paper, deposited ink, signature and edition as a 3277 × 4096 PNG. **On my wall** adds an optional frame and mat, changes paper height from 20 to 90 cm, and shares a separate framed PNG with a 4096-pixel long edge. The camera is requested only after selecting AR. Scan a vertical wall and tap to place the print. Pinch or use the size control.

## Drawing on film

Start with **Open studio** for a blank film, or edit a design with the same tools. Tap **Reference** at the top to select an image from Photos or Files. The image fits inside the film and starts at 45% opacity. Adjust the slider to trace it, set it to zero to check your lines, or remove the image. A resized copy stays with the unfinished drawing on this iPad. Making a screen leaves the reference behind. Undoing that step restores it.

Pinch to magnify up to 8×. Slide two fingers to pan. Tap the percentage to fit the film again. The width control remembers separate settings for pen and pixel eraser. Drag the slider for a true-size preview in the centre of the film. The pen smooths small movements and keeps a round tip. The eraser cuts through drawn lines, filled ellipses and starter designs. Undo restores a single pass.

## Earth in Sight

Choose **Open studio → Designs → Earth in Sight**. Stop the rotation or move the angle slider. Use that angle on the film. Print the carbon-black sky, the blue oceans, then the green land. The station is the unprinted paper showing through two concentric rims, trusses and a central hub. The geometry is original and inspired by the artist's memory of a screen-printing class. No movie still or third-party model is included.

## Working independently

The top-left button returns to the studio collection. In-progress prints and kept sheets live in Application Support on this iPad. There is no cloud backup inside the app. Export PNGs before removing it. Each edit creates an undo checkpoint for the current session. Shortcuts are ⌘Z, ⇧⌘Z and ⌘/. Help can change handedness or guidance without replacing the current sheet. **Two pulls** compares two runs with the same screen and ink. Drag over either sheet to inspect where the blade stopped. Practice works on a copy.

For an alternative to a long drag, open **Step controls** from the sliders icon or Help. Set a coating, flood or pull distance, rinse a region, or nudge a stencil. Standard taps also operate the latch, paper, pot and frame. A pressure slider is available for fingers and pointers. The app observes Reduce Motion and uses a light interface with interactive regular glass.

## Implementation map

- `Artwork.swift` and `Orbit.swift` describe vector designs and marks in normalized 4:5 film coordinates. A touch surface accepts coalesced Pencil and finger points. The original paths are rasterized again at export.
- `Materials.swift` stores 480 × 600 fields for coating, opaque artwork, remaining soft binder, aperture, surface ink, ink held in the mesh, and deposits per colour. Each crossed row is integrated once per pass. A lift only changes the presentation. An offset maps each screen to paper.
- `PrintRenderer.swift` synthesizes the fibre relief from a fixed seed for each sheet. The relief modulates local absorption and the spread of edge ink. The renderer processes the print one separation at a time. The model uses optimized Swift and Core Graphics, with SwiftUI Canvas for the moving weave and wet effects.
- `Impression.swift` owns the sheet, stencils and file format. `Studio.swift` handles transitions, local atomic files, undo and practice. `Handwork.swift` converts touch and pressure into tool motion. `WorkSurface.swift` and `Objects*.swift` display the physical tools and press.
- `StudioSound.swift` synthesizes project-specific material sounds with AVFoundation. `Wall*.swift` implements the room, frame renderer and vertical-plane placement using ARKit and RealityKit.

## Authorship and assets

The studio idea, teaching sequence, creative direction and class recollection came from the user and supplied Silkscreen brief. The brief describes earlier AI assistance. OpenAI Codex assisted extensively with design decisions, implementation, original procedural illustrations, sound synthesis, debugging, tests and these notes. The visual direction draws on the user's By Hand and BitSchool references. The interface uses Apple system type, SF Symbols and SwiftUI materials. The icon is an output of the same printing engine. No outside images, models, audio files, fonts or packages are bundled.

This is an AI-assisted development project. The project owner should review and understand the code, make their own substantive contributions, document the assistance accurately, and write any application essays personally. This package does not certify competition eligibility.
