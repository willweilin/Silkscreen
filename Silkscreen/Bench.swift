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
            let side = size.width >= 720 && size.width > size.height * 1.06 && !type.isAccessibilitySize
            let compact = size.width < 560 || size.height < 540 || type.isAccessibilitySize
            let dock = side ? min(266, size.width * 0.286) : size.width
            let showHint = studio.guided || studio.lesson != nil || voiceOver || studio.editingReference
            let hint = (stage == .draw || showHint) ? min(max(barHeight, compact ? 56 : 52), 90) : 12
            // Reserve the same space at every station. In a small window the controls wrap.
            let bottomHeight: CGFloat =
                type.isAccessibilitySize ? 216 : (stage == .draw ? 183 : (compact ? 154 : 159))
            let controlsH: CGFloat = side ? 0 : min(bottomHeight, size.height * 0.33)
            let available = max(118, size.height - 64 - hint - controlsH)
            let span = side ? size.width - dock - 38 : size.width
            let w =
                stage == .draw
                ? max(80, min(span * 0.94, available / 1.245)) : max(85, min(span * 0.78, available / 1.476))
            VStack(spacing: 0) {
                navigation(compact: size.width < 560 || size.height < 540).frame(height: 64).allowsHitTesting(
                    !studio.touching)
                ZStack {
                    if showHint {
                        Text(studio.instruction)
                            .font(.headline).multilineTextAlignment(.center)
                            .minimumScaleFactor(0.78).lineLimit(3)
                            .padding(.horizontal, 16).padding(.vertical, 9)
                            .glassEffect(.regular, in: .capsule)
                            .padding(.horizontal, 10)
                            .contentTransition(.identity)
                            .opacity(studio.touching ? 0.15 : 1)
                    }
                }
                .animation(.easeOut(duration: 0.2), value: studio.touching)
                .frame(height: hint).id(stage)
                if stage == .compare {
                    Comparison(studio: studio)
                } else {
                    HStack(spacing: 0) {
                        if side && studio.lefty {
                            palette(side: true, width: dock, height: available, compact: compact)
                        }
                        WorkSurface(
                            studio: studio, space: space, width: w,
                            canvasSize: CGSize(width: span, height: available)
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if side && !studio.lefty {
                            palette(side: true, width: dock, height: available, compact: compact)
                        }
                    }
                    .padding(.horizontal, side ? 19 : 0)
                    .frame(height: available)
                    if !side { palette(side: false, width: dock, height: controlsH, compact: compact) }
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
                if stage != .kept && stage != .compare {
                    GlassIcon("Undo", "arrow.uturn.backward") { studio.undo() }
                        .disabled(studio.undoStack.isEmpty || studio.editingReference)
                        .keyboardShortcut("z", modifiers: .command)
                    GlassIcon("Redo", "arrow.uturn.forward") { studio.undo(true) }
                        .disabled(studio.redoStack.isEmpty || studio.editingReference)
                        .keyboardShortcut("z", modifiers: [.command, .shift])
                }
                Spacer(minLength: 0)
                if let lesson = studio.lesson {
                    if !compact { Text(lesson.rawValue).font(.headline) }
                    GlassIcon("End practice", "xmark", action: studio.leave)
                    GlassIcon("Repeat practice", "arrow.counterclockwise", action: studio.restart)
                } else if compact {
                    GlassIcon("Bench", "house.fill", action: studio.leave)
                } else {
                    Button(action: studio.leave) { Label("Bench", systemImage: "house.fill") }.printButton()
                }
                Spacer(minLength: 0)
                GlassIcon("Settings", "gearshape") { studio.showHelp = true }
                    .keyboardShortcut(",", modifiers: .command).disabled(studio.editingReference)
                GlassIcon(
                    studio.muted ? "Turn sound on" : "Mute", studio.muted ? "speaker.slash.fill" : "music.note"
                ) {
                    studio.muted.toggle()
                    if !studio.muted { studio.click() }
                }
            }.padding(.horizontal, compact ? 6 : 21)
        }
    }
    @ViewBuilder private func palette(side: Bool, width: CGFloat, height: CGFloat, compact: Bool) -> some View {
        let tools = ToolPalette(studio: studio, vertical: side, compact: compact)
        ScrollView(side || (compact && stage != .draw) ? .vertical : .horizontal) {
            // Asynchronous exposure and drying can finish in a different animation transaction.
            // Give each set of actions a fresh identity while retaining the moving ink lid.
            tools.environment(\.actionWidth, side ? min(width - 32, 202) : nil)
                .id(stage == .load ? Station.bead : stage)
                .transition(
                    .asymmetric(
                        insertion: .opacity.animation(.easeOut(duration: 0.14).delay(0.07)),
                        removal: .opacity.animation(.easeIn(duration: 0.085)))
                )
                .disabled(studio.drying).allowsHitTesting(!studio.touching || studio.knife != nil).padding(
                    .horizontal, side ? 7 : compact ? 10 : 18
                ).padding(.vertical, side ? 20 : compact ? 10 : 4)
                .frame(minWidth: width, minHeight: height)
        }
        .scrollClipDisabled(!compact)
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: width, height: height)
    }
}

struct ToolPalette: View {
    @Bindable var studio: Studio
    let vertical: Bool
    let compact: Bool
    var item: Impression { studio.work }
    var stage: Station { studio.work.stage }
    var body: some View {
        let layout =
            vertical ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: compact ? 10 : 17))
        if stage == .draw && studio.editingReference {
            ReferenceTools(studio: studio, vertical: vertical)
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
            .animation(studio.easing, value: stage)
        }
    }

    @ViewBuilder var physical: some View {
        let d: CGFloat = vertical ? 122 : (compact ? 65 : 90)
        switch stage {
        case .draw:
            VStack(spacing: 10) {
                DrawingTools(studio: studio, compact: compact)
                HStack(spacing: 8) {
                    GlassIcon("Fit film", "arrow.down.right.and.arrow.up.left") {
                        withAnimation(.smooth(duration: 0.24)) {
                            studio.viewport = FilmViewport()
                            studio.detail = false
                        }
                    }
                    Text(Double(studio.viewport.scale).formatted(.percent.precision(.fractionLength(0))))
                        .font(.subheadline.bold()).monospacedDigit().frame(minWidth: 50)
                    GlassIcon("Detail zoom", "plus.magnifyingglass", selected: studio.detail) {
                        withAnimation(.smooth(duration: 0.24)) {
                            studio.detail.toggle()
                            studio.viewport = FilmViewport(scale: studio.detail ? 2 : 1)
                        }
                    }
                }
            }
        case .stretch, .coat:
            if !compact {
                Acetate(image: studio.mask)
                    .frame(width: d * 0.76, height: d * 0.95)
                    .rotationEffect(.degrees(studio.lefty ? 8 : -8)).padding(9)
            }
        case .wash:
            if !compact {
                SprayHead().frame(width: d * 0.45, height: d * 1.08)
                    .rotationEffect(.degrees(studio.lefty ? 16 : -16)).opacity(studio.spray == nil ? 1 : 0.3)
            }
        case .bead, .load:
            HStack(spacing: 8) {
                Button {
                    if stage == .load { studio.move(.bead, effect: .latch) } else { studio.loadBead() }
                } label: {
                    InkPot(ink: item.ink.color, open: stage == .bead)
                        .frame(width: d, height: d)
                }
                .buttonStyle(PhysicalPress())
                .accessibilityLabel(stage == .load ? "Open \(item.ink.name) ink" : "Scoop \(item.ink.name) ink")
                if stage == .bead && !compact {
                    PaletteKnife(ink: item.ink.color, load: 1)
                        .frame(width: d * 0.26, height: d * 1.04)
                        .rotationEffect(.degrees(15)).padding(.horizontal, 8)
                        .contentShape(Rectangle())
                        .opacity(studio.knife == nil ? 1 : 0.15)
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 2, coordinateSpace: .named("bench"))
                                .onChanged { studio.moveKnife(to: $0.location) }
                                .onEnded { studio.dropInk(at: $0.location) }
                        )
                        .onTapGesture(perform: studio.loadBead)
                }
            }
        case .paper:
            Button {
                studio.move(.lower, effect: .slide)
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
        case .pull, .flood:
            VStack(spacing: 0) {
                Label("Pressure", systemImage: "hand.point.down").font(.subheadline.weight(.semibold))
                Slider(value: $studio.pressure, in: 0.25...1)
                    .frame(width: compact ? 119 : 158).accessibilityLabel("Blade pressure")
            }
        case .rack:
            TextField("Edition, e.g. 1/5", text: $studio.work.edition)
                .font(.body.monospacedDigit()).multilineTextAlignment(.center)
                .frame(width: 157, height: 44)
                .glassEffect(.regular.interactive(), in: .capsule)
                .autocorrectionDisabled()
                .onChange(of: studio.work.edition) { _, value in
                    if value.count > 12 { studio.work.edition = String(value.prefix(12)) }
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
                if item.films.isEmpty { photoPrint }
                designs
                mount
            } else {
                VStack(spacing: 8) {
                    reference
                    designs
                }
                VStack(spacing: 8) {
                    if item.films.isEmpty { photoPrint }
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
        case .position:
            Button("Close lid") { studio.move(.closed, effect: .latch) }.printButton(primary: true)
        case .closed:
            Button(studio.exposing ? "Exposing…" : "Switch on", action: studio.expose)
                .printButton(primary: true).disabled(studio.exposing)
        case .peel:
            Button("Lift film") { studio.move(.wash, effect: .slide) }.printButton(primary: true)
        case .wash:
            Button {
                studio.light.toggle()
                studio.refreshMesh()
            } label: {
                Label(
                    studio.light ? "Set down" : "Check light",
                    systemImage: studio.light ? "lightbulb.fill" : "lightbulb")
            }.printButton()
            Button("Dry screen", action: studio.readyForInk).printButton(primary: true)
                .disabled(item.press.washProgress == 0)
        case .load:
            Button {
                studio.showingInks = true
            } label: {
                HStack {
                    Circle().fill(item.ink.color).frame(width: 17, height: 17)
                    Text(item.ink.name)
                }
            }.printButton()
            Button("Open pot") { studio.move(.bead, effect: .latch) }.printButton(primary: true)
        case .bead:
            Button("Lay ink", action: studio.loadBead).printButton(primary: true)
        case .flood:
            Button("Flood stroke") { studio.fineControls = true }.printButton()
        case .paper:
            Button("Slide in paper") { studio.move(.lower, effect: .slide) }.printButton(primary: true)
        case .lower:
            Button("Lower frame", action: studio.lower).printButton(primary: true)
        case .pull:
            if item.blade > 0.001 {
                Button("Lift frame", action: studio.lift).printButton(primary: true)
                Button("Another pass") {
                    studio.checkpoint()
                    withAnimation(studio.easing) { studio.work.blade = 0 }
                    studio.save()
                }.printButton()
            } else {
                Button("Pull distance") { studio.fineControls = true }.printButton()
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
                if item.pendingColours != nil {
                    Button("Colour layers") { studio.photoRoute = .colours }.printButton(primary: true)
                }
                if item.press.coverage < 0.98 {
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
                if item.nextScreen == nil || !studio.guided {
                    Button("Add colour") { studio.addColour(waves: false) }.printButton()
                }
                Button("Keep print") { studio.move(.rack, effect: .slide) }.printButton(
                    primary: item.nextScreen == nil && item.pendingColours == nil)
                if item.press.coverage >= 0.98 && !studio.guided {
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
                }.printButton()
                if item.pendingColours != nil {
                    Button("Colour a copy") { studio.photoRoute = .colours }.printButton()
                }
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
    var photoPrint: some View {
        Button {
            studio.photoRoute = .browse
        } label: {
            Label("Photo print", systemImage: "photo.on.rectangle")
        }.printButton()
    }
    var reference: some View {
        Button(action: studio.editReference) {
            Label("Reference", systemImage: studio.work.reference == nil ? "photo" : "photo.fill")
        }.printButton()
    }
    var designs: some View {
        Button {
            studio.showMotifs = true
        } label: {
            Label("Designs", systemImage: "square.grid.2x2")
        }.printButton()
    }
    var mount: some View {
        Button("Make screen") {
            studio.checkpoint()
            withAnimation(studio.easing) {
                studio.viewport = FilmViewport()
                studio.detail = false
                studio.work.mount()
                studio.refreshReference()
            }
            studio.click(.slide)
            studio.save()
        }.printButton(primary: true).disabled(!studio.hasInk)
    }
}
