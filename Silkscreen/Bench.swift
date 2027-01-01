import SwiftUI

struct Bench: View {
    @Bindable var studio: Studio
    let space: Namespace.ID
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @ScaledMetric(relativeTo: .headline) private var barHeight = 54.0
    var stage: Station { studio.work.stage }
    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let side =
                !stage.onBed && size.width >= 720 && size.width > size.height * 1.06 && !type.isAccessibilitySize
            let compact = size.width < 560 || size.height < 540 || type.isAccessibilitySize
            let dock = side ? min(266, size.width * 0.286) : size.width
            let showHint = studio.guided || studio.lesson != nil || voiceOver || studio.editingReference
            let hint = (stage == .draw || showHint) ? min(max(barHeight, compact ? 56 : 52), 90) : 12
            // Reserve the same space at every station. In a small window the controls wrap.
            let bottomHeight: CGFloat =
                type.isAccessibilitySize ? 216 : (stage == .draw ? 183 : (compact ? 154 : 159))
            let controlsH: CGFloat = side || stage.onBed ? 0 : min(bottomHeight, size.height * 0.33)
            let available = max(118, size.height - 64 - hint - controlsH)
            let span = side ? size.width - dock - 38 : size.width
            let w =
                stage == .draw
                ? max(80, min(span * 0.94, available / 1.245)) : max(85, min(span * 0.78, available / 1.476))
            VStack(spacing: 0) {
                navigation(compact: size.width < 560 || size.height < 540).frame(height: 64).allowsHitTesting(
                    !studio.touching
                ).zIndex(4)
                ZStack {
                    if showHint {
                        Text(studio.instruction)
                            .font(.headline).multilineTextAlignment(.center)
                            .minimumScaleFactor(0.78).lineLimit(3)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .glassEffect(.regular, in: .capsule)
                            .padding(.horizontal, 10)
                            .contentTransition(.identity)
                            .transaction { $0.animation = nil }
                            .opacity(studio.touching ? 0.15 : 1)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: studio.touching)
                .frame(height: hint).transition(.identity).zIndex(3).allowsHitTesting(false)
                if stage == .compare {
                    Comparison(studio: studio)
                } else {
                    HStack(spacing: 0) {
                        if side && studio.lefty {
                            palette(side: true, width: dock, height: available, compact: compact, railWidth: w)
                        }
                        WorkSurface(
                            studio: studio, space: space, width: w,
                            canvasSize: CGSize(width: span, height: available),
                            screenSize: size
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if side && !studio.lefty {
                            palette(side: true, width: dock, height: available, compact: compact, railWidth: w)
                        }
                    }
                    .padding(.horizontal, side ? 19 : 0)
                    .frame(height: available)
                    if !side && !stage.onBed {
                        palette(side: false, width: dock, height: controlsH, compact: compact, railWidth: w)
                    }
                }
            }
            .frame(width: size.width, height: size.height, alignment: .top)
        }
        .coordinateSpace(name: "bench")
        .sensoryFeedback(.alignment, trigger: studio.work.registration == .zero) { _, new in
            new && stage == .register
        }
        .sensoryFeedback(.impact(weight: .light), trigger: stage)

    }
    @ViewBuilder func navigation(compact: Bool) -> some View {
        GlassEffectContainer(spacing: compact ? 4 : 9) {
            HStack(spacing: compact ? 4 : 10) {
                if studio.lesson != nil {
                    GlassIcon("End practice", "xmark", action: studio.leave)
                    GlassIcon("Repeat practice", "arrow.counterclockwise", action: studio.restart)
                } else if compact {
                    GlassIcon("Bench", "house.fill", action: studio.leave)
                } else {
                    Button(action: studio.leave) { Label("Bench", systemImage: "house.fill") }.printButton()
                }
                if stage != .kept && stage != .compare && !(compact && studio.lesson != nil) {
                    GlassIcon("Undo", "arrow.uturn.backward") { studio.undo() }
                        .disabled(studio.undoStack.isEmpty || studio.editingReference)
                        .keyboardShortcut("z", modifiers: .command)
                    GlassIcon("Redo", "arrow.uturn.forward") { studio.undo(true) }
                        .disabled(studio.redoStack.isEmpty || studio.editingReference)
                        .keyboardShortcut("z", modifiers: [.command, .shift])
                }
                Spacer(minLength: 0)
                GlassIcon("Info", "info") { studio.showHelp = true }
                    .keyboardShortcut(",", modifiers: .command).disabled(studio.editingReference)
                GlassIcon(
                    studio.muted ? "Turn sound on" : "Mute",
                    studio.muted ? "speaker.slash.fill" : "speaker.wave.2.fill"
                ) {
                    studio.muted.toggle()
                    if !studio.muted { studio.click() }
                }
            }.padding(.horizontal, compact ? 6 : 21)
        }
    }
    @ViewBuilder private func palette(
        side: Bool, width: CGFloat, height: CGFloat, compact: Bool, railWidth: CGFloat
    ) -> some View {
        let tools = ToolPalette(studio: studio, vertical: side, compact: compact, railWidth: railWidth)
        let identity = studio.editingReference ? "Reference" : (stage == .load ? Station.bead : stage).rawValue
        ScrollView(side || (compact && stage != .draw) ? .vertical : .horizontal) {
            // Asynchronous exposure and drying can finish in a different animation transaction.
            // Give each set of actions a fresh identity while retaining the moving ink lid.
            tools.environment(\.actionWidth, side ? min(width - 32, 202) : nil)
                .modifier(DockArrival())
                .id(identity)
                .transition(.identity)
                .disabled(studio.drying).allowsHitTesting(
                    !studio.touching || studio.spray != nil || studio.knife != nil
                ).padding(
                    .horizontal, side ? 7 : compact ? 10 : 18
                ).padding(.vertical, side ? 20 : compact ? 10 : 4)
                .frame(minWidth: width, minHeight: height)
        }
        // Replace the old controls before the new row fades in. Animating the
        // ScrollView's intrinsic size can briefly stack two labels in one pill.
        .transaction(value: identity) { $0.animation = nil }
        .scrollClipDisabled(!compact)
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: width, height: height).zIndex(2)
    }
}

private struct DockArrival: ViewModifier {
    @State private var ready = false
    func body(content: Content) -> some View {
        content.opacity(ready ? 1 : 0)
            .onAppear { withAnimation(.easeOut(duration: 0.14)) { ready = true } }
    }
}

struct ToolPalette: View {
    @Bindable var studio: Studio
    let vertical: Bool
    let compact: Bool
    let railWidth: CGFloat
    var item: Impression { studio.work }
    var stage: Station { studio.work.stage }
    var body: some View {
        let layout =
            vertical ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: compact ? 10 : 17))
        if stage == .draw && studio.editingReference {
            ReferenceTools(studio: studio, vertical: vertical, compact: compact)
        } else {
            layout {
                physical
                if vertical {
                    actions
                } else if compact {
                    if stage == .draw || stage == .pull || stage == .flood || stage == .register || stage == .wash
                        || stage == .bead || stage == .load || stage == .coat || stage == .rack
                    {
                        VStack(spacing: 5) { actions }
                    } else if stage == .reveal || stage == .kept {
                        LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 10) { actions }
                            .frame(maxWidth: 620)
                    } else {
                        actions
                    }
                } else {
                    actions
                }
            }

        }
    }

    @ViewBuilder var physical: some View {
        let d: CGFloat = vertical ? 122 : (compact ? 65 : 90)
        switch stage {
        case .draw:
            DrawingTools(studio: studio, compact: compact)
        case .stretch, .coat:
            if !compact {
                Acetate(image: studio.mask)
                    .frame(width: d * 0.76, height: d * 0.95)
                    .rotationEffect(.degrees(studio.lefty ? 8 : -8)).padding(9)
            }
        case .wash:
            HoseDock(studio: studio, vertical: vertical, size: railWidth * 0.86 * 0.2136)
        case .bead, .load:
            PigmentPot(studio: studio, size: d)
        case .paper:
            Button {
                studio.insertSheet()
            } label: {
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        PrintSheet(image: nil).frame(width: d * 0.76, height: d * 0.95)
                            .rotationEffect(.degrees(Double(2 - i) * 4 - 4))
                    }
                }.padding(6)
            }.buttonStyle(PhysicalPress()).accessibilityLabel("Fresh paper")
        case .register:
            if !compact {
                Acetate(image: studio.mask).frame(width: d * 0.71, height: d * 0.8875)
                    .rotationEffect(.degrees(-8)).padding(8)
            }
        case .rack:
            TextField(
                "Add name", text: $studio.work.edition,
                prompt: Text("Add name").foregroundStyle(Color.graphite.opacity(0.74))
            )
            .font(.body.monospacedDigit()).multilineTextAlignment(.center)
            .padding(.horizontal, 12).frame(width: 185, height: 50)
            .glassEffect(.regular.interactive(), in: .capsule)
            .autocorrectionDisabled()
            .onChange(of: studio.work.edition) { _, value in
                if value.count > 22 { studio.work.edition = String(value.prefix(22)) }
                studio.save()
            }
        default: EmptyView()
        }
    }
    @ViewBuilder var actions: some View {
        switch stage {
        case .draw:
            if vertical {
                reference
                mount
            } else {
                VStack(spacing: 8) {
                    reference
                    mount
                }
            }
        case .stretch:
            Button("Stretch mesh") {
                studio.checkpoint()
                studio.work.tension = 1
                studio.move(.coat, checkpoint: false, effect: .latch)
            }.printButton()
        case .coat:
            Button("UV machine") { studio.dry(then: .position) }.printButton(primary: true)
                .disabled(item.press.coating < 0.05)
            if item.press.coating < 0.999 {
                Button("Coat again") {
                    studio.checkpoint()
                    withAnimation(studio.easing) { studio.work.coater = .init(x: 0.5, y: 1) }
                }.printButton()
            }
        case .position, .closed, .peel, .load, .bead, .flood, .lower: EmptyView()
        case .wash:
            Button("Dry screen", action: studio.readyForInk).printButton(primary: true)
                .disabled(item.press.washProgress == 0)
        case .paper:
            Button("Slide in paper") { studio.insertSheet() }.printButton(primary: true)
        case .pull:
            if item.blade > 0.001 {
                Button("Lift frame", action: studio.lift).printButton(primary: true)
                Button("Another pass") {
                    studio.checkpoint()
                    withAnimation(studio.easing) { studio.work.blade = 0 }
                    studio.save()
                }.printButton()
            }
        case .register:
            Button("Use position") { studio.move(.load, effect: .slide) }.printButton(primary: true)
            Button("Align crosses") {
                studio.checkpoint()
                withAnimation(studio.easing) { studio.work.registration = .zero }
                studio.save()
            }.printButton()
        case .reveal:
            if studio.lesson == .pair {
                Button(studio.firstPull == nil ? "Next sheet" : "Compare", action: studio.nextPair).printButton(
                    primary: true)
            } else {
                if item.canFinishPull {
                    Button("Lower again", action: studio.lower).printButton()
                }
                if let next = item.nextScreen {
                    Button(
                        next == .waves
                            ? "Print blue waves" : (next == .ocean ? "Print oceans" : "Print continents")
                    ) {
                        studio.addColour(waves: true)
                    }.printButton(primary: true)
                }
                if item.nextScreen == nil || item.film.motif == .sun {
                    Button("Add layer") { studio.addColour(waves: false) }.printButton()
                }
                Button("Keep print") { studio.move(.rack, effect: .slide) }.printButton(
                    primary: item.nextScreen == nil)
                if !item.canFinishPull && !studio.guided {
                    Button("Lower again", action: studio.lower).printButton()
                }
            }
        case .rack:
            Button("Save print", action: studio.keep).printButton(primary: true)
        case .kept:
            if studio.rendering {
                ProgressView("Rendering 4K…").font(.footnote)
            } else {
                Button {
                    studio.export(toWall: true)
                } label: {
                    Label("On my wall", systemImage: "arkit")
                }.printButton(primary: true)
                Button {
                    studio.export(toWall: false)
                } label: {
                    Label("Share", systemImage: "square.and.arrow.up")
                }.printButton(primary: true)
                if item.films.count > 1 {
                    Menu {
                        ForEach(Array(item.films.indices), id: \.self) { i in
                            Button("Screen \(i+1) · \(item.films[i].plate?.title ?? item.films[i].motif.rawValue)")
                            { studio.another(i) }
                        }
                    } label: {
                        Text("Print another").font(.headline).frame(width: vertical ? 168 : nil).frame(
                            minHeight: 38)
                    }
                    .printButton()
                } else {
                    Button("Print another") { studio.another() }.printButton()
                }
            }
        case .compare: EmptyView()
        }
    }
    @State private var loadingImage = false
    @ViewBuilder var reference: some View {
        if studio.work.reference == nil {
            ReferencePicker(studio: studio, busy: $loadingImage)
        } else {
            Button(action: studio.editReference) {
                Label("Image", systemImage: "photo.fill")
            }.printButton()
        }
    }
    var mount: some View {
        Button("Make screen") {
            studio.checkpoint()
            withAnimation(studio.easing) {
                studio.viewport = FilmViewport()
                studio.work.mount()
                studio.refreshReference()
            }
            studio.click(.slide)
            studio.save()
        }.printButton(primary: true).disabled(!studio.hasInk || loadingImage)
    }
}
