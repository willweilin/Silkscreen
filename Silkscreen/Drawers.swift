import SwiftUI

private struct Drawer<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var close
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 23) { content() }
                    .padding(26).frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { close() } }
            }
        }
        .fontDesign(.rounded)
        .preferredColorScheme(.light)
        .tint(.studioRed)
    }
}

struct Designs: View {
    @Bindable var studio: Studio
    @State private var angle: CGFloat = 0
    @State private var selected: Motif?
    @State private var spinning = false
    @State private var preview: CGImage?
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var ocean = Film(motif: .ocean).mask(620)
    @State private var land = Film(motif: .land).mask(620)
    var body: some View {
        Drawer(title: selected == nil ? "Choose a film" : "Earth in Sight") {
            if selected == nil {
                Text("Start with a design and make it your own. Undo brings your last film back.")
                    .font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(columns: [.init(.adaptive(minimum: 102, maximum: 168), spacing: 18)], spacing: 22) {
                    ForEach([Motif.sun, .orbit, .waves, .sprig, .spark, .blank]) { motif in
                        Button {
                            if motif == .orbit {
                                selected = motif
                                spinning = !reduced
                            } else {
                                studio.choose(motif)
                                studio.showMotifs = false
                            }
                        } label: {
                            VStack {
                                Acetate(image: Film(motif: motif).mask(350))
                                    .aspectRatio(0.8, contentMode: .fit)
                                Text(motif.rawValue).font(.footnote.bold())
                            }
                        }.buttonStyle(PhysicalPress())
                    }
                }
            } else {
                VStack(spacing: 15) {
                    ZStack {
                        Color(red: 0.995, green: 0.983, blue: 0.959)
                        Image(decorative: preview ?? Film(motif: .orbit).mask(620), scale: 1).resizable()
                        Image(decorative: ocean, scale: 1).resizable().renderingMode(.template).foregroundStyle(
                            Pigment.blue.color)
                        Image(decorative: land, scale: 1).resizable().renderingMode(.template).foregroundStyle(
                            Pigment.all[3].color)
                    }
                    .frame(width: 221, height: 276.25).sheetShadow()
                    .accessibilityElement().accessibilityLabel(
                        "A rotating ring station above the blue and green Earth")
                    Text(
                        "Turn the station into position. Print the night sky first, then the oceans and the continents."
                    )
                    .font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        GlassIcon(spinning ? "Stop rotation" : "Rotate", spinning ? "pause.fill" : "play.fill") {
                            spinning.toggle()
                        }
                        Slider(value: $angle, in: 0...(2 * .pi)) { editing in if editing { spinning = false } }
                            .accessibilityLabel("Rotation of the station")
                    }
                    HStack(spacing: 10) {
                        Button("Designs") {
                            spinning = false
                            selected = nil
                        }.printButton()
                        Button("Use this angle") {
                            studio.choose(.orbit, angle: angle)
                            studio.showMotifs = false
                        }.printButton(primary: true)
                    }
                }
                .onChange(of: angle) { _, new in preview = Film(motif: .orbit, angle: new).mask(620) }
                .task(id: spinning) {
                    while spinning && !Task.isCancelled {
                        try? await Task.sleep(for: .milliseconds(33))
                        if !Task.isCancelled { angle = (angle + 0.009).truncatingRemainder(dividingBy: 2 * .pi) }
                    }
                }
            }
        }
    }
}

struct InkTray: View {
    @Bindable var studio: Studio
    @State private var mixing = false
    @State private var other = Pigment.blue
    @State private var folded: Double = 0
    @State private var spot: CGPoint?
    var body: some View {
        Drawer(title: "Ink tray") {
            LazyVGrid(columns: [.init(.adaptive(minimum: 106, maximum: 145))], spacing: 16) {
                ForEach(Pigment.all, id: \.self) { ink in
                    let selected = (mixing ? other : studio.work.ink).rgb == ink.rgb
                    Button {
                        select(ink)
                    } label: {
                        VStack {
                            InkPot(ink: ink.color, open: true)
                                .frame(width: 73, height: 73)
                                .overlay {
                                    if selected {
                                        Image(systemName: "checkmark").font(.title2.bold()).foregroundStyle(.white)
                                            .shadow(radius: 3)
                                    }
                                }
                            Text(ink.name).font(.footnote.bold())
                        }
                    }
                    .buttonStyle(PhysicalPress())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            ColorPicker(
                "Custom ink",
                selection: Binding(
                    get: { mixing ? other.color : studio.work.ink.color },
                    set: { color in
                        let parts = color.resolve(in: EnvironmentValues())
                        func byte(_ val: Float) -> UInt32 { UInt32(max(0, min(255, val * 255))) }
                        let rgb = (byte(parts.red) << 16) | (byte(parts.green) << 8) | byte(parts.blue)
                        select(Pigment(name: "Custom", rgb: rgb))
                    }), supportsOpacity: false)
            Toggle("Mix two inks", isOn: $mixing)
                .onChange(of: mixing) { _, _ in
                    folded = 0
                    other = studio.work.ink == .blue ? .red : .blue
                }
            if mixing {
                let mixed = studio.work.ink.folded(with: other, proportion: folded / 2)
                Text("Pick a second ink. Fold the scoops together with the knife.").font(.subheadline)
                GeometryReader { g in
                    ZStack {
                        RoundedRectangle(cornerRadius: 20).fill(.white).sheetShadow()
                        ForEach(0..<2, id: \.self) { i in
                            Ellipse().fill(
                                (i == 0
                                    ? mixed.color
                                    : other.folded(with: studio.work.ink, proportion: folded / 2).color).gradient
                            )
                            .frame(width: g.size.width * 0.39, height: 85)
                            .rotationEffect(.degrees((i == 0 ? -1 : 1) * (18 + folded * 45)))
                            .offset(x: (i == 0 ? -1 : 1) * (1 - folded) * g.size.width * 0.14)
                        }
                        PaletteKnife(ink: mixed.color, load: 1).frame(width: 28, height: 112)
                            .rotationEffect(.degrees(-35)).position(spot ?? CGPoint(x: g.size.width * 0.65, y: 75))
                    }.contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0).onChanged { val in
                                if let spot {
                                    folded = min(
                                        1, folded + hypot(spot.x - val.location.x, spot.y - val.location.y) / 610)
                                }
                                spot = val.location
                            }.onEnded { _ in spot = nil }
                        )
                        .accessibilityElement()
                        .accessibilityLabel("Fold ink")
                        .accessibilityAction { folded = min(1, folded + 0.25) }
                }.frame(height: 146)
                Button("Use mix") {
                    mixing = false
                    select(mixed)
                    studio.showingInks = false
                }.printButton(primary: true).disabled(folded == 0)
            }
        }
    }
    func select(_ ink: Pigment) {
        if mixing {
            other = ink
            folded = 0
        } else {
            if studio.work.ink.name != "Custom" || ink.name != "Custom" { studio.checkpoint() }
            studio.work.ink = ink
            studio.save()
        }
    }
}

struct StudioGuide: View {
    @Bindable var studio: Studio
    @State private var own = false
    @State private var info = false
    var body: some View {
        Drawer(title: "Settings") {
            Text(studio.instruction).font(.headline)
            if studio.stage == .draw {
                Text(
                    "Add a reference to trace. Pinch and turn with two fingers to position the film. Use the magnifier for close work and the inward arrows to fit. In Reference, drag, pinch and turn the image, then tap Done."
                )
            }
            if studio.stage == .wash && studio.work.press.washProgress < 0.99 {
                Text(
                    "The pale patches still contain soft emulsion. Hold the screen to the light and rinse the patches until you can see the mesh."
                ).font(.subheadline)
            }
            if studio.stage == .reveal {
                if studio.work.press.coating < 0.995 {
                    Text("An uncoated strip lets ink through too. Try overlapping the coater on your next pass.")
                }
                if studio.work.press.washProgress < 0.985 {
                    Text("Some emulsion stayed inside your drawing. Try another sweep of water in practice.")
                }
                if studio.work.press.coverage < 0.985 {
                    Text("The blade stopped before the end of the stencil. Lower it again and continue.")
                }
            }
            Toggle("Cutting mat", isOn: $studio.mat)
            Toggle("Show guidance", isOn: $studio.guided)
            Toggle("Left-handed tools", isOn: $studio.lefty)
            if studio.stage != .kept && studio.stage != .compare {
                Button("Step controls") {
                    studio.showHelp = false
                    studio.fineControls = true
                }.printButton()
            }
            if studio.lesson == nil {
                Divider()
                Text("Practise a step").font(.title2.bold())
                Picker("Source", selection: $own) {
                    Text("Example").tag(false)
                    Text("My design").tag(true)
                }.pickerStyle(.segmented).disabled(!studio.hasInk)
                LazyVGrid(columns: [.init(.adaptive(minimum: 82, maximum: 146), spacing: 6)], spacing: 18) {
                    ForEach(Lesson.allCases) { lesson in
                        Button {
                            studio.practice(lesson, own: own)
                        } label: {
                            VStack(spacing: 10) {
                                Image(systemName: lesson.icon).font(.title2.weight(.medium)).frame(
                                    width: 48, height: 48
                                )
                                .glassEffect(.regular.interactive(), in: .circle)
                                Text(lesson.rawValue).font(.subheadline.bold())
                            }
                        }.buttonStyle(PhysicalPress())
                    }
                }
                Text("Each practice uses a copy. Close it to return to your work.").font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Make my first print") {
                    studio.showHelp = false
                    studio.new(true)
                }.printButton(primary: true)
            }
            Divider()
            DisclosureGroup("About Silkscreen", isExpanded: $info) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(
                        "My teacher brought wood, mesh, paste and a UV machine into a studio. I had already made my drawing, but it was the work after that drawing that I missed."
                    )
                    Text(
                        "I painted a rotating space station from 2001: A Space Odyssey, with a blue and green Earth against black space. Earth in Sight is a new print inspired by that memory."
                    )
                    Text(
                        "I wanted to keep the part you do with your hands. The drying takes a moment. The squeegee only moves as far as you take it."
                    )
                }.font(.body).padding(.top, 8)
            }
        }
    }
}

struct StepControls: View {
    @Bindable var studio: Studio
    @State private var distance: CGFloat = 1
    var body: some View {
        Drawer(title: studio.stage.rawValue) {
            Text(studio.instruction).font(.headline)
            switch studio.stage {
            case .position, .register:
                HStack {
                    ForEach(["left", "up", "down", "right"], id: \.self) { d in
                        GlassIcon("Move \(d)", "arrow.\(d)") {
                            studio.checkpoint()
                            var p = studio.stage == .position ? studio.work.film.offset : studio.work.registration
                            p.x = min(0.1, max(-0.1, p.x + (d == "left" ? -0.01 : d == "right" ? 0.01 : 0)))
                            p.y = min(0.1, max(-0.1, p.y + (d == "up" ? -0.01 : d == "down" ? 0.01 : 0)))
                            if studio.stage == .position {
                                studio.work.film.offset = p
                            } else {
                                studio.work.registration = p
                            }
                            studio.save()
                        }
                    }
                }
                let p = studio.stage == .position ? studio.work.film.offset : studio.work.registration
                Text("Horizontal \(Int((p.x*100).rounded()))%, vertical \(Int((p.y*100).rounded()))%")
            case .coat, .flood, .pull:
                Text("Stroke distance \(Int((distance*100).rounded()))%").font(.title3.bold())
                Slider(value: $distance, in: 0.05...1, step: 0.05).accessibilityLabel("Distance")
                Button("Apply stroke") {
                    studio.checkpoint()
                    let end = max(0, 1 - distance)
                    switch studio.stage {
                    case .coat:
                        let to = CGPoint(x: 0.5, y: end)
                        studio.work.press.coat(from: .init(x: 0.5, y: 1), to: to)
                        studio.work.coater = to
                    case .flood:
                        let y = min(end, studio.work.blade)
                        studio.work.press.flood(from: studio.work.blade, to: y)
                        studio.work.blade = y
                        if y < 0.01 { studio.move(studio.work.films.isEmpty ? .paper : .lower, checkpoint: false) }
                    case .pull:
                        studio.work.pull(to: distance, pressure: studio.pressure)
                        studio.refreshPaper()
                    default: break
                    }
                    studio.refreshMesh()
                    studio.save()
                    studio.fineControls = false
                }.printButton(primary: true)
            case .wash:
                ForEach(["Top", "Middle", "Bottom", "Whole screen"], id: \.self) { region in
                    Button("Rinse · \(region)") {
                        studio.checkpoint()
                        let start: CGFloat = region == "Bottom" ? 0.66 : region == "Middle" ? 0.33 : 0
                        let end: CGFloat = region == "Top" ? 0.33 : region == "Middle" ? 0.66 : 1
                        for x: CGFloat in [0.10, 0.30, 0.50, 0.70, 0.90] {
                            studio.work.press.wash(
                                from: .init(x: x, y: start), to: .init(x: x, y: end), strength: 1.3)
                        }
                        studio.refreshMesh()
                        studio.save()
                    }.printButton()
                }
                Text("\(Int(studio.work.press.washProgress*100))% clear")
            case .draw:
                Button("Choose a design") {
                    studio.fineControls = false
                    studio.showMotifs = true
                }.printButton(primary: true)
            default:
                Text("Use the labelled tools beside your work. Each action is also available with a tap.")
                    .foregroundStyle(.secondary)
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct Comparison: View {
    @Bindable var studio: Studio
    var body: some View {
        if let first = studio.firstPull {
            GeometryReader { geo in
                let w = min(geo.size.width * 0.425, (geo.size.height - 130) * 0.8)
                HStack(spacing: geo.size.width * 0.045) {
                    CompareSheet(studio: studio, print: first, width: max(76, w))
                    CompareSheet(studio: studio, print: studio.work, width: max(76, w))
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
private struct CompareSheet: View {
    let studio: Studio
    let print: Impression
    var width: CGFloat
    @State private var y: CGFloat?
    @State private var image: CGImage?
    @State private var kept = false
    var body: some View {
        VStack(spacing: 15) {
            PrintSheet(image: image)
                .frame(width: width, height: width * 1.25)
                .overlay(alignment: .top) {
                    if let y {
                        Rectangle().fill(.black.opacity(0.055)).frame(height: y)
                        Squeegee(ink: print.ink.color, flex: 0.6, load: 0.48)
                            .frame(width: width, height: width / 4).offset(y: y - width / 4)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0).onChanged { event in
                        y = min(max(0, event.location.y), print.farthest * width * 1.25)
                    }.onEnded { _ in withAnimation { y = nil } })
            Text("\(Int(print.farthest*100))% pull").font(.headline)
            Button(kept ? "Saved" : "Keep print") { kept = studio.storeCopy(print) }
                .printButton().disabled(kept)
        }.task { image = print.printImage(height: 900) }
    }
}
