import SwiftUI

struct PrintTutorial: View {
    let studio: Studio
    @State private var page = 0
    @State private var credits = false
    private struct LessonPage {
        let image: String, title: String, instructions: String
    }
    private let pages = [
        LessonPage(
            image: "Film", title: "Draw on clear film",
            instructions:
                "Trace a photo or draw freehand on the clear film. Your black marks will block the light when you expose the screen."
        ),
        LessonPage(
            image: "Hinge", title: "Open the stencil",
            instructions:
                "Pull the mesh down and coat it from the bottom up. Drag the UV lid closed and press the dark switch. Peel off the film and rinse away the soft emulsion under your drawing."
        ),
        LessonPage(
            image: "Ink", title: "Lay a bead of ink",
            instructions:
                "Lift the lid off the ink pot. Drag the loaded knife from the bottom left along the dotted line to lay a bead of ink."
        ),
        LessonPage(
            image: "Flood", title: "Fill the mesh",
            instructions:
                "Push the squeegee away from you to fill the open mesh with ink. Slide a clean sheet under the frame. You’re ready to pull."
        ),
        LessonPage(
            image: "Pull", title: "Pull and lift",
            instructions:
                "Pull the squeegee toward you. Lift the bottom rail to see the ink on paper. You can lower the frame to finish a short pull or add another color."
        ),
    ]
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width >= 620 && geo.size.width > geo.size.height * 0.89
            VStack(spacing: 12) {
                HStack {
                    GlassIcon("Close tutorial", "xmark") { studio.showTutorial = false }
                    Spacer()
                    Text("Tutorial").font(.title2.bold())
                    Spacer()
                    GlassIcon("Photo credits", "info.circle") { credits = true }
                }.padding(.horizontal, 20)
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        let step = pages[i]
                        let layout =
                            wide ? AnyLayout(HStackLayout(spacing: 26)) : AnyLayout(VStackLayout(spacing: 8))
                        ScrollView {
                            VStack(spacing: 16) {
                                layout {
                                    Image("Guide" + step.image).resizable().scaledToFill()
                                        .frame(
                                            width: min(geo.size.width * (wide ? 0.414 : 0.78), 550),
                                            height: max(112, min(geo.size.height * (wide ? 0.36 : 0.21), 365))
                                        )
                                        .clipped().overlay(Rectangle().strokeBorder(.white, lineWidth: 8))
                                        .sheetShadow().rotationEffect(.degrees(-3))
                                        .accessibilityLabel("Workshop photograph · " + step.title)
                                    TutorialMotion(page: i, active: page == i)
                                        .frame(
                                            width: min(490, geo.size.width * (wide ? 0.42 : 0.80)),
                                            height: max(155, min(415, geo.size.height * (wide ? 0.47 : 0.29)))
                                        )
                                        .accessibilityHidden(true)
                                }.padding(.vertical, 8)
                                Text(step.title).font(.largeTitle.bold())
                                Text(step.instructions).font(.title3.weight(.medium)).frame(maxWidth: 660)
                            }.multilineTextAlignment(.center).padding(24)
                                .frame(maxWidth: .infinity, minHeight: max(240, geo.size.height - 210))
                        }.scrollBounceBehavior(.basedOnSize).tag(i)
                    }
                }.tabViewStyle(.page(indexDisplayMode: .never))
                HStack(spacing: 9) {
                    ForEach(pages.indices, id: \.self) { i in
                        Capsule().fill(page == i ? Color.studioRed : .black.opacity(0.25)).frame(
                            width: i == page ? 24 : 8, height: 8)
                    }
                }.accessibilityElement().accessibilityLabel("Step \(page+1) of \(pages.count)")
                HStack(spacing: 14) {
                    if page > 0 {
                        if geo.size.width < 470 {
                            GlassIcon("Previous", "chevron.left") { withAnimation { page -= 1 } }
                        } else {
                            Button("Previous") { withAnimation { page -= 1 } }.printButton()
                        }
                    }
                    Button(page == pages.count - 1 ? "Start tutorial print" : "Next") {
                        if page == pages.count - 1 { start() } else { withAnimation { page += 1 } }
                    }.printButton(primary: true)
                }.padding(.bottom, 14)
            }
        }.background { Worktop() }.fontDesign(.rounded).foregroundStyle(Color.graphite)
            .sheet(isPresented: $credits) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            Text(
                                "Workshop photographs from Wikimedia Commons. Photos are displayed in cropped frames."
                            ).font(.headline)
                            Text("Film, frame and ink · Scrud123")
                            Link(
                                "Register a screen print using acetate",
                                destination: URL(
                                    string:
                                        "https://commons.wikimedia.org/wiki/File:Register_a_screen_print_using_acetate.jpg"
                                )!)
                            Link(
                                "Screen print squeegee hand bench",
                                destination: URL(
                                    string:
                                        "https://commons.wikimedia.org/wiki/File:Screen_print_squeegee_hand_bench.jpg"
                                )!)
                            Link(
                                "Squeegee and ink for screen printing",
                                destination: URL(
                                    string:
                                        "https://commons.wikimedia.org/wiki/File:Squeegee_and_ink_for_screen_printing.jpg"
                                )!)
                            Link(
                                "CC BY-SA 3.0",
                                destination: URL(string: "https://creativecommons.org/licenses/by-sa/3.0/")!)
                            Text("Flood · Ahmad Ali Karim")
                            Link(
                                "Screen printing demonstration at TEDxUTM · resized",
                                destination: URL(
                                    string:
                                        "https://commons.wikimedia.org/wiki/File:Screen_printing_demonstration_at_TEDxUTM.jpg"
                                )!)
                            Link(
                                "CC0",
                                destination: URL(string: "https://creativecommons.org/publicdomain/zero/1.0/")!)
                            Text("Pull · Manolis Angelakis")
                            Link(
                                "OSCAL 2017 silkscreen printed materials 28 · resized",
                                destination: URL(
                                    string:
                                        "https://commons.wikimedia.org/wiki/File:OSCAL_2017_silkscreen_printed_materials_28.jpg"
                                )!)
                            Link(
                                "CC BY 4.0",
                                destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                        }.padding(24)
                    }.navigationTitle("Photo credits").toolbar { Button("Done") { credits = false } }
                }
            }
    }
    func start() {
        studio.showTutorial = false
        studio.new(true)
    }
}

private struct TutorialMotion: View {
    let page: Int
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start = Date()
    @State private var sun = Film().mask(520)

    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width * 0.655, g.size.height * 0.68)
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !active || reduced)) { tick in
                let duration = page == 1 ? 9.2 : 5.8
                let elapsed = tick.date.timeIntervalSince(start)
                let time =
                    reduced
                    ? (page == 4 ? 0.79 : 0.49) : elapsed.truncatingRemainder(dividingBy: duration) / duration
                PressLesson(page: page, phase: time, width: w, sun: sun)
                    .frame(width: g.size.width, height: g.size.height)
            }
        }
        .onChange(of: active) { _, value in if value { start = Date() } }
    }
}

private struct PressLesson: View {
    let page: Int
    let phase: CGFloat
    let width: CGFloat
    let sun: CGImage

    private var h: CGFloat { width * 1.215 }
    private var w: CGFloat { width * 0.86 }
    private var depth: CGFloat { w * 1.25 }
    private var ink: Color { Pigment.red.color }
    private var coating: Color { Color(red: 0.03, green: 0.55, blue: 0.53) }
    private func ramp(_ lower: CGFloat, _ upper: CGFloat) -> CGFloat {
        let t = min(1, max(0, (phase - lower) / (upper - lower)))
        return t * t * (3 - 2 * t)
    }
    private var exposure: CGFloat {
        page == 1 ? ramp(0.36, 0.399) - ramp(0.718, 0.77) : 0
    }
    private var lift: CGFloat {
        if page == 3 { return 0.18 * (1 - ramp(0.81, 0.94)) }
        if page == 4 { return ramp(0.59, 0.84) * 0.96 }
        return 0
    }

    var body: some View {
        ZStack {
            ZStack {
                if page == 0 {
                    drawing
                } else {
                    if page >= 3 { paper }
                    ZStack {
                        ZStack {
                            ZStack { mesh }.frame(width: w, height: depth).clipped()
                            WoodenRailFrame()
                            if page == 1 { preparation }
                            if page == 2 { loadInk }
                            if page == 3 || page == 4 { stroke }
                        }
                        .frame(width: width, height: h)
                        .modifier(HingeProjection(lift: lift, reach: 1.23))
                        FrameDepth(lift: lift, reach: 1.23)
                    }
                    .frame(width: width, height: h)
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.21), radius: 2 + lift * 8, x: 2 + lift * 5, y: 4 + lift * 11)
                }
            }
            .frame(width: width, height: h)
            .rotation3DEffect(.degrees(24), axis: (x: 1, y: 0, z: 0), perspective: 0.26)
            .rotationEffect(.degrees(-11))
            .opacity(1 - exposure)
            if exposure > 0 {
                UVPressDemonstration(phase: min(1, max(0, (phase - 0.39) / 0.34)), mask: sun)
                    .opacity(exposure)
            }
        }
        .opacity(1 - ramp(0.96, 1) * 0.92)
    }

    private var paper: some View {
        let arrival = page == 4 ? 1 : ramp(0.61, 0.81)
        return PrintSheet(image: nil)
            .frame(width: w, height: depth)
            .overlay {
                if page == 4 {
                    Image(decorative: sun, scale: 1).resizable().renderingMode(.template)
                        .foregroundStyle(ink)
                        .mask(alignment: .top) { Rectangle().frame(height: depth * ramp(0.05, 0.54)) }
                }
            }
            .offset(y: depth * (1 - arrival) * 0.27)
            .opacity(arrival)
    }

    @ViewBuilder private var mesh: some View {
        if page == 1 {
            let tension = 0.17 + 0.83 * ramp(0.01, 0.14)
            ZStack {
                Color(white: 0.94).opacity(0.78)
                SilkWeave(tension: tension)
            }
            .frame(width: w, height: depth * tension)
            .offset(y: (tension - 1) * depth / 2)
            Rectangle().fill(coating.gradient)
                .mask(alignment: .bottom) { Rectangle().frame(height: ramp(0.15, 0.35) * depth) }
            if phase >= 0.70 {
                Image(decorative: sun, scale: 1).resizable().renderingMode(.template)
                    .foregroundStyle(Color(white: 0.98).opacity(0.52))
                Image(decorative: sun, scale: 1).resizable().renderingMode(.template)
                    .foregroundStyle(.white)
                    .mask(alignment: .leading) { Rectangle().frame(width: w * ramp(0.76, 0.94)) }
                SilkWeave()
            }
        } else {
            coating
            Image(decorative: sun, scale: 1).resizable().renderingMode(.template)
                .foregroundStyle(page == 4 ? ink : .white)
            if page >= 3 {
                let fraction = page == 3 ? ramp(0.05, 0.54) : 1 - ramp(0.05, 0.54)
                Rectangle().fill(ink.gradient).opacity(0.92)
                    .mask(alignment: .bottom) { Rectangle().frame(height: fraction * depth) }
            }
            SilkWeave()
        }
    }

    @ViewBuilder private var preparation: some View {
        if phase > 0.125 && phase < 0.38 {
            let position = ramp(0.15, 0.35)
            ScoopCoater(wet: 1 - position * 0.71)
                .frame(width: w, height: w / 6)
                .rotation3DEffect(.degrees(28), axis: (x: 1, y: 0, z: 0), anchor: .top)
                .offset(y: depth * (0.5 - position) + w / 12)
                .opacity(ramp(0.125, 0.15) - ramp(0.35, 0.38))
        }
        if phase > 0.72 {
            let x = ramp(0.76, 0.94)
            ZStack {
                Canvas { ctx, size in
                    for i in 0..<13 {
                        let f = CGFloat(i - 6) / 6
                        let start = CGPoint(x: size.width / 2, y: size.height)
                        let end = CGPoint(x: size.width * (0.5 + f * 0.5), y: pow(f, 2) * size.height * 0.44)
                        var line = Path()
                        line.move(to: start)
                        line.addLine(to: end)
                        ctx.stroke(line, with: .color(.white.opacity(0.84)), lineWidth: 1.2)
                    }
                }
                .frame(width: w * 0.31, height: w * 0.22)
                .offset(y: -w * 0.17)
                SprayHead().frame(width: w * 0.15, height: w * 0.36)
                    .offset(y: w * 0.11)
            }
            .rotationEffect(.degrees(-24))
            .offset(x: w * (x - 0.45) * 0.82, y: w * 0.012)
            .opacity(1 - ramp(0.93, 0.98))
        }
    }

    private var loadInk: some View {
        let travel = ramp(0.16, 0.385)
        let spread = ramp(0.39, 0.83)
        let x = w * (-0.4 + spread * 0.8)
        let y = depth * 0.413
        return ZStack {
            InkPot(ink: ink, open: true)
                .frame(width: w * 0.32, height: w * 0.32)
                .overlay {
                    SurfaceImage(.lid, ink)
                        .rotationEffect(.degrees(-35 * travel))
                        .offset(y: -w * 0.35 * travel)
                        .shadow(color: .black.opacity(0.23), radius: 5 * travel, y: 6 * travel)
                }
                .offset(x: -w * 0.56, y: depth * 0.043)
                .opacity(1 - ramp(0.32, 0.41))
            Capsule().strokeBorder(.white.opacity(0.9), style: StrokeStyle(lineWidth: 1.3, dash: [3, 3]))
                .frame(width: w * 0.84, height: w * 0.075)
                .offset(y: depth * 0.413)
                .opacity(travel)
            Capsule().fill(ink.gradient)
                .overlay(alignment: .top) {
                    Capsule().fill(.white.opacity(0.38)).frame(height: 1).padding(.top, w * 0.01)
                }
                .frame(width: w * spread * 0.8, height: w * 0.054)
                .offset(x: w * 0.4 * (spread - 1), y: depth * 0.413)
            PaletteKnife(ink: ink, load: 1 - spread * 0.83)
                .frame(width: w * 0.095, height: w * 0.38)
                .rotationEffect(.degrees(-78 + 13 * spread), anchor: .top)
                .offset(x: x, y: y + w * 0.19)
                .opacity(ramp(0.32, 0.39) - ramp(0.84, 0.9))
        }
    }

    private var stroke: some View {
        let flood = page == 3
        let progress = ramp(0.05, 0.54)
        let axis = flood ? 1 - progress : progress
        return Squeegee(ink: ink, flex: 0.61, load: 0.62)
            .frame(width: w * 0.98, height: w * 0.245)
            .rotation3DEffect(.degrees(19), axis: (x: 1, y: 0, z: 0), anchor: .bottom)
            .rotationEffect(.degrees(flood ? 180 : 0))
            .offset(y: depth * (axis - 0.5) + (flood ? 1 : -1) * w * 0.1225)
            .opacity(1 - ramp(0.54, 0.595))
    }

    private var drawing: some View {
        let progress = ramp(0.08, 0.83)
        let start = CGPoint(x: w * 0.21, y: depth * 0.19)
        let end = CGPoint(x: w * (0.21 - progress * 0.079), y: depth * (0.19 - progress * 0.117))
        return ZStack(alignment: .topLeading) {
            Acetate(image: sun, sheen: progress, isShadow: true)
            Path { p in
                p.move(to: start)
                p.addLine(to: end)
            }.stroke(Color.graphite, style: .init(lineWidth: w * 0.03, lineCap: .round))
            TutorialStylus()
                .frame(width: w * 0.068, height: w * 0.77)
                .rotationEffect(.degrees(116 - 14 * progress), anchor: .bottom)
                .position(x: end.x, y: end.y - w * 0.385)
        }
        .frame(width: w, height: depth)
    }
}

private struct TutorialStylus: View {
    var body: some View {
        Canvas { c, s in
            let w = s.width
            let h = s.height
            let barrel = Path(roundedRect: CGRect(x: 0, y: 0, width: w, height: h * 0.88), cornerRadius: w * 0.36)
            let tip = Path { p in
                p.move(to: CGPoint(x: 0.5 * w, y: h))
                p.addLine(to: CGPoint(x: 0, y: 0.85 * h))
                p.addLine(to: CGPoint(x: w, y: 0.85 * h))
                p.closeSubpath()
            }
            let finish = GraphicsContext.Shading.linearGradient(
                .init(colors: [Color(white: 0.64), .white, Color(white: 0.92), Color(white: 0.62)]),
                startPoint: .zero, endPoint: .init(x: w, y: 0))
            c.fill(barrel, with: finish)
            c.fill(tip, with: finish)
            c.fill(Path(CGRect(x: 0, y: h * 0.12, width: w, height: 0.03 * h)), with: .color(.gray))
        }
        .shadow(color: .black.opacity(0.28), radius: 2, x: 4, y: 3)
    }
}
