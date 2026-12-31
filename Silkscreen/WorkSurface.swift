import SwiftUI

struct WorkSurface: View {
    @Bindable var studio: Studio
    let space: Namespace.ID
    let width: CGFloat
    var canvasSize: CGSize = .zero
    var workspace: CGSize {
        if stage == .draw && canvasSize != .zero { return canvasSize }
        return .init(width: width * 1.128, height: width * 1.469)
    }
    var height: CGFloat { width * 1.215 }
    var rail: CGFloat { width * 0.07 }
    var w: CGFloat { width * 0.86 }
    var h: CGFloat { w * 1.25 }
    var item: Impression { studio.work }
    var stage: Station { item.stage }
    var travel: AnyTransition {
        studio.reduced ? .opacity : .offset(x: width * 0.18, y: width * 0.032).combined(with: .opacity)
    }

    var body: some View {
        ZStack {
            if stage.onRack {
                if stage == .rack { rack.transition(travel) }
                finished
                    .matchedGeometryEffect(id: "sheet-\(item.id)", in: space)
                    .transition(travel)
            } else if stage == .draw {
                drawing.allowsHitTesting(false).transition(.opacity)
            } else {
                if stage.onBed {
                    ExposureBox(
                        closed: stage == .closed, running: studio.exposing, width: width, height: height,
                        reduced: studio.reduced, start: studio.expose
                    )
                    .transition(travel)
                }
                if stage == .wash { basin.transition(travel) }
                if stage.hasSheet || stage == .paper && studio.slideDistance > 0
                    || !item.films.isEmpty && stage.isInk
                {
                    PrintSheet(image: studio.paper)
                        .frame(width: w, height: h)
                        .overlay { if stage == .register { RegistrationMarks(tint: .black) } }
                        .offset(y: stage == .paper ? (1 - studio.slideDistance) * h * 0.21 : 0)
                        .opacity(stage == .paper ? studio.slideDistance : 1)
                        .transition(studio.reduced ? .opacity : .offset(y: h * 0.14).combined(with: .opacity))
                }
                if stage == .paper || stage == .lower || stage == .pull || stage == .reveal { stops }
                liftedScreen
                if stage == .pull && item.blade > 0.001 && item.lifted < 0.05 && !studio.touching {
                    RailGrip().offset(
                        x: item.registration.x * w, y: height / 2 + w * 0.042 + item.registration.y * h
                    )
                    .transition(.opacity.combined(with: .offset(y: 6)))
                }
                if stage == .position || stage == .peel {
                    Acetate(image: studio.mask, sheen: item.film.offset.x * 2 + 0.15, isShadow: true)
                        .frame(width: w, height: h)
                        .offset(x: item.film.offset.x * w, y: item.film.offset.y * h)
                        .transition(travel)
                }
                if stage.onBed {
                    BoxLid()
                        .frame(width: width * 1.026, height: height * 1.018)
                        .rotation3DEffect(
                            .degrees(stage == .closed || studio.reduced ? 0 : -89.9),
                            axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.08
                        )
                        .opacity(stage == .closed ? 1 : 0)
                }
                tools.allowsHitTesting(false)
                if stage == .position && studio.guided { crossSection }
            }
            if stage != .closed && stage != .kept {
                TouchSurface(studio: studio, inset: (workspace.width - w) / 2)
                    .frame(width: workspace.width, height: workspace.height)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Work surface")
                    .accessibilityValue(studio.instruction)
                    .accessibilityIdentifier("workSurface")
                    .accessibilityAction(named: "Use step controls") { studio.fineControls = true }
                    .accessibilityAction { studio.fineControls = true }
            }
        }
        .frame(width: width, height: height)
        .onChange(of: canvasSize) { _, _ in
            if stage == .draw {
                studio.viewport = FilmViewport()
                studio.detail = false
            }
        }
        .onGeometryChange(
            for: CGRect.self,
            of: { proxy in
                proxy.frame(in: .named("bench")).insetBy(dx: rail, dy: rail)
            }
        ) { studio.screenRect = $0 }
        .task(id: studio.spray != nil) {
            while studio.spray != nil && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(90))
                if !Task.isCancelled { studio.holdWater() }
            }
        }
    }

    private var drawing: some View {
        let view = studio.viewport
        let diameter = w * studio.nibWidth * view.scale
        return ZStack {
            ZStack {
                if !item.films.isEmpty { PrintSheet(image: studio.paper).opacity(0.27) }
                if let image = studio.referenceImage, let ref = item.reference {
                    let placed = ref.placement ?? FilmViewport()
                    let factor = min(w / CGFloat(image.width), h / CGFloat(image.height))
                    Image(decorative: image, scale: 1).resizable().interpolation(.high)
                        .frame(width: CGFloat(image.width) * factor, height: CGFloat(image.height) * factor)
                        .background(.white)
                        .opacity(ref.opacity)
                        .overlay {
                            if studio.editingReference {
                                Rectangle().stroke(
                                    Color.studioRed,
                                    style: StrokeStyle(lineWidth: 1.5 / placed.scale, dash: [6, 5]))
                            }
                        }
                        .rotationEffect(.radians(placed.rotation))
                        .scaleEffect(placed.scale)
                        .offset(x: w * placed.pan.x, y: h * placed.pan.y)
                }
                Acetate(image: nil, sheen: 0)
                    .background(.white.opacity(0.31))
                    .matchedGeometryEffect(id: "film", in: space)
            }
            .frame(width: w, height: h)
            .rotationEffect(.radians(view.rotation))
            .scaleEffect(view.scale)
            .offset(x: w * view.pan.x, y: h * view.pan.y)

            ZStack {
                FilmInk(
                    film: item.film, revision: studio.mask, width: w, zoom: view.scale, shift: view.pan,
                    rotation: view.rotation
                )
                .equatable()
                if let draft = studio.draft {
                    FilmInk(draft: draft, width: w, zoom: view.scale, shift: view.pan, rotation: view.rotation)
                        .blendMode(draft.brush == .erase ? .destinationOut : .normal)
                }
            }.compositingGroup()
            if studio.previewNib || studio.draft?.brush == .erase {
                let position = studio.previewNib ? nil : studio.draft?.points.last
                let erase = studio.tool == .eraser
                Circle().fill(erase ? .white.opacity(0.25) : Color.graphite)
                    .strokeBorder(erase ? .black : .clear, lineWidth: 1)
                    .overlay { Circle().stroke(.white, lineWidth: 0.75) }
                    .frame(width: diameter, height: diameter)
                    .offset(
                        x: position.map { view.screenPoint($0).x * w } ?? 0,
                        y: position.map { view.screenPoint($0).y * h } ?? 0
                    )
                    .allowsHitTesting(false)
            }
        }.frame(width: workspace.width, height: workspace.height).clipped().matchedGeometryEffect(
            id: "sheet-\(item.id)", in: space)
    }

    private var finished: some View {
        PrintSheet(image: studio.paper)
            .frame(width: w, height: h)
            .overlay {
                if stage == .rack {
                    LiveMarks(marks: item.signature)
                    Text(item.edition).font(.custom("Georgia-Italic", size: w * 0.031))
                        .frame(width: w * 0.42, alignment: .leading).offset(x: -w * 0.204, y: h * 0.433)
                    if item.signature.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "pencil.tip")
                            Text("Sign here")
                        }
                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        .offset(x: w * 0.25, y: h * 0.425).allowsHitTesting(false)
                    }
                }
            }
    }
    private var rack: some View {
        ZStack {
            HStack {
                ForEach(0..<2, id: \.self) { i in
                    if i == 1 { Spacer() }
                    Capsule().fill(
                        LinearGradient(colors: [.gray, .white, .gray], startPoint: .leading, endPoint: .trailing)
                    )
                    .frame(width: 8)
                }
            }
            VStack {
                ForEach(0..<10, id: \.self) { i in
                    if i != 0 { Spacer() }
                    Capsule().fill(
                        LinearGradient(
                            colors: [.white, .init(white: 0.83), .init(white: 0.70)], startPoint: .top,
                            endPoint: .bottom)
                    )
                    .frame(height: 6)
                }
            }
        }
        .frame(width: width * 1.04, height: height * 0.97)
        .shadow(color: .black.opacity(0.24), radius: 4, x: 3, y: 7)
    }
    private var basin: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(
                LinearGradient(
                    colors: studio.light
                        ? [.white, .white] : [Color(white: 0.61), Color(white: 0.89), Color(white: 0.74)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            .strokeBorder(
                LinearGradient(colors: [.white, .gray, .white], startPoint: .top, endPoint: .bottom), lineWidth: 6
            )
            .overlay {
                RoundedRectangle(cornerRadius: 24).stroke(.black.opacity(0.18), lineWidth: 1)
            }
            .frame(width: width * 1.097, height: height * 1.079)
            .sheetShadow()
    }
    private var stops: some View {
        HStack {
            ForEach(0..<2, id: \.self) { i in
                if i == 1 { Spacer() }
                RoundedRectangle(cornerRadius: 4).fill(
                    .linearGradient(colors: [.gray, .black, .gray], startPoint: .top, endPoint: .bottom)
                )
                .frame(width: width * 0.14, height: width * 0.048)
                .shadow(radius: 2, y: 2)
            }
        }.frame(width: width * 0.74).offset(y: -height * 0.498)
    }

    private var liftedScreen: some View {
        let up = item.lifted
        let offset = item.registration
        let register = stage == .register
        let floated = stage == .paper || stage == .lower || stage == .flood
        return ZStack {
            ZStack {
                ZStack {
                    if stage == .stretch {
                        ZStack {
                            LinearGradient(
                                colors: [
                                    Color(white: 0.9), Color(white: 0.73), Color(white: 0.971), Color(white: 0.78),
                                ], startPoint: .topLeading, endPoint: .bottomTrailing)
                            SilkWeave(tension: item.tension)
                        }
                        .frame(width: w, height: h * item.tension)
                        .overlay(alignment: .bottom) {
                            Capsule().fill(
                                .linearGradient(
                                    colors: [.gray, .white, .gray], startPoint: .top, endPoint: .bottom)
                            )
                            .frame(height: 8).shadow(radius: 3, y: 3)
                        }
                        .offset(y: -h * (1 - item.tension) / 2)
                    } else {
                        if !register {
                            Color(white: 0.93).opacity(studio.light ? 0 : 0.36)
                        }
                        if let mesh = studio.mesh {
                            Image(decorative: mesh, scale: 1).resizable().interpolation(.high)
                                .opacity(register ? 0.28 : 1)
                        }
                        SilkWeave(blade: item.blade, force: studio.flex)
                        if register {
                            if let image = studio.mask {
                                Image(decorative: image, scale: 1).resizable().renderingMode(.template)
                                    .foregroundStyle(item.ink.color.opacity(0.79))
                                    .offset(x: item.film.offset.x * w, y: item.film.offset.y * h)
                            }
                            RegistrationMarks(tint: offset == .zero ? .green : .studioRed)
                        }
                        if [.wash, .coat, .pull, .bead, .flood, .paper, .lower, .reveal].contains(stage) {
                            WetSurface(studio: studio).allowsHitTesting(false)
                        }
                        if studio.drying { DryingSheen(reduced: studio.reduced) }
                    }
                }
                .frame(width: w, height: h)
                .clipped()
                .overlay {
                    Rectangle().strokeBorder(.black.opacity(0.44), lineWidth: w * 0.016)
                        .blur(radius: w * 0.015).offset(x: w * 0.008, y: w * 0.016).clipped()
                }
                WoodenRailFrame()
            }
            .frame(width: width, height: height)
            .rotation3DEffect(
                .degrees(studio.reduced ? 0 : 85 * up), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0)
            FrameDepth(lift: studio.reduced ? 0 : up)
        }
        .frame(width: width, height: height)
        .compositingGroup()
        .shadow(color: .black.opacity(0.22), radius: 1.6 + up * 5, x: 1, y: 2 + up * 5)
        .shadow(
            color: .black.opacity(0.17 + up * 0.05), radius: (floated ? 14 : 6) + up * 15, x: 4 + up * 13,
            y: (floated ? 13 : 6) + up * 21
        )
        .opacity(studio.reduced ? 1 - up : 1)
        .offset(x: offset.x * w, y: offset.y * h)
        .transition(travel)
    }

    @ViewBuilder private var tools: some View {
        if stage == .coat {
            ScoopCoater(wet: max(0.17, 1 - item.press.coating * 0.8))
                .frame(width: w * 1.04, height: w * 1.04 / 6)
                .rotation3DEffect(
                    .degrees(studio.touching ? 34 : 9), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.12
                )
                .offset(x: (item.coater.x - 0.5) * w, y: h * (item.coater.y - 0.5) + w * 1.04 / 12)
                .transition(travel)
        }
        if stage == .pull || stage == .flood {
            Squeegee(ink: item.ink.color, flex: studio.flex, load: max(0.08, item.press.bead * 0.32))
                .frame(width: w * 0.992, height: w * 0.248)
                .scaleEffect(y: 0.71, anchor: .bottom)
                .rotationEffect(.degrees(stage == .flood ? 180 : 0))
                .offset(
                    x: item.registration.x * w,
                    y: h * (item.blade - 0.5 + item.registration.y) + w * (stage == .flood ? 0.124 : -0.124)
                )
                .opacity(1 - min(1, item.lifted * 6))
                .transition(travel)
        }
        if stage == .wash, let p = studio.spray {
            RinseHose(pose: NozzlePose(p, lefty: studio.lefty), lefty: studio.lefty)
                .frame(width: w, height: h)
                .transition(.opacity)
        }
        if stage == .bead {
            Capsule().strokeBorder(style: StrokeStyle(lineWidth: 1.4, dash: [5, 4]))
                .opacity(studio.knife == nil ? 1 : 0)
                .foregroundStyle(.white.opacity(0.86))
                .frame(width: w * 0.88, height: w * 0.072)
                .offset(y: h * 0.435)
            if let p = studio.knife {
                let x = min(1.04, max(-0.04, p.x))
                let y = min(1, max(0, p.y))
                PaletteKnife(ink: item.ink.color, load: 1)
                    .frame(width: w * 0.066, height: w * 0.264)
                    .rotationEffect(.degrees(studio.lefty ? 63 : -63))
                    .offset(
                        x: w * (studio.touching ? x - 0.5 : p.x - 0.5),
                        y: h * (studio.touching ? y - 0.5 : p.y - 0.5))
            }
        }
    }

    private var crossSection: some View {
        // Cross section through the negative. The unlit segment tracks the actual film.
        Canvas { c, s in
            let y = s.height
            // A thin optical slice across the negative, in the same top-left coordinates as exposure.
            guard let image = studio.mask, let data = image.dataProvider?.data,
                let bytes = CFDataGetBytePtr(data)
            else { return }
            defer { withExtendedLifetime(data) {} }
            let sample = item.film.motif == .waves ? 0.653 : 0.387
            let row = Int((sample - item.film.offset.y) * CGFloat(image.height))
            func blocks(_ x: CGFloat) -> Bool {
                let col = Int((x / s.width - item.film.offset.x) * CGFloat(image.width))
                guard row >= 0, row < image.height, col >= 0, col < image.width else { return false }
                return bytes[row * image.bytesPerRow + col * 4 + 3] > 96
            }
            c.fill(Path(CGRect(x: 0, y: 0, width: s.width, height: y)), with: .color(Color(white: 0.155)))
            for i in 0...30 {
                let x = CGFloat(i) * s.width / 30
                let stop = blocks(x)
                var p = Path()
                p.move(to: .init(x: x, y: 0))
                p.addLine(to: .init(x: x, y: y * (stop ? 0.33 : 0.93)))
                c.stroke(p, with: .color(.init(red: 0.76, green: 0.59, blue: 1)), lineWidth: 1.4)
            }
            for x in 0..<Int(s.width) where blocks(CGFloat(x)) {
                c.fill(Path(CGRect(x: CGFloat(x), y: y * 0.3, width: 1.1, height: y * 0.16)), with: .color(.black))
            }
            c.fill(
                Path(.init(x: 0, y: y * 0.8, width: s.width, height: y * 0.2)), with: .color(.teal.opacity(0.77)))
        }
        .frame(width: w * 0.78, height: w * 0.054)
        .clipShape(.rect(cornerRadius: 4))
        .offset(y: h * 0.532)
        .allowsHitTesting(false)
    }
}
