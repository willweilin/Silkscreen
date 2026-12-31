import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

enum PhotoRoute: Identifiable, Equatable {
    case browse
    case example(Int)
    case colours
    var id: Int {
        switch self {
        case .browse: -1
        case .example(let i): i
        case .colours: -2
        }
    }
}
enum Studies {
    static let names = ["Noon", "Hibiscus", "Coast Road"]
    static let thresholds = [0.263, 0.303, 0.366]
    static func image(_ i: Int) -> CGImage? {
        guard let strip = UIImage(named: "PopStudies")?.cgImage else { return nil }
        let span = strip.width / 3
        return strip.cropping(to: .init(x: i * span + 3, y: 3, width: span - 6, height: strip.height - 7))
    }
}

struct ExampleRow: View {
    let select: (Int) -> Void
    @State private var images: [CGImage] = []
    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            ForEach(Studies.names.indices, id: \.self) { i in
                Button {
                    select(i)
                } label: {
                    VStack(spacing: 14) {
                        PrintSheet(image: images.indices.contains(i) ? images[i] : nil)
                            .aspectRatio(0.8, contentMode: .fit)
                            .overlay(Rectangle().strokeBorder(.white.opacity(0.89), lineWidth: 5))
                        Text(Studies.names[i]).font(.headline).lineLimit(1).minimumScaleFactor(0.62)
                    }
                }.buttonStyle(PhysicalPress()).accessibilityLabel(Studies.names[i])
            }
        }.frame(maxWidth: 740)
            .task {
                guard images.isEmpty else { return }
                for i in Studies.names.indices {
                    guard let input = Studies.image(i) else { return }
                    let threshold = Studies.thresholds[i]
                    let thumbnail = await Task.detached(priority: .utility) {
                        let palette = PopPalette.presets[i]
                        let map = try? PhotoMap(
                            input, threshold: threshold, grain: 0.155, palette: palette, height: 620)
                        return map?.preview(colour: true, palette: palette)
                    }.value
                    if let thumbnail { images.append(thumbnail) }
                }
            }
    }
}

struct PhotoWorkshop: View {
    let studio: Studio
    let route: PhotoRoute
    @State private var source: CGImage?
    @State private var photo: PhotosPickerItem?
    @State private var files = false
    @State private var threshold = 0.36
    @State private var grain = 0.155
    @State private var fill = true
    @State private var colour = false
    @State private var palette = PopPalette.presets[0]
    @State private var selected = 2
    @State private var map: PhotoMap?
    @State private var proof: CGImage?
    @State private var busy = false
    @State private var failure: String?
    @Environment(\.dismiss) private var dismiss
    @State private var revision = UUID()
    private var base: Bool { route == .colours }
    private var channels: [Int] { map?.channels.filter { $0 > 1 } ?? [] }
    private var ready: Bool { source != nil || base }
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > 765 && geo.size.width > geo.size.height
            VStack(spacing: 14) {
                HStack {
                    GlassIcon("Close photo print", "xmark") { dismiss() }
                    Spacer()
                    Text(base ? "Colour layers" : "Photo print").font(.title2.bold())
                    Spacer()
                    if ready && !base {
                        GlassIcon("Choose another image", "photo.on.rectangle") {
                            revision = UUID()
                            photo = nil
                            map = nil
                            proof = nil
                            source = nil
                        }
                    } else {
                        Color.clear.frame(width: 50, height: 50)
                    }
                }.padding(.horizontal, 20)
                if ready {
                    let layout = wide ? AnyLayout(HStackLayout(spacing: 44)) : AnyLayout(VStackLayout(spacing: 22))
                    let width = max(
                        132,
                        min(
                            wide ? geo.size.width - 455 : geo.size.width * 0.76,
                            (geo.size.height - 144) * (wide ? 0.76 : 0.39)))
                    ScrollView {
                        layout {
                            PrintSheet(image: proof)
                                .frame(width: width, height: width * 1.25)
                                .overlay { if proof == nil { ProgressView() } }
                                .contentShape(Rectangle())
                                .onTapGesture { p in
                                    guard colour, let map else { return }
                                    let x = min(map.width - 1, max(0, Int(p.x / width * CGFloat(map.width))))
                                    let y = min(
                                        map.height - 1, max(0, Int(p.y / (1.25 * width) * CGFloat(map.height))))
                                    let region = Int(map.classes[y * map.width + x])
                                    if channels.contains(region) { selected = region }
                                }
                            controls.frame(maxWidth: wide ? 346 : 500)
                        }.padding(20).frame(maxWidth: .infinity, minHeight: max(200, geo.size.height - 108))
                    }.scrollBounceBehavior(.basedOnSize)
                } else {
                    ScrollView {
                        VStack(spacing: 26) {
                            Text("Start with a photograph").font(.largeTitle.bold())
                            Text("Pull a grainy black print, then choose a separate ink for each colour.")
                                .font(.title3.weight(.medium)).multilineTextAlignment(.center).frame(maxWidth: 530)
                            GlassEffectContainer(spacing: 10) {
                                HStack(spacing: 12) {
                                    PhotosPicker(selection: $photo, matching: .images) {
                                        Label("Photos", systemImage: "photo")
                                    }.printButton(primary: true)
                                    Button {
                                        files = true
                                    } label: {
                                        Label("Files", systemImage: "folder")
                                    }.printButton()
                                }
                            }
                            if let image = studio.referenceImage, studio.page == .bench {
                                Button("Use reference image") { load(image) }.printButton()
                            }
                            Text("Or try an example").font(.headline).padding(.top, 12)
                            ExampleRow(select: example)
                        }.padding(32).frame(maxWidth: .infinity, minHeight: max(200, geo.size.height - 120))
                    }.scrollBounceBehavior(.basedOnSize)
                }
            }.disabled(busy).overlay {
                if busy { ProgressView("Preparing screens…").padding(26).glassEffect() }
            }
        }
        .fontDesign(.rounded).foregroundStyle(Color.graphite).tint(.studioRed)
        .background { Worktop(mat: studio.mat) }
        .interactiveDismissDisabled(busy)
        .onAppear {
            if case .example(let i) = route { example(i) }
            if base, let plan = studio.work.pendingColours {
                map = plan
                palette = plan.palette
                colour = true
                selected = channels.first ?? 2
                refreshProof()
            }
        }
        .onChange(of: threshold) { _, _ in separate() }
        .onChange(of: grain) { _, _ in separate() }
        .onChange(of: fill) { _, _ in separate() }
        .onChange(of: colour) { _, _ in refreshProof() }
        .onChange(of: palette) { _, _ in refreshProof() }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            importImage {
                guard let bytes = try await item.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                return bytes
            }
        }
        .fileImporter(isPresented: $files, allowedContentTypes: [.image]) { result in
            importImage {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                return try Data(contentsOf: url)
            }
        }
        .alert("Photo print", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
            Button("OK") { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    @ViewBuilder private var controls: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !base {
                Picker("Proof", selection: $colour) {
                    Text("Black & white").tag(false)
                    Text("Colour").tag(true)
                }.pickerStyle(.segmented)
            }
            if colour {
                if channels.isEmpty && map != nil {
                    Text(
                        "No colour areas remain. Adjust the black threshold or draw a colour layer after printing black."
                    ).font(.headline)
                } else {
                    Text("Tap a colour in the print or choose a layer.").font(.headline)
                }
                HStack(spacing: 10) {
                    ForEach(channels, id: \.self) { k in
                        Button {
                            selected = k
                        } label: {
                            Circle().fill(palette.pigment(k).color)
                                .overlay {
                                    if palette.hidden.contains(k) {
                                        Image(systemName: "eye.slash").foregroundStyle(.white)
                                    }
                                }
                                .frame(width: 34, height: 34).padding(5)
                                .overlay(
                                    Circle().strokeBorder(selected == k ? Color.graphite : .clear, lineWidth: 2))
                        }.buttonStyle(PhysicalPress()).accessibilityLabel("Layer \(k-1)")
                    }
                }
                if channels.contains(selected) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6), spacing: 6) {
                        ForEach(Array(PopPalette.colours.enumerated()), id: \.offset) { i, rgb in
                            Button {
                                palette.hidden.remove(selected)
                                palette.inks[selected - 2] = rgb
                            } label: {
                                Circle().fill(Pigment(name: "", rgb: rgb).color)
                                    .overlay {
                                        if palette.inks[selected - 2] == rgb {
                                            Image(systemName: "checkmark").bold().foregroundStyle(.white).shadow(
                                                radius: 1)
                                        }
                                    }
                                    .frame(width: 34, height: 34).padding(5).glassEffect(
                                        .regular.interactive(), in: .circle)
                            }.buttonStyle(PhysicalPress()).accessibilityLabel("Ink \(i+1)")
                        }
                    }
                    Toggle(
                        "Print this layer",
                        isOn: Binding(
                            get: { !palette.hidden.contains(selected) },
                            set: { on in
                                if on { palette.hidden.remove(selected) } else { palette.hidden.insert(selected) }
                            })
                    ).font(.headline)
                }
            } else {
                setting("Threshold", value: $threshold, range: 0.025...0.965)
                setting("Grain", value: $grain, range: 0...0.50)
                Toggle("Fill the paper", isOn: $fill).font(.headline)
                Text("Black areas take ink. White areas leave the paper open for colour.").font(.subheadline)
            }
            if map?.channels.contains(1) == false {
                Text("Raise the threshold to bring in black ink.").font(.subheadline.bold())
            }
            VStack(spacing: 12) {
                Button(colour ? "Print colours" : "Print black base") { make(false) }
                    .printButton(primary: true)
                    .disabled(
                        map?.channels.contains(1) != true
                            || (colour && !channels.contains { !palette.hidden.contains($0) }))
                if !base && !colour {
                    Button("Use as film") { make(true) }.printButton().disabled(map?.channels.contains(1) != true)
                }
            }.environment(\.actionWidth, 230).frame(maxWidth: .infinity)
        }
    }
    private func setting(_ name: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(name).font(.headline)
                Spacer()
                Text(value.wrappedValue, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            }
            Slider(value: value, in: range).accessibilityLabel(name)
        }
    }
    private func example(_ index: Int) {
        guard let image = Studies.image(index) else { return }
        threshold = Studies.thresholds[index]
        grain = 0.155
        fill = true
        colour = true
        palette = PopPalette.presets[index]
        source = image
        separate()
    }
    private func load(_ image: CGImage) {
        threshold = 0.36
        colour = false
        fill = true
        palette = PopPalette.presets[0]
        source = image
        separate()
    }
    private func importImage(_ read: @escaping @Sendable () async throws -> Data) {
        busy = true
        Task {
            defer {
                busy = false
                photo = nil
            }
            do {
                let image = try await Task.detached(priority: .userInitiated) {
                    try await FilmReference(read()).image
                }.value
                guard let image else { throw CocoaError(.fileReadCorruptFile) }
                load(image)
            } catch { failure = "Try a different photograph." }
        }
    }
    private func separate() {
        guard let source else { return }
        let t = threshold
        let g = grain
        let pal = palette
        let crop = fill
        let key = UUID()
        revision = key
        Task {
            try? await Task.sleep(for: .milliseconds(35))
            guard key == revision else { return }
            let preview = await Task.detached(priority: .userInitiated) {
                try? PhotoMap(source, threshold: t, grain: g, palette: pal, height: 850, fill: crop)
            }.value
            guard key == revision else { return }
            map = preview
            if !channels.contains(selected) { selected = channels.first ?? 2 }
            refreshProof()
        }
    }
    private func refreshProof() {
        guard let map else { return }
        let pal = palette
        let inks = colour
        Task {
            let image = await Task.detached(priority: .userInitiated) { map.preview(colour: inks, palette: pal) }
                .value
            guard palette == pal, colour == inks, self.map?.classes == map.classes else { return }
            proof = image
        }
    }
    private func make(_ filmOnly: Bool) {
        guard !busy else { return }
        busy = true
        let t = threshold
        let g = grain
        let pal = palette
        let crop = fill
        let inks = colour
        let original = source
        let existing = base ? studio.work : nil
        Task {
            defer { busy = false }
            do {
                let result = try await Task.detached(priority: .userInitiated) { () throws -> Impression in
                    var full: PhotoMap
                    if let plan = existing?.pendingColours {
                        full = plan
                    } else if let original {
                        full = try PhotoMap(
                            original, threshold: t, grain: g, palette: pal, height: 2560, fill: crop)
                    } else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    full.palette = pal
                    guard full.channels.contains(1) else { throw CocoaError(.fileReadCorruptFile) }
                    if filmOnly {
                        var film = Impression()
                        film.film = try full.stencil(1)
                        film.ink = PopPalette.carbon
                        return film
                    }
                    return try full.printSheet(base: existing, colour: inks)
                }.value
                let drawing = studio.page == .bench && studio.stage == .draw
                let preserveFilm = drawing && (!studio.work.film.empty || studio.work.reference != nil)
                if studio.page == .bench && studio.stage != .kept && !preserveFilm {
                    studio.checkpoint()
                    var copy = result
                    copy.id = studio.work.id
                    studio.work = copy
                    studio.viewport = FilmViewport()
                    studio.detail = false
                    studio.tool = .pen
                    studio.guided = false
                    studio.refresh()
                } else {
                    if preserveFilm { studio.save(now: true) }
                    studio.enter(result, guided: false)
                }
                studio.save(now: true)
                studio.click(.slide)
                dismiss()
            } catch { failure = "The plate could not be made. Try a higher threshold or another photo." }
        }
    }
}
