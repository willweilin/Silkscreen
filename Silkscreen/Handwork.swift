import SwiftUI
import UIKit

extension Studio {
    var instruction: String {
        if editingReference && work.reference != nil {
            return "Drag to move. Pinch and turn to fit. Tap Done to lock."
        }
        if stage == .draw && tool == .fill {
            return missedFill
                ? "That area is open. Close the gap with the pen first."
                : "Tap inside a closed outline to fill it with black."
        }
        return switch stage {
        case .draw:
            work.film.motif == .sun
                ? "Give the sun a few rays. Or draw something of your own."
                : "Draw in black where you want ink to pass through."
        case .stretch: "Pull the loose mesh down to the bottom rail."
        case .coat:
            if work.press.coating > 0.999 {
                "The emulsion is even. Move the screen to the UV bed."
            } else if work.coater.y == 0 {
                "A strip is bare. Drag down and coat it again."
            } else {
                "Pull up to coat the mesh with light-sensitive emulsion."
            }
        case .position: "Position the film, then drag the lid closed."
        case .closed:
            exposing
                ? "Light hardens the uncovered emulsion."
                : "Press the dark switch on the side to expose the screen."
        case .peel: "Lift off the film. The emulsion beneath your drawing is still soft."
        case .wash:
            work.press.washProgress > 0.998
                ? "The stencil is clear. Dry the screen before inking."
                : "Drag the hose onto the screen and rinse away the soft emulsion."
        case .load: inkChosen ? "Lift the lid off the ink pot." : "Choose an ink, then lift the lid."
        case .bead:
            work.press.hasPlacedInk
                ? "Add more ink along the line or push the blade up to spread it."
                : "Drag the knife along the dotted line. Gaps will stay unprinted."
        case .flood: "Push the blade up to fill the open mesh with ink."
        case .paper: "Slide a clean sheet against the stops."
        case .lower: "Pull the squeegee toward you."
        case .pull:
            if work.blade > 0.995 {
                "Lift the bottom rail to see your print."
            } else if work.blade > 0 {
                "Continue the pull or lift the wooden frame to look."
            } else if lesson == .pair {
                firstPull == nil
                    ? "Stop halfway down, then lift the frame." : "Pull all the way down, then lift the frame."
            } else {
                "Pull the squeegee toward you."
            }
        case .reveal:
            if lesson == .pair {
                firstPull == nil ? "Try the same screen on a fresh sheet." : "Compare where the blade stopped."
            } else if work.skippedInk {
                "The blade went all the way. Gaps in the ink left bare paper."
            } else if work.canFinishPull {
                "Keep the partial print or lower the screen to pull again."
            } else {
                work.guidedWaves && guided
                    ? "Use a second screen for the blue waves." : "Keep your print or add a layer."
            }
        case .register: "Slide the new stencil until the two crosses line up."
        case .rack: "Sign the lower right corner and give your print a name."
        case .kept: "Your print is saved in the studio."
        case .compare: "Drag across each print to trace the blade."
        }
    }

    // VoiceOver activation acts on the current tool without opening another panel.
    func activateSurface() {
        switch stage {
        case .coat:
            checkpoint()
            work.press.coat(from: work.coater, to: .init(x: 0.5, y: 0))
            work.coater = .init(x: 0.5, y: 0)
        case .wash:
            checkpoint()
            for index in 0...6 {
                let x = CGFloat(index) / 6
                work.press.wash(from: .init(x: x, y: 0), to: .init(x: x, y: 1), strength: 1)
            }
        case .bead:
            if !work.press.hasPlacedInk {
                checkpoint()
                work.press.placeInk(from: 0, to: 1)
            }
            startFlood()
        case .flood:
            let p = CGPoint(x: 0.5, y: 0)
            begin(.init(x: 0.5, y: 1), force: nil)
            drag(p, force: nil)
            end(p)
        case .pull:
            if work.blade == 1 {
                lift()
            } else {
                checkpoint()
                work.pull(to: min(1, work.blade + 0.25), pressure: pressure)
            }
        default: return
        }
        refreshMesh()
        save()
    }

    func begin(_ p: CGPoint, force: CGFloat?) {
        guard !touching, !exposing, !drying else { return }
        if stage == .closed { return }
        if stage == .load { return }
        if stage == .kept || stage == .compare { return }
        if stage == .draw && (!(0...1).contains(p.x) || !(0...1).contains(p.y)) { return }
        if stage == .rack && !PrintMargin.signingArea.contains(p) { return }
        gestureStage = stage
        touching = true
        origin = p
        last = p
        lastTime = CACurrentMediaTime()
        raising = stage == .pull && work.blade > 0 && p.y >= 0.993 + work.registration.y
        if stage != .draw { checkpoint() }
        switch stage {
        case .draw:
            missedFill = false
            if tool != .fill {
                draft = Mark(points: [p], width: nibWidth, brush: tool == .pen ? .technical : .erase)
                draft?.pressure(force)
            }
        case .rack:
            var pen = Mark(points: [PrintMargin.penPoint(p)], width: 0.0044, brush: .fountain)
            pen.pressure(force)
            work.signature.append(pen)
        case .stretch: originalY = work.tension
        case .coat: originalY = work.coater.y
        case .pull, .flood:
            originalY = work.blade
            if raising {
                refreshPaper()
            } else {
                withAnimation(.snappy(duration: 0.14)) { flex = force ?? pressure }
            }
        case .position: last = work.film.offset
        case .register: last = work.registration
        case .wash: wash(p)
        case .bead:
            previousInkX = nil
            if p.y >= 1 + work.registration.y && work.press.hasPlacedInk {
                gestureStage = .flood
                originalY = 1
                work.blade = 1
                work.stage = .flood
                click(.rubber)
            } else {
                inkAt(p)
            }
        case .lower: originalY = work.lifted
        case .paper: slideDistance = 0
        default: break
        }
    }

    private func inkAt(_ touch: CGPoint) {
        // The stencil, guide and knife share the frame's registration offset.
        // Store the dab in frame coordinates, then register it once on paper.
        let point = CGPoint(x: touch.x - work.registration.x, y: touch.y - work.registration.y)
        knife = point
        guard (0.825...1.025).contains(point.y), (-0.06...1.06).contains(point.x) else {
            previousInkX = nil
            return
        }
        let x = min(1, max(0, point.x))
        if previousInkX == nil { click(.ink) }
        if previousInkX != x {
            work.press.placeInk(from: previousInkX ?? x, to: x)
            previousInkX = x
            refreshMesh()
        }
    }

    private func wash(_ p: CGPoint) {
        spray = p
        // A segment carries a full dose through its centre even when an entire stroke
        // arrives in one event. A resting nozzle builds coverage over successive ticks.
        let dose: CGFloat = p == last ? 0.7 : 1
        work.press.wash(from: last, to: p, strength: dose)
        last = p
        refreshMesh()
    }
    func holdWater() {
        guard touching, let spray, stage == .wash else { return }
        wash(spray)
        if !muted { sound.scrub(.water, speed: 1) }
    }
    func drag(_ p: CGPoint, force: CGFloat?) {
        guard gestureStage == stage, touching else { return }
        if stage == .draw {
            let count = draft?.points.count
            draft?.sample(p, zoom: viewport.scale)
            if draft?.points.count != count { draft?.pressure(force) }
            return
        }
        guard let baseline = undoStack.last else { return }
        let dy = p.y - origin.y
        let dx = p.x - origin.x
        // A hand may regrip anywhere. Snap only the last 2.5% of the tool's
        // travel, never the finger's distance from the edge of the frame.
        let travel = min(1, max(0, originalY + dy))
        let upward = dy < 0 && travel <= 0.025 ? 0 : travel
        let downward = dy > 0 && travel >= 0.975 ? 1 : travel
        let time = CACurrentMediaTime()
        let speed = hypot(p.x - last.x, p.y - last.y) / max(time - lastTime, 0.001)
        lastTime = time
        func friction(_ noise: StudioSound.Effect) {
            if !muted && speed > 0.008 { sound.scrub(noise, speed: speed) }
        }
        switch stage {
        case .rack:
            guard let i = work.signature.indices.last else { return }
            var stroke = work.signature[i]
            let old = stroke.points.count
            stroke.sample(PrintMargin.penPoint(p), zoom: 1)
            if stroke.points.count != old { stroke.pressure(force, velocity: speed) }
            work.signature[i] = stroke
        case .stretch:
            work.tension = max(0.1, downward)
            friction(.fabric)
        case .coat:
            let x = max(0.37, min(0.63, baseline.coater.x + dx))
            let next = CGPoint(
                x: abs(x - 0.5) < 0.045 ? 0.5 : x,
                y: upward)
            work.press.coat(from: work.coater, to: next)
            work.coater = next
            friction(.metal)
            refreshMesh()
        case .position, .register:
            let alignment = stage == .register
            let bound: CGFloat = alignment ? 0.067 : 0.13
            func axis(_ a: CGFloat) -> CGFloat { abs(a) < 0.009 ? 0 : min(bound, max(-bound, a)) }
            let offset = CGPoint(x: axis(last.x + dx), y: axis(last.y + dy))
            if alignment { work.registration = offset } else { work.film.offset = offset }
        case .wash:
            wash(p)
            if !muted { sound.scrub(.water, speed: 1) }
        case .bead: inkAt(p)
        case .flood:
            if upward < work.blade {
                work.press.flood(from: work.blade, to: upward)
                work.blade = upward
                friction(.rubber)
                refreshMesh()
            }
        case .pull:
            if raising {
                work.lifted = max(0, min(1, -dy * 1.19))
            } else {
                flex = force ?? pressure
                if downward > work.blade {
                    work.pull(to: downward, pressure: flex)
                    friction(.rubber)
                    refreshMesh()
                }
            }
        case .paper: slideDistance = min(1, max(0, -dy * 2.4))
        case .lower: work.lifted = max(0, min(1, originalY - dy))
        default: break
        }
        if stage != .register && stage != .position { last = p }
    }

    func cancelHandwork() {
        guard touching else { return }
        if gestureStage == .draw {
            draft = nil
            touching = false
            gestureStage = nil
            return
        }
        if gestureStage == stage, let baseline = undoStack.popLast() { work = baseline }
        touching = false
        gestureStage = nil
        raising = false
        flex = 0
        knife = nil
        spray = nil
        sound.release()
        refresh()
        save()
    }
    func end(_ p: CGPoint) {
        guard touching && gestureStage == stage else {
            cancelHandwork()
            return
        }
        touching = false
        gestureStage = nil
        sound.release()
        withAnimation(.snappy(duration: 0.19)) {
            flex = 0
            spray = nil
            knife = nil
        }
        switch stage {
        case .draw:
            var mark = draft
            draft = nil
            if tool == .fill {
                guard hypot(p.x - origin.x, p.y - origin.y) < 0.035 else { return }
            } else {
                if mark?.brush == .erase && !hasInk { return }
                if mark?.points.last != p { mark?.points.append(p) }
            }
            guard let next = PixelFilm(editing: work.film, stroke: mark, bucket: tool == .fill ? origin : nil)
            else {
                missedFill = tool == .fill
                return
            }
            checkpoint()
            work.film.raster = next
            work.film.marks = []
            work.film.plate = nil
            refreshFilm()
        case .stretch:
            if work.tension >= 0.90 {
                withAnimation(easing) { work.tension = 1 }
                move(.coat, checkpoint: false, effect: .latch)
            }
        case .peel: move(.wash, checkpoint: false, effect: .slide)
        case .bead:
            previousInkX = nil
        case .flood:
            if work.blade <= 0.025 {
                work.press.flood(from: work.blade, to: 0)
                work.blade = 0
                if work.films.isEmpty { move(.paper, checkpoint: false) } else { insertSheet(checkpoint: false) }
            }
        case .paper:
            if p.y - origin.y < -0.13 {
                insertSheet(checkpoint: false)
            } else {
                withAnimation(easing) { slideDistance = 0 }
            }
        case .lower:
            _ = undoStack.popLast()
            lower()
        case .pull:
            if raising {
                if work.lifted > 0.16 || (work.blade > 0 && abs(p.y - origin.y) < 0.012) {
                    lift()
                } else {
                    withAnimation(easing) { work.lifted = 0 }
                    _ = undoStack.popLast()
                }
            } else {
                refreshPaper()
            }
        case .reveal:
            if p.y - origin.y > 0.2 {
                _ = undoStack.popLast()
                lower()
            } else {
                _ = undoStack.popLast()
            }
        default: break
        }
        raising = false
        save()
    }
}

// A single direct touch holds the tool. Pencil supersedes a resting finger.
// Sampling coalesced points preserves fast curves without extrapolating ink.
struct TouchSurface: UIViewRepresentable {
    let studio: Studio
    var inset: CGFloat
    func makeUIView(context: Context) -> InputView { InputView(studio: studio, inset: inset) }
    func updateUIView(_ uiView: InputView, context: Context) { uiView.inset = inset }

    final class InputView: UIView {
        var studio: Studio
        var inset: CGFloat
        weak var active: UITouch?
        var lastPencil = -10.0
        private var pinch: (UITouch, UITouch, CGPoint, CGFloat, CGFloat, FilmViewport)?
        private var movingPhoto: (CGPoint, FilmViewport)?
        var space: CGSize {
            let width = max(1, bounds.width - 2 * inset)
            return CGSize(
                width: max(1, (bounds.width - 12) / width), height: max(1, (bounds.height - 12) / (width * 1.25)))
        }
        private var editing: Bool { studio.editingReference && studio.stage == .draw }
        private func target(_ touch: UITouch) -> CGPoint {
            editing ? location(touch) : rawPoint(touch)
        }
        private func pair(_ a: UITouch, _ b: UITouch) -> (CGPoint, CGFloat, CGFloat) {
            let x = target(a)
            let y = target(b)
            return (
                CGPoint(x: (x.x + y.x) / 2, y: (x.y + y.y) / 2),
                max(0.001, hypot(x.x - y.x, (x.y - y.y) * 1.25)), atan2((y.y - x.y) * 1.25, y.x - x.x)
            )
        }
        init(studio: Studio, inset: CGFloat) {
            self.studio = studio
            self.inset = inset
            super.init(frame: .zero)
            isMultipleTouchEnabled = true
            isOpaque = false
            isAccessibilityElement = false
        }
        required init?(coder: NSCoder) { nil }
        func location(_ touch: UITouch) -> CGPoint {
            let point = rawPoint(touch)
            return studio.stage == .draw ? studio.viewport.filmPoint(point) : point
        }
        private func rawPoint(_ touch: UITouch) -> CGPoint {
            let p = touch.preciseLocation(in: self)
            let top = (bounds.height - (bounds.width - inset * 2) * 1.25) / 2
            return CGPoint(
                x: (p.x - inset) / max(1, bounds.width - inset * 2),
                y: (p.y - top) / max(1, bounds.height - top * 2))
        }
        func pressure(_ touch: UITouch) -> CGFloat? {
            guard touch.type == .pencil && touch.maximumPossibleForce > 0 && touch.force > 0 else { return nil }
            return min(1, 0.47 + 0.67 * touch.force / touch.maximumPossibleForce)
        }
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let t = touches.first(where: { $0.type == .pencil }) ?? touches.first else { return }
            if t.type == .pencil {
                lastPencil = t.timestamp
                pinch = nil
                if active != nil {
                    studio.cancelHandwork()
                    active = nil
                }
            } else {
                guard active?.type != .pencil, pinch == nil else { return }
                if studio.stage == .draw, let all = event?.touches(for: self) {
                    let tips = all.filter {
                        $0.type == .direct && $0.majorRadius <= 43 && $0.phase != .ended && $0.phase != .cancelled
                    }
                    if tips.count == 2, let a = tips.first, let b = tips.first(where: { $0 !== a }) {
                        studio.cancelHandwork()
                        active = nil
                        movingPhoto = nil
                        let (centre, span, angle) = pair(a, b)
                        pinch = (
                            a, b, centre, span, angle,
                            editing ? studio.work.reference?.placement ?? FilmViewport() : studio.viewport
                        )
                        return
                    }
                }
                guard active == nil, t.timestamp - lastPencil >= 0.45, t.majorRadius <= 43 else { return }
            }
            active = t
            if editing {
                movingPhoto = (location(t), studio.work.reference?.placement ?? FilmViewport())
            } else {
                studio.begin(location(t), force: pressure(t))
            }
        }
        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let (a, b, start, span, angle, initial) = pinch, studio.stage == .draw {
                let (centre, distance, turn) = pair(a, b)
                let delta = atan2(sin(turn - angle), cos(turn - angle))
                let next = initial.moving(
                    from: start, to: centre, ratio: distance / span, angle: delta, space: space,
                    reference: editing)
                if editing { studio.work.reference?.placement = next } else { studio.viewport = next }
                return
            }
            guard let t = active, touches.contains(t) else { return }
            if editing, let (start, original) = movingPhoto {
                // Read stage and transform before taking a mutable access to work.
                let mapped = location(t)
                let next = original.moving(from: start, to: mapped, ratio: 1, reference: true)
                studio.work.reference?.placement = next
                return
            }
            let samples =
                studio.stage == .draw || studio.stage == .rack ? event?.coalescedTouches(for: t) ?? [t] : [t]
            for sample in samples { studio.drag(location(sample), force: pressure(sample)) }
        }
        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let pair = pinch, touches.contains(pair.0) || touches.contains(pair.1) { pinch = nil }
            guard let t = active, touches.contains(t) else { return }
            if t.type == .pencil { lastPencil = t.timestamp }
            if movingPhoto != nil {
                movingPhoto = nil
                active = nil
                return
            }
            studio.drag(location(t), force: pressure(t))
            studio.end(location(t))
            active = nil
        }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let pair = pinch, touches.contains(pair.0) || touches.contains(pair.1) { pinch = nil }
            guard let t = active, touches.contains(t) else { return }
            movingPhoto = nil
            studio.cancelHandwork()
            active = nil
        }
    }
}
