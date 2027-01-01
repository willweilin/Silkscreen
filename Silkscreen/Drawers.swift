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

struct StationAngle: View {
    @Bindable var studio: Studio
    @State private var angle: CGFloat = 0
    @State private var spinning = false
    @State private var preview: CGImage?
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var ocean = Film(motif: .ocean).mask(620)
    @State private var land = Film(motif: .land).mask(620)
    var body: some View {
        Drawer(title: "Earth in Sight") {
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
                Button("Use this angle") {
                    studio.choose(.orbit, angle: angle)
                    studio.showMotifs = false
                }.printButton(primary: true)
            }
            .onAppear { spinning = !reduced }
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

struct InkTray: View {
    @Bindable var studio: Studio
    var body: some View {
        VStack(spacing: 18) {
            Text("Choose ink").font(.title3.bold())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 18) {
                ForEach(Pigment.all, id: \.self) { ink in
                    Button {
                        studio.chooseInk(ink)
                    } label: {
                        VStack(spacing: 6) {
                            InkPot(ink: ink.color, open: true)
                                .frame(width: 68, height: 68)
                                .overlay {
                                    if ink.rgb == studio.work.ink.rgb {
                                        Image(systemName: "checkmark").bold().foregroundStyle(.white).shadow(
                                            radius: 2)
                                    }
                                }
                            Text(ink.name).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72)
                        }
                    }.buttonStyle(PhysicalPress()).accessibilityLabel(ink.name)
                }
            }
            Divider()
            ColorPicker(
                "Custom ink",
                selection: Binding(
                    get: { studio.work.ink.color },
                    set: { color in
                        let rgba = color.resolve(in: EnvironmentValues())
                        func byte(_ val: Float) -> UInt32 { UInt32(max(0, min(255, val * 255))) }
                        let rgb = byte(rgba.red) << 16 | byte(rgba.green) << 8 | byte(rgba.blue)
                        if studio.work.ink.name != "Custom" { studio.checkpoint() }
                        studio.work.ink = Pigment(name: "Custom", rgb: rgb)
                        studio.inkChosen = true
                        studio.save()
                    }), supportsOpacity: false)
            if studio.work.ink.name == "Custom" {
                Button("Use ink") { studio.chooseInk(studio.work.ink) }.printButton(primary: true)
            }
        }.padding(20).frame(idealWidth: 334, maxWidth: 340).fontDesign(.rounded)
            .foregroundStyle(Color.graphite).preferredColorScheme(.light)
    }
}

struct StudioGuide: View {
    @Bindable var studio: Studio
    @State private var info = false
    var body: some View {
        Drawer(title: "Info") {
            Text(studio.instruction).font(.headline)
            if studio.stage == .draw {
                Text(
                    "Pinch, move, or turn the film with two fingers. Image places a photo underneath. Tap Done to lock it to your film. Fill adds black inside a closed outline."
                )
            }
            if studio.stage == .wash && studio.work.press.washProgress < 0.99 {
                Text(
                    "The pale patches still contain soft emulsion. Sweep the hose over them until the mesh shows through."
                ).font(.subheadline)
            }
            if studio.stage == .reveal {
                if studio.work.press.coating < 0.995 {
                    Text("An uncoated strip lets ink through too. Try overlapping the coater on your next pass.")
                }
                if studio.work.press.washProgress < 0.985 {
                    Text("Some emulsion stayed inside your drawing. Try another sweep of water in practice.")
                }
                if studio.work.skippedInk {
                    Text(
                        "The ink only reached the strips you covered with the knife. Keep the gaps or undo to lay a longer bead."
                    )
                } else if studio.work.canFinishPull {
                    Text("The blade stopped before the end of the stencil. Lower it again and continue.")
                }
            }
            Toggle("Show guidance", isOn: $studio.guided)
            Toggle("Left-handed tools", isOn: $studio.lefty)
            if studio.lesson == nil {
                Divider()
                Text("Practice a step").font(.title2.bold())
                LazyVGrid(columns: [.init(.adaptive(minimum: 82, maximum: 146), spacing: 6)], spacing: 18) {
                    ForEach(Lesson.allCases) { lesson in
                        Button {
                            studio.practice(lesson, own: studio.hasInk)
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
