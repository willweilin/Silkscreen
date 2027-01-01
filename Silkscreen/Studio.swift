import Observation
import SwiftUI

enum WayIn { case welcome, collection, bench }
enum DrawingTool: String, CaseIterable {
    case pen = "Pen"
    case fill = "Fill"
    case eraser = "Pixel eraser"
    var icon: String {
        switch self {
        case .pen: "pencil.tip"
        case .fill: "paint.bucket.fill"
        case .eraser: "eraser"
        }
    }
}
enum Lesson: String, CaseIterable, Identifiable {
    case coat = "Coat"
    case expose = "Expose"
    case wash = "Rinse"
    case pull = "Pull"
    case register = "Align"
    case pair = "Two pulls"
    var id: Self { self }
    var icon: String {
        switch self {
        case .coat: "paintbrush"
        case .expose: "lightbulb"
        case .wash: "drop"
        case .pull: "arrow.down.to.line"
        case .register: "scope"
        case .pair: "rectangle.split.2x1"
        }
    }
}

@MainActor @Observable final class Studio {
    var page = WayIn.welcome
    var work = Impression()
    var collection: [StoredPrint] = []
    var guided = true
    var muted = UserDefaults.standard.bool(forKey: "silent") {
        didSet {
            UserDefaults.standard.set(muted, forKey: "silent")
            if muted { sound.stop() }
        }
    }
    var lefty = UserDefaults.standard.bool(forKey: "left") {
        didSet { UserDefaults.standard.set(lefty, forKey: "left") }
    }
    var pressure: CGFloat = 0.72
    var penWidth: CGFloat = 0.006
    var eraserWidth: CGFloat = 0.05
    var nibWidth: CGFloat { tool == .eraser ? eraserWidth : penWidth }
    var rasterPreview: CGImage?
    var missedFill = false
    var inkPicker = false
    var inkChosen = false
    @ObservationIgnored var previousInkX: CGFloat?
    var showTutorial = false
    var editingReference = false
    @ObservationIgnored var referenceStart: Impression?
    var previewNib = false
    var draft: Mark?
    var viewport = FilmViewport()
    var referenceImage: CGImage?
    @ObservationIgnored private var referenceID: UUID?
    var hasInk = true
    var tool = DrawingTool.pen
    var light = false
    var showHelp = false
    var showMotifs = false
    var reduced = false
    var issue: String?
    var shareFile: ExportFile?
    var wallImage: WallImage?
    var rendering = false
    var loading = true
    var exposing = false
    var slideDistance: CGFloat = 0
    var touching = false
    var flex: CGFloat = 0
    var spray: CGPoint?
    var knife: CGPoint?
    @ObservationIgnored var screenRect: CGRect = .zero
    var drying = false
    @ObservationIgnored private var dryingTask: Task<Void, Never>?
    var mask: CGImage?
    var mesh: CGImage?
    var paper: CGImage?
    var lesson: Lesson?
    var firstPull: Impression?
    var practiceStart: Impression?
    var initial: Impression?
    var undoStack: [Impression] = []
    var redoStack: [Impression] = []
    private var paused: (Impression, [Impression], [Impression], Bool)?
    @ObservationIgnored let sound = StudioSound()
    @ObservationIgnored private let io = DispatchQueue(label: "Silkscreen.Files", qos: .userInitiated)
    @ObservationIgnored private var pending: DispatchWorkItem?
    @ObservationIgnored private var lightTask: Task<Void, Never>?
    @ObservationIgnored private var renderID = UUID()
    @ObservationIgnored var origin = CGPoint.zero
    @ObservationIgnored var last = CGPoint.zero
    @ObservationIgnored var originalY: CGFloat = 0
    @ObservationIgnored var raising = false
    @ObservationIgnored var gestureStage: Station?
    @ObservationIgnored var lastTime = 0.0
    var stage: Station { work.stage }
    var easing: Animation { reduced ? .easeOut(duration: 0.13) : .spring(duration: 0.48, bounce: 0.12) }

    func loadLibrary(first: Bool = false) {
        io.async { [weak self] in
            let items = Archive.entries()
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.collection = items
                if first && !items.isEmpty && self.page == .welcome { self.page = .collection }
                self.loading = false
            }
        }
    }

    func save(now: Bool = false) {
        guard page == .bench, lesson == nil else { return }
        pending?.cancel()
        var snapshot = work
        snapshot.guidance = guided
        let job = DispatchWorkItem { [weak self] in
            do { try Archive.save(snapshot) } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.issue = "This print couldn’t be saved. " + error.localizedDescription
                }
            }
        }
        pending = now ? nil : job
        if now { io.async(execute: job) } else { io.asyncAfter(deadline: .now() + 0.22, execute: job) }
    }
    func leave() {
        if lesson != nil {
            endPractice()
            return
        }
        cancelTransient()
        save(now: true)
        loadLibrary()
        withAnimation(easing) { page = .collection }
    }
    func delete(_ id: UUID) {
        do {
            try io.sync {
                try FileManager.default.removeItem(at: Archive.folder.appending(path: id.uuidString + ".silk"))
            }
            withAnimation(easing) { collection.removeAll { $0.id == id } }
        } catch { issue = error.localizedDescription }
    }
    func open(_ id: UUID) {
        do {
            let saved = try Archive.read(id)
            enter(saved, guided: saved.guidance ?? true)
        } catch { issue = "This print couldn’t be opened. " + error.localizedDescription }
    }
    func new(_ guide: Bool) {
        if page == .bench { save(now: true) }
        var item = Impression()
        if !guide { item.film.motif = .blank }
        enter(item, guided: true)
    }
    func enter(_ item: Impression, guided: Bool) {
        cancelTransient()
        lesson = nil
        paused = nil
        undoStack.removeAll()
        redoStack.removeAll()
        self.guided = guided
        self.tool = .pen
        viewport = FilmViewport()
        work = item
        if stage == .lower { work.lower() }
        refresh()
        withAnimation(.easeInOut(duration: 0.14)) { page = .bench }
    }
    func checkpoint() {
        undoStack.append(work)
        if undoStack.count > 22 { undoStack.removeFirst() }
        redoStack.removeAll()
    }
    func undo(_ redo: Bool = false) {
        guard !touching, !drying, stage != .kept, stage != .compare else { return }
        guard let previous = redo ? redoStack.popLast() : undoStack.popLast() else { return }
        if redo { undoStack.append(work) } else { redoStack.append(work) }
        restore(previous)
    }
    private func restore(_ snapshot: Impression) {
        cancelTransient()
        if stage != snapshot.stage { viewport = FilmViewport() }
        withAnimation(easing) {
            work = snapshot
            refresh()
        }
        save()
    }
    func cancelTransient() {
        lightTask?.cancel()
        dryingTask?.cancel()
        drying = false
        sound.stop()
        exposing = false
        touching = false
        draft = nil
        editingReference = false
        referenceStart = nil
        previewNib = false
        gestureStage = nil
        raising = false
        slideDistance = 0
        flex = 0
        knife = nil
        previousInkX = nil
        inkPicker = false
        inkChosen = false
        missedFill = false
        spray = nil
        light = false
        renderID = UUID()
        rendering = false
    }
    func click(_ effect: StudioSound.Effect = .click) {
        if !muted { sound.play(effect) }
    }
    func editReference() {
        referenceStart = work
        withAnimation(easing) { editingReference = true }
    }
    func finishReference(remove: Bool = false) {
        if remove { work.reference = nil }
        if let start = referenceStart,
            start.reference?.id != work.reference?.id || start.reference?.opacity != work.reference?.opacity
                || start.reference?.placement != work.reference?.placement
        {
            undoStack.append(start)
            if undoStack.count > 22 { undoStack.removeFirst() }
            redoStack.removeAll()
        }
        referenceStart = nil
        refreshReference()
        withAnimation(easing) { editingReference = false }
        save()
    }
    func setReference(_ reference: FilmReference?) {
        guard stage == .draw else { return }
        checkpoint()
        work.reference = reference
        refreshReference()
        save()
    }
    func refreshReference() {
        guard referenceID != work.reference?.id else { return }
        referenceID = work.reference?.id
        referenceImage = work.reference?.image
    }
    func refreshFilm() {
        let rendered = work.film.mask(1200, placed: false)
        mask = rendered
        rasterPreview = work.film.raster?.mask()
        hasInk = !work.film.empty
        if work.film.marks.last?.brush == .erase, let data = rendered.dataProvider?.data,
            let bytes = CFDataGetBytePtr(data)
        {
            hasInk = stride(from: 3, to: rendered.bytesPerRow * rendered.height, by: 4).contains { bytes[$0] != 0 }
        }
    }
    func refresh() {
        refreshReference()
        refreshFilm()
        refreshMesh()
        if !work.films.isEmpty || stage.hasSheet { refreshPaper() } else { paper = nil }
    }
    func refreshMesh() { mesh = PrintRenderer.mesh(work.press, ink: work.ink.rgb, light: light) }
    func refreshPaper() {
        paper = work.printImage(height: stage.onRack ? 1600 : 1024, wet: stage == .reveal, signed: stage == .kept)
    }
    func move(_ stage: Station, checkpoint makeCheckpoint: Bool = true, effect: StudioSound.Effect = .click) {
        if makeCheckpoint { checkpoint() }
        light = false
        click(effect)
        withAnimation(easing) {
            work.stage = stage
            if stage == .load {
                inkPicker = false
                inkChosen = false
            }
            if stage == .paper { slideDistance = 0 }
            if stage == .paper || stage == .lower { work.lifted = 0.155 }
            refreshMesh()
            if stage.hasSheet { refreshPaper() }
        }
        save()
        UIAccessibility.post(notification: .announcement, argument: instruction)
    }
    func choose(_ motif: Motif, angle: CGFloat = 0) {
        checkpoint()
        work.film = Film(motif: motif, angle: angle)
        if motif == .orbit { work.ink = Pigment.all[5] }
        if motif == .sun { work.ink = .red }
        refreshFilm()
        tool = .pen
        save()
    }
    func expose() {
        guard stage == .closed, !exposing else { return }
        exposing = true
        click(.hum)
        lightTask = Task {
            try? await Task.sleep(for: .seconds(1.35))
            guard !Task.isCancelled, stage == .closed else { return }
            checkpoint()
            work.press.expose(mask: work.film.mask())
            exposing = false
            move(.peel, checkpoint: false, effect: .latch)
        }
    }
    func dry(then next: Station) {
        guard !drying else { return }
        let source = stage
        drying = true
        click(.fabric)
        dryingTask = Task {
            try? await Task.sleep(for: .milliseconds(reduced ? 120 : 550))
            guard !Task.isCancelled, source == stage else {
                drying = false
                return
            }
            drying = false
            checkpoint()
            if source == .wash { work.prepared = true }
            move(next, checkpoint: false, effect: .slide)
        }
    }
    func readyForInk() {
        dry(then: work.films.isEmpty ? .load : .register)
    }
    func chooseInk(_ ink: Pigment) {
        guard stage == .load else { return }
        if work.ink != ink { checkpoint() }
        work.ink = ink
        inkChosen = true
        withAnimation(easing) { inkPicker = false }
        click(.click)
        save()
    }
    func openInk() {
        guard stage == .load, !inkPicker else { return }
        move(.bead, effect: .latch)
    }
    func startFlood() {
        guard stage == .bead, work.press.hasPlacedInk else { return }
        checkpoint()
        work.blade = 1
        move(.flood, checkpoint: false, effect: .ink)
    }

    func insertSheet(checkpoint start: Bool = true) {
        guard stage == .paper || stage == .flood || stage == .lower else { return }
        if start { checkpoint() }
        click(.slide)
        withAnimation(easing) {
            slideDistance = 1
            work.stage = .lower
            work.lower()
            refreshMesh()
            refreshPaper()
        }
        save()
    }

    func toolPoint(_ point: CGPoint) -> CGPoint {
        .init(
            x: (point.x - screenRect.minX) / max(1, screenRect.width),
            y: (point.y - screenRect.minY) / max(1, screenRect.height))
    }
    func sprayFromDock(_ point: CGPoint, finished: Bool) {
        guard stage == .wash, !drying else { return }
        let p = toolPoint(point)
        let over = (-0.08...1.08).contains(p.x) && (-0.08...1.08).contains(p.y)
        if !touching && over { begin(p, force: nil) }
        if touching { drag(p, force: nil) }
        if finished {
            if touching { end(p) } else { spray = nil }
        } else if !touching {
            spray = p
        }
    }
    func lower() {
        checkpoint()
        click(.latch)
        withAnimation(easing) {
            work.lower()
            refreshMesh()
        }
        save()
    }
    func lift() {
        guard stage == .pull else { return }
        if !raising { checkpoint() }
        click(.latch)
        refreshPaper()
        withAnimation(reduced ? .linear(duration: 0.16) : .spring(duration: 0.62, bounce: 0.06)) {
            work.lifted = 1
            work.stage = .reveal
        }
        save()
        UIAccessibility.post(
            notification: .announcement,
            argument: instruction)
    }
    func addColour(waves: Bool) {
        checkpoint()
        tool = .pen
        viewport = FilmViewport()
        click(.slide)
        withAnimation(easing) {
            work.addScreen(waves)
            refresh()
        }
        save()
    }
    func keep() {
        work.edition = work.edition.trimmingCharacters(in: .whitespacesAndNewlines)
        if lesson != nil {
            if storeCopy(work) { endPractice() }
            return
        }
        var print = work
        print.stage = .kept
        print.guidance = guided
        pending?.cancel()
        do {
            try io.sync { try Archive.save(print) }
        } catch {
            issue = error.localizedDescription
            return
        }
        click(.slide)
        withAnimation(easing) {
            work = print
            refreshPaper()
        }
        undoStack.removeAll()
        redoStack.removeAll()
    }
    func another(_ index: Int? = nil) {
        save(now: true)
        var next = work
        next.wall = nil
        if let index, work.films.indices.contains(index), index != work.films.count - 1 {
            next.press.reuseScreen(at: index)
            next.film = work.films[index]
            next.ink = Pigment(name: "Saved ink", rgb: work.press.layers[index].ink)
        }
        next.freshSheet()
        click(.slide)
        withAnimation(easing) { enter(next, guided: true) }
        save()
    }
    func export(toWall: Bool) {
        guard !rendering else { return }
        rendering = true
        let copy = work
        let task = UUID()
        renderID = task
        Task {
            do {
                let (cg, file) = try await Task.detached(priority: .userInitiated) {
                    let cg = copy.printImage(height: 4096)
                    return (cg, toWall ? nil : try Archive.writePNG(cg, id: copy.id))
                }.value
                guard task == renderID else { return }
                rendering = false
                if let file {
                    shareFile = ExportFile(url: file)
                } else {
                    wallImage = WallImage(image: UIImage(cgImage: cg))
                }
            } catch {
                rendering = false
                issue = error.localizedDescription
            }
        }
    }
    func practice(_ mode: Lesson, own: Bool) {
        showHelp = false
        save(now: true)
        paused = (work, undoStack, redoStack, guided)
        let drawing = own && hasInk ? work.film : Film()
        var item = Impression()
        item.film = drawing
        item.tension = 1
        if own { item.ink = work.ink }
        switch mode {
        case .coat: item.stage = .coat
        case .expose, .wash:
            item.press.coat(from: .init(x: 0.5, y: 1), to: .init(x: 0.5, y: 0))
            item.stage = .position
            if mode == .wash {
                item.press.expose(mask: drawing.mask())
                item.stage = .wash
            }
        case .pull, .pair:
            if own && work.isReady {
                item = work
                item.freshSheet()
            } else {
                item = Impression.ready(drawing)
                item.ink = own ? work.ink : .red
            }
            item.readyToPull()
        case .register:
            item = Impression.ready(drawing)
            item.readyToPull()
            item.pull(to: 1, pressure: 0.8)
            item.addScreen(true)
            item.registration = CGPoint(x: 0.066, y: 0.038)
        }
        lesson = mode
        guided = true
        initial = item
        practiceStart = item
        restart()
    }
    func restart() {
        guard let start = practiceStart else { return }
        undoStack = []
        redoStack = []
        firstPull = nil
        initial = start
        restore(start)
    }
    func nextPair() {
        if firstPull == nil {
            firstPull = work
            undoStack = []
            redoStack = []
            guard var second = initial else { return }
            second.id = UUID()
            restore(second)
        } else {
            move(.compare, checkpoint: false)
        }
    }
    @discardableResult func storeCopy(_ item: Impression) -> Bool {
        var copy = item
        copy.stage = .kept
        copy.id = UUID()
        do {
            try Archive.save(copy)
            click(.slide)
            loadLibrary()
            return true
        } catch {
            issue = error.localizedDescription
            return false
        }
    }
    func endPractice() {
        guard let paused else { return }
        (undoStack, redoStack, guided) = (paused.1, paused.2, paused.3)
        self.paused = nil
        lesson = nil
        initial = nil
        practiceStart = nil
        firstPull = nil
        restore(paused.0)
    }
}

struct ExportFile: Identifiable {
    let url: URL
    var id: URL { url }
}
struct WallImage: Identifiable {
    let image: UIImage
    let id = UUID()
}
