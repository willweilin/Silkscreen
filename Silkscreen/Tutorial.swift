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
                "Trace a reference or draw freehand. Wherever you draw in black, the screen will let ink through."),
        LessonPage(
            image: "Hinge", title: "Open the stencil",
            instructions:
                "Stretch the mesh down. Coat it upwards, dry it and expose it under the film. Lift off the film and rinse away the soft parts."
        ),
        LessonPage(
            image: "Ink", title: "Lay a bead of ink",
            instructions:
                "Open the ink pot. Bring the knife to the bottom of the mesh and spread a line of ink from one side to the other."
        ),
        LessonPage(
            image: "Flood", title: "Fill the mesh",
            instructions:
                "With the frame raised, push the squeegee up through the ink. Slide paper underneath and lower the frame."
        ),
        LessonPage(
            image: "Pull", title: "Pull and lift",
            instructions:
                "Pull the squeegee towards you. Drag the bottom rail up to reveal your print. Lower it for another pass or add a second colour."
        ),
    ]
    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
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
                            wide ? AnyLayout(HStackLayout(spacing: 44)) : AnyLayout(VStackLayout(spacing: 18))
                        ScrollView {
                            VStack(spacing: 16) {
                                layout {
                                    Image("Guide" + step.image).resizable().scaledToFill()
                                        .frame(
                                            width: min(geo.size.width * (wide ? 0.43 : 0.80), 550),
                                            height: max(128, min(geo.size.height * (wide ? 0.39 : 0.24), 385))
                                        )
                                        .clipped().overlay(Rectangle().strokeBorder(.white, lineWidth: 8))
                                        .sheetShadow().rotationEffect(.degrees(-3))
                                        .accessibilityLabel("Workshop photograph · " + step.title)
                                    TutorialMotion(page: i, active: page == i)
                                        .frame(
                                            width: min(
                                                geo.size.width * 0.55, geo.size.height * (wide ? 0.30 : 0.22))
                                        )
                                        .frame(height: geo.size.height * (wide ? 0.365 : 0.268))
                                }.padding(.vertical, 22)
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
                        Button("Previous") { withAnimation { page -= 1 } }.printButton()
                    }
                    Button(page == pages.count - 1 ? "Start tutorial print" : "Next") {
                        if page == pages.count - 1 { start() } else { withAnimation { page += 1 } }
                    }.printButton(primary: true)
                    if page == 0 {
                        Button("Try it now", action: start).printButton()
                    }
                }.padding(.bottom, 14)
            }
        }.background { Worktop(mat: studio.mat) }.fontDesign(.rounded).foregroundStyle(Color.graphite)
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
    @State private var sun = Film().mask(480)
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            let h = w * 1.215
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !active || reduced)) { tick in
                let cycle =
                    reduced ? 0.58 : tick.date.timeIntervalSince(start).truncatingRemainder(dividingBy: 4.8) / 4.8
                let progress = min(1, max(0, cycle / 0.65))
                let lift = page == 4 ? max(0, min(1, (cycle - 0.68) * 5)) : 0
                ZStack {
                    PrintSheet(image: nil)
                    if page == 4 {
                        Image(decorative: sun, scale: 1).resizable().renderingMode(.template).foregroundStyle(
                            Color.studioRed)
                    }
                    if page == 0 {
                        Acetate(image: nil)
                        Image(decorative: sun, scale: 1).resizable().mask(alignment: .leading) {
                            Rectangle().frame(width: w * progress)
                        }
                        Image(systemName: "pencil").font(.largeTitle).position(
                            x: w * progress + 12, y: h * 0.39 - 10)
                    } else {
                        ZStack {
                            Color.white.opacity(0.7)
                            Rectangle().fill(page == 1 ? Color.teal : Color.studioRed)
                                .frame(
                                    height: h * (page == 1 || page == 3 ? progress : page == 4 ? 1 - progress : 0)
                                )
                                .frame(maxHeight: .infinity, alignment: .bottom)
                            if page == 1 && cycle > 0.65 {
                                Image(decorative: sun, scale: 1).resizable().renderingMode(.template)
                                    .foregroundStyle(cycle < 0.78 ? .indigo : Color.white)
                            }
                            SilkWeave()
                            WoodenRailFrame()
                        }.rotation3DEffect(
                            .degrees(lift * 84), axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.17)
                        if page == 1 {
                            ScoopCoater(wet: 1 - progress * 0.7).frame(width: w * 0.88).offset(
                                y: h * (0.44 - 0.88 * progress)
                            )
                            .opacity(cycle > 0.65 ? 0 : 1)
                            if cycle > 0.8 {
                                SprayHead().frame(width: w * 0.12).offset(x: w * ((cycle - 0.8) * 3 - 0.3))
                            }
                        } else if page == 2 {
                            Capsule().fill(Color.studioRed.gradient).frame(
                                width: w * progress * 0.78, height: w * 0.06
                            )
                            .offset(x: w * (progress - 1) * 0.39, y: h * 0.38)
                            PaletteKnife(ink: .studioRed, load: 1).frame(width: w * 0.09)
                                .rotationEffect(.degrees(-48)).offset(
                                    x: w * (progress - 0.5) * 0.78 + 12, y: h * 0.40)
                        } else {
                            Squeegee(ink: .studioRed, flex: 0.6, load: 0.82).frame(width: w * 0.87)
                                .offset(y: h * (page == 3 ? 0.43 - 0.86 * progress : 0.86 * progress - 0.49))
                                .opacity(1 - lift * 3)
                        }
                    }
                }.frame(width: w, height: h)
            }
        }.aspectRatio(1 / 1.215, contentMode: .fit).onChange(of: active) { _, _ in start = Date() }
    }
}
