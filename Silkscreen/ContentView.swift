import SwiftUI

struct ContentView: View {
    @State private var studio = Studio()
    @Namespace private var space
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        @Bindable var studio = studio
        ZStack {
            Worktop(mat: studio.mat)
            switch studio.page {
            case .welcome:
                Welcome(studio: studio, space: space)
            case .bench:
                Bench(studio: studio, space: space).transition(.opacity)
            case .collection:
                CollectionView(studio: studio, space: space)
            }
        }
        .task {
            studio.reduced = reduced
            studio.loadLibrary(first: true)
            await WetSurface.warmup()
        }
        .onChange(of: reduced) { _, value in studio.reduced = value }
        .onChange(of: phase) { _, state in
            if state != .active {
                studio.save(now: true)
                studio.sound.stop()
            }
        }
        .fullScreenCover(item: $studio.photoRoute) { route in PhotoWorkshop(studio: studio, route: route) }
        .fullScreenCover(isPresented: $studio.showTutorial) { PrintTutorial(studio: studio) }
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
                    GlassEffectContainer(spacing: 12) {
                        HStack(spacing: 16) {
                            Button("Studio") { withAnimation(studio.easing) { studio.page = .collection } }
                                .printButton(primary: true, large: true)
                            Button("Tutorial") { studio.showTutorial = true }.printButton(large: true)
                        }.environment(\.actionWidth, min(212, max(132, (size.width - 54) / 2)))
                    }.padding(.top, 28)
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

struct Worktop: View {
    let mat: Bool
    var body: some View {
        GeometryReader { g in
            let size = g.size
            ZStack {
                Color(red: 0.94, green: 0.862, blue: 0.752)
                Image("BHwalnut").resizable().scaledToFill()
                    .frame(width: size.width, height: size.height).scaleEffect(1.35)
                    .saturation(0.45).contrast(1.65).brightness(0.44).opacity(0.25)
                if mat {
                    Color(red: 0.73, green: 0.82, blue: 0.77).opacity(0.93)
                    Canvas { ctx, size in
                        for i in 0...Int(max(size.width, size.height) / 28) {
                            let d = CGFloat(i) * 28
                            var p = Path()
                            p.move(to: .init(x: d, y: 0))
                            p.addLine(to: .init(x: d, y: size.height))
                            p.move(to: .init(x: 0, y: d))
                            p.addLine(to: .init(x: size.width, y: d))
                            ctx.stroke(
                                p, with: .color(.white.opacity(i % 5 == 0 ? 0.52 : 0.28)),
                                lineWidth: i % 5 == 0 ? 1.2 : 0.6)
                        }
                    }
                }
                RadialGradient(
                    colors: [.white.opacity(0.40), .white.opacity(0.12), .brown.opacity(0.09)],
                    center: .topLeading, startRadius: 30, endRadius: max(80, hypot(size.width, size.height)))
            }.frame(width: size.width, height: size.height).clipped()
        }.allowsHitTesting(false).accessibilityHidden(true).ignoresSafeArea()
    }
}

struct CollectionView: View {
    @Bindable var studio: Studio
    let space: Namespace.ID
    @State private var held: StoredPrint?
    @State private var source = CGRect.zero
    @State private var delta = CGSize.zero
    @State private var trash = CGRect.zero
    @State private var over = false
    @State private var discard: StoredPrint?
    @State private var opening: StoredPrint?
    @State private var expanded = false
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.width < 620
            let padding: CGFloat = compact ? 20 : 46
            let drafts = studio.collection.filter { $0.stage != .kept }
            let prints = studio.collection.filter { $0.stage == .kept }
            ZStack {
                VStack(spacing: 0) {
                    let header =
                        compact ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 16))
                    header {
                        Text("Silkscreen").font(.system(size: compact ? 32 : 40, weight: .heavy, design: .rounded))
                        if !compact { Spacer() }
                        GlassEffectContainer(spacing: 10) {
                            HStack(spacing: 12) {
                                Button("Tutorial") { studio.showTutorial = true }.printButton()
                                Button("New Print") { studio.new(false) }.printButton(primary: true)
                            }.environment(\.actionWidth, compact ? 134 : 154)
                        }
                    }.padding(.horizontal, padding).padding(.vertical, 18)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            if !drafts.isEmpty {
                                Text("On the bench").font(.title2.bold()).padding(.horizontal, padding)
                                ScrollView(.horizontal) {
                                    LazyHStack(spacing: 30) {
                                        ForEach(drafts) { item in tile(item).frame(width: compact ? 142 : 182) }
                                    }.padding(.horizontal, padding).padding(.vertical, 12)
                                }.scrollIndicators(.hidden).scrollDisabled(held != nil)
                            }
                            if !prints.isEmpty {
                                Text("Prints").font(.title2.bold()).padding(.horizontal, padding)
                                LazyVGrid(
                                    columns: [
                                        .init(.adaptive(minimum: compact ? 124 : 170, maximum: 230), spacing: 34)
                                    ], spacing: 32
                                ) {
                                    ForEach(prints) { tile($0) }
                                }.padding(.horizontal, padding)
                            }
                            if !studio.loading {
                                VStack(alignment: .leading, spacing: 18) {
                                    HStack {
                                        Text("Examples").font(.title2.bold())
                                        Spacer()
                                        Button {
                                            studio.photoRoute = .browse
                                        } label: {
                                            Label("Photo print", systemImage: "photo.on.rectangle")
                                        }.printButton()
                                    }
                                    ExampleRow { studio.photoRoute = .example($0) }
                                }.frame(maxWidth: 740).padding(.horizontal, padding).padding(.top, 10)
                            }
                        }.padding(.top, 14).padding(.bottom, 58).frame(maxWidth: .infinity, alignment: .leading)
                    }.scrollDisabled(held != nil).scrollBounceBehavior(.basedOnSize)
                }.opacity(opening == nil ? 1 : 0)
                if let item = held {
                    PrintSheet(image: item.preview)
                        .frame(width: source.width, height: source.height)
                        .scaleEffect(studio.reduced ? 1 : 1.045)
                        .rotationEffect(.degrees(studio.reduced ? 0 : -5))
                        .shadow(color: .black.opacity(0.21), radius: 14, y: 12)
                        .position(x: source.midX + delta.width, y: source.midY + delta.height)
                        .allowsHitTesting(false)
                    VStack {
                        Spacer()
                        Label(over ? "Release to delete" : "Drop to delete", systemImage: "trash.fill")
                            .font(.headline).foregroundStyle(.white)
                            .frame(width: 232, height: 64)
                            .glassEffect(.regular.tint(.studioRed).interactive(), in: .capsule)
                            .onGeometryChange(for: CGRect.self) {
                                $0.frame(in: .named("library"))
                            } action: {
                                trash = $0
                            }
                            .scaleEffect(over && !studio.reduced ? 1.08 : 1)
                            .animation(studio.reduced ? nil : .smooth(duration: 0.2), value: over)
                            .padding(.bottom, 24)
                    }.allowsHitTesting(false).transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if let item = opening {
                    let side = geo.size.width >= 720 && geo.size.width > geo.size.height * 1.06
                    let dock = side ? min(266, geo.size.width * 0.286) : 0
                    let span = geo.size.width - dock - (side ? 38 : 0)
                    let bottom: CGFloat = side ? 0 : item.stage == .draw ? 183 : 159
                    let area = geo.size.height - 64 - bottom - (item.stage == .draw ? 54 : 12)
                    let width = max(
                        90,
                        0.86
                            * (item.stage == .draw
                                ? min(span * 0.94, area / 1.245) : min(span * 0.78, area / 1.476)))
                    PrintSheet(image: item.preview)
                        .frame(
                            width: expanded ? width : source.width, height: expanded ? width * 1.25 : source.height
                        )
                        .position(
                            x: expanded ? (geo.size.width + (studio.lefty ? dock : -dock)) / 2 : source.midX,
                            y: expanded ? geo.size.height - bottom - area / 2 : source.midY
                        )
                        .allowsHitTesting(false)
                }
            }.coordinateSpace(name: "library")
                .sensoryFeedback(.impact(weight: .medium), trigger: over)
        }
        .alert(
            "Delete this print?", isPresented: Binding(get: { discard != nil }, set: { if !$0 { discard = nil } }),
            presenting: discard
        ) { item in
            Button("Delete", role: .destructive) { studio.delete(item.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This removes the print and its screens from this iPad.")
        }
    }

    private func tile(_ item: StoredPrint) -> some View {
        VStack(spacing: 14) {
            GeometryReader { proxy in
                let frame = proxy.frame(in: .named("library"))
                PrintSheet(image: item.preview)
                    .contentShape(Rectangle())
                    .onTapGesture { open(item, frame) }
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 10, coordinateSpace: .named("library"))
                            .onChanged { value in
                                if held == nil {
                                    if item.stage != .kept
                                        && abs(value.translation.width) > abs(value.translation.height) * 2.8
                                    {
                                        return
                                    }
                                    source = frame
                                    withAnimation(.smooth(duration: 0.20)) { held = item }
                                }
                                guard held?.id == item.id else { return }
                                delta = value.translation
                                over = trash.insetBy(dx: -15, dy: -15).contains(value.location)
                            }.onEnded { value in
                                if held?.id == item.id && trash.insetBy(dx: -15, dy: -15).contains(value.location)
                                {
                                    discard = item
                                }
                                withAnimation(.smooth(duration: 0.20)) {
                                    held = nil
                                    over = false
                                }
                            }
                    )
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Open \(item.stage.rawValue)")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier(item.stage == .kept ? "storedPrint" : "savedDraft")
                    .accessibilityAction { open(item, frame) }
                    .accessibilityAction(named: "Delete") { discard = item }
            }.aspectRatio(0.8, contentMode: .fit)
            VStack(spacing: 3) {
                Text(item.stage.rawValue).font(.headline)
                Text(item.date, format: .dateTime.month().day().hour().minute()).font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }.opacity(held?.id == item.id ? 0.01 : 1)
    }
    private func open(_ item: StoredPrint, _ frame: CGRect) {
        guard opening == nil else { return }
        source = frame
        opening = item
        Task {
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(studio.reduced ? nil : .smooth(duration: 0.34)) {
                expanded = true
            } completion: {
                studio.open(item.id)
                if studio.page == .collection {
                    opening = nil
                    expanded = false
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
