import SwiftUI

struct ContentView: View {
    @State private var studio = Studio()
    @Namespace private var space
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        @Bindable var studio = studio
        ZStack {
            LinearGradient(
                colors: [.white, Color(red: 0.988, green: 0.986, blue: 0.981)], startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            switch studio.page {
            case .welcome:
                Welcome(studio: studio, space: space)
            case .bench:
                Bench(studio: studio, space: space)
            case .collection:
                CollectionView(studio: studio, space: space)
            }
        }
        .task {
            studio.reduced = reduced
            studio.loadLibrary(first: true)
        }
        .onChange(of: reduced) { _, value in studio.reduced = value }
        .onChange(of: phase) { _, state in
            if state != .active {
                studio.save(now: true)
                studio.sound.stop()
            }
        }
        .sheet(isPresented: $studio.showHelp) { StudioGuide(studio: studio) }
        .sheet(isPresented: $studio.showingInks) { InkTray(studio: studio) }
        .sheet(isPresented: $studio.showMotifs) { Designs(studio: studio) }
        .sheet(isPresented: $studio.fineControls) { StepControls(studio: studio) }
        .sheet(item: $studio.shareFile) { SharePrint(file: $0.url) }
        .fullScreenCover(item: $studio.wallImage) { WallView(image: $0.image) }
        .alert(
            "Silkscreen",
            isPresented: Binding(get: { studio.issue != nil }, set: { if !$0 { studio.issue = nil } })
        ) {
            Button("OK") { studio.issue = nil }
        } message: {
            Text(studio.issue ?? "")
        }
        .fontDesign(.rounded)
        .tint(.studioRed)
        .foregroundStyle(Color.graphite)
        .preferredColorScheme(.light)
    }
}

struct SharePrint: UIViewControllerRepresentable {
    let file: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [file], applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct Welcome: View {
    @Bindable var studio: Studio
    let space: Namespace.ID
    @State private var printImage: CGImage?
    @State private var film = Film().mask(900)
    @ScaledMetric(relativeTo: .largeTitle) private var title = 58.0
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let w = max(118, min(340, (size.height - 328) / 1.57, size.width * 0.518))
            ScrollView {
                VStack(spacing: 0) {
                    ZStack {
                        Acetate(image: film, sheen: -0.8, isShadow: true)
                            .frame(width: w * 0.89, height: w * 1.1125)
                            .matchedGeometryEffect(id: "film", in: space)
                            .rotationEffect(.degrees(-14))
                            .offset(x: -w * 0.275, y: -w * 0.067)
                        PrintSheet(image: printImage)
                            .frame(width: w, height: w * 1.25)
                            .rotationEffect(.degrees(6.75))
                            .offset(x: w * 0.067, y: w * 0.014)
                        Squeegee(ink: Pigment.red.color, flex: 0, load: 0.59)
                            .frame(width: w * 0.88, height: w * 0.22)
                            .rotationEffect(.degrees(-16.5))
                            .offset(x: w * 0.413, y: w * 0.467)
                    }
                    .frame(width: w * 1.82, height: w * 1.493)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        "A vermilion sun over ultramarine water. A clear film and inked squeegee rest beside the print."
                    )
                    Text("Silkscreen").font(.system(size: title, weight: .heavy, design: .rounded))
                        .minimumScaleFactor(0.6).lineLimit(1)
                        .padding(.top, 12)
                    Text("Draw on film, wash out a stencil and pull your own print.")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(Color(white: 0.37)).frame(maxWidth: 370).padding(.top, 8)
                    Button("Make my first print") { studio.new(true) }
                        .printButton(primary: true, large: true).padding(.top, 27)
                    Button("Open studio") { studio.new(false) }
                        .printButton().padding(.top, 12)
                    Label("Apple Pencil or your finger.", systemImage: "pencil.tip")
                        .font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                        .padding(.top, 18)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
        .task {
            printImage = await Task.detached(priority: .userInitiated) {
                Impression.sample().printImage(height: 1100)
            }.value
        }
    }
}

struct CollectionView: View {
    @Bindable var studio: Studio
    let space: Namespace.ID
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 585
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    let layout =
                        compact
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                        : AnyLayout(HStackLayout(spacing: 14))
                    layout {
                        Text("Silkscreen").font(.largeTitle.weight(.heavy))
                        if !compact { Spacer() }
                        HStack {
                            Button("First print") { studio.new(true) }.printButton()
                            Button {
                                studio.new(false)
                            } label: {
                                Label("New film", systemImage: "plus")
                            }.printButton(primary: true)
                        }
                    }
                    if studio.collection.isEmpty && !studio.loading {
                        Button("Open studio") { studio.new(false) }.printButton()
                    }
                    section("On the bench", items: studio.collection.filter { $0.stage != .kept })
                    section("Prints", items: studio.collection.filter { $0.stage == .kept })
                }.padding(compact ? 22 : 52)
            }
        }
    }
    @ViewBuilder func section(_ title: String, items: [StoredPrint]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 26) {
                Text(title).font(.title2.bold())
                LazyVGrid(columns: [.init(.adaptive(minimum: 172, maximum: 235), spacing: 36)], spacing: 37) {
                    ForEach(items) { item in
                        Button {
                            studio.open(item.id)
                        } label: {
                            VStack(spacing: 18) {
                                PrintSheet(image: item.preview)
                                    .aspectRatio(0.8, contentMode: .fit)
                                    .matchedGeometryEffect(id: "sheet-\(item.id)", in: space)
                                    .rotationEffect(.degrees(Double(item.id.uuid.0 % 7) - 3))
                                VStack(spacing: 3) {
                                    Text(item.stage.rawValue).font(.headline)
                                    Text(item.date, format: .dateTime.month().day().hour().minute())
                                        .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                }
                            }
                            .padding(7).contentShape(Rectangle())
                        }.buttonStyle(PhysicalPress())
                            .accessibilityIdentifier(item.stage == .kept ? "storedPrint" : "savedDraft")
                    }
                }
            }
        }
    }
}

struct PhysicalPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed && !reduce ? 0.955 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(duration: 0.22), value: configuration.isPressed)
    }
}

#Preview { ContentView() }
