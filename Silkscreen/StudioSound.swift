import AVFoundation
import Foundation
import Synchronization

/// Short physical cues. No audio assets, recording, or microphone permission.
@MainActor final class StudioSound {
    nonisolated enum Effect: Int, Sendable {
        case click = 1
        case hum, latch, slide, ink, fabric, metal, rubber, water
    }

    /// Coater speed in screen heights per second. A soft knee keeps subtle
    /// movements audible without flattening a fast upward pull at maximum pitch.
    nonisolated enum Scrape {
        static func drive(_ velocity: CGFloat) -> Float {
            guard velocity.isFinite, velocity > 0.008 else { return 0 }
            return Float(velocity / (velocity + 1.12)).squareRoot()
        }

        static func pitch(_ speed: Float) -> Float { 215 + 1480 * speed * speed }
        static func gain(_ speed: Float) -> Float { 0.06 + 1.03 * speed * speed }
    }

    private let output = StudioOutput()

    func play(_ effect: Effect) { output.send(.impact(effect)) }

    func scrub(_ effect: Effect, speed: CGFloat) {
        guard speed.isFinite, speed > 0.008 else {
            release()
            return
        }
        let intensity = effect == .metal ? Scrape.drive(speed) : Float(sqrt(min(1, speed / 5)))
        output.send(.drag(effect, Int(intensity * 1000)))
    }

    func release() { output.send(.lift) }
    func stop() { output.send(.stop) }
}

/// The serial queue owns the graph, including all session and route operations.
/// Audio setup never runs on the drawing thread. Missing output leaves the studio quiet.
private nonisolated final class StudioOutput: @unchecked Sendable {
    enum Command: Sendable {
        case impact(StudioSound.Effect)
        case drag(StudioSound.Effect, Int)
        case lift, stop
    }
    private let queue = DispatchQueue(label: "Silkscreen.Audio", qos: .userInitiated)
    private var engine: AVAudioEngine?
    private var source: MaterialVoice?
    private var activeUntil = DispatchTime.now()
    private var watching = false

    func send(_ command: Command) {
        queue.async { [self] in
            switch command {
            case .stop:
                engine?.stop()
                engine = nil
                source = nil
                return
            case .lift:
                source?.motion.store(-1, ordering: .relaxed)
                return
            case .impact(let effect):
                activate()?.impact.store(effect.rawValue, ordering: .relaxed)
            case .drag(let effect, let intensity):
                activate()?.motion.store(effect.rawValue * 1024 + intensity, ordering: .relaxed)
            }
            activeUntil = .now() + 3
            if !watching { watchIdle() }
        }
    }

    private func watchIdle() {
        watching = true
        queue.asyncAfter(deadline: activeUntil) { [weak self] in
            guard let self else { return }
            if DispatchTime.now() < self.activeUntil {
                self.watchIdle()
            } else {
                self.watching = false
                self.engine?.pause()
            }
        }
    }

    private func activate() -> MaterialVoice? {
        if engine?.isRunning == true { return source }
        do {
            let session = AVAudioSession.sharedInstance()
            // Keep workshop sounds independent of the ringer and mix with existing audio.
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            guard !session.currentRoute.outputs.isEmpty, session.sampleRate > 0 else { return nil }
            let graph = AVAudioEngine()
            let hardware = graph.outputNode.outputFormat(forBus: 0)
            guard hardware.sampleRate > 0, hardware.channelCount > 0,
                let mono = AVAudioFormat(standardFormatWithSampleRate: hardware.sampleRate, channels: 1)
            else { return nil }
            let voice = MaterialVoice(rate: hardware.sampleRate)
            let node = AVAudioSourceNode(format: mono) { _, _, frames, list in
                guard let samples = list.pointee.mBuffers.mData?.assumingMemoryBound(to: Float.self) else {
                    return noErr
                }
                voice.render(samples, count: Int(frames))
                return noErr
            }
            graph.attach(node)
            graph.connect(node, to: graph.mainMixerNode, format: mono)
            try graph.start()
            engine = graph
            source = voice
            return voice
        } catch {
            return nil
        }
    }
}

/// Only the two atomic mailboxes cross threads. All filter, envelope and oscillator state
/// below belongs to the one render callback. It allocates no buffers and takes no locks.
private nonisolated final class MaterialVoice: @unchecked Sendable {
    typealias Effect = StudioSound.Effect
    let impact = Atomic<Int>(0)
    let motion = Atomic<Int>(0)
    private let dt: Float
    private var seed: UInt32 = 67291
    private var event = Effect.click
    private var age: Float = 2
    private var material = Effect.fabric
    private var contact: Float = 0
    private var target: Float = 0
    private var speed: Float = 0
    private var amplitude: Float = 0
    private var phase: Float = 0
    private var low: Float = 0
    private var mid: Float = 0
    private var high: Float = 0

    init(rate: Double) { dt = 1 / Float(rate) }

    func render(_ buffer: UnsafeMutablePointer<Float>, count: Int) {
        if let cue = Effect(rawValue: impact.exchange(0, ordering: .relaxed)) {
            event = cue
            age = 0
        }
        let packet = motion.exchange(0, ordering: .relaxed)
        if packet < 0 {
            contact = 0
        } else if let cue = Effect(rawValue: packet / 1024) {
            target = Float(packet % 1024) / 1000
            if cue != material || amplitude < 0.0001 { speed = target }
            material = cue
            // A stationary finger can stay on the blade without an endless scrape.
            contact = 0.078
        }
        if age > 1.32 && contact <= 0 && amplitude < 0.0001 {
            buffer.update(repeating: 0, count: count)
            return
        }
        for i in 0..<count {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Float(seed >> 8) / 8_388_608 - 1
            low += 0.026 * (noise - low)
            mid += 0.164 * (noise - mid)
            high += 0.52 * (noise - high)
            var sound: Float = 0
            if age < 1.32 { sound = transient(age, noise) }
            if contact > 0 || amplitude >= 0.0001 {
                speed += (target - speed) * dt * 55
                amplitude += ((contact > 0 ? 1 : 0) - amplitude) * dt * 155
                contact -= dt
                let gain = material == .metal ? StudioSound.Scrape.gain(speed) : 0.23 + speed * 0.77
                sound += friction(noise) * amplitude * gain
            }
            age += dt
            buffer[i] = min(0.72, max(-0.72, sound))
        }
    }

    private func transient(_ t: Float, _ noise: Float) -> Float {
        let turn = 2 * Float.pi * t
        let attack = min(1, t * 1400)
        switch event {
        case .click:
            guard t < 0.08 else { return 0 }
            let wood = 0.19 * sin(706 * turn) + 0.07 * sin(1903 * turn)
            return attack * exp(-115 * t) * (wood + 0.13 * noise)
        case .hum:
            let switchOn = t < 0.06 ? exp(-142 * t) * 0.18 * mid : 0
            let envelope = min(1, t * 16, (1.32 - t) * 16)
            let motor = 0.041 * sin(106 * turn) + 0.016 * sin(212 * turn + 0.09 * sin(8 * turn))
            return switchOn + envelope * (motor + 0.013 * low)
        case .latch:
            guard t < 0.24 else { return 0 }
            let catchPlate = exp(-56 * t) * (0.19 * sin(390 * turn) + 0.27 * high)
            let d = max(0, t - 0.036)
            let lock = exp(-46 * d) * min(1, 1100 * d) * (0.14 * sin(1295 * turn) + 0.3 * mid)
            return catchPlate * attack + lock
        case .slide:
            guard t < 0.39 else { return 0 }
            let paper = sin(Float.pi * t / 0.39) * (0.12 * mid + 0.056 * (high - mid))
            let stop = max(0, t - 0.31)
            return paper + 0.085 * min(1, 980 * stop) * sin(318 * turn) * exp(-76 * stop)
        case .ink:
            guard t < 0.32 else { return 0 }
            let body = exp(-19 * t) * (0.35 * low + 0.09 * sin((243 - 490 * t) * turn))
            let drop = max(0, t - 0.119)
            let bubble = exp(-46 * drop) * 0.058 * sin(2 * Float.pi * drop * (329 + 1430 * drop))
            return attack * body + bubble
        default: return 0
        }
    }

    private func friction(_ noise: Float) -> Float {
        let hz: Float
        switch material {
        case .rubber: hz = 126 + 91 * speed
        case .metal: hz = StudioSound.Scrape.pitch(speed)
        case .water: hz = 940 + 360 * speed
        default: hz = 76 + 127 * speed
        }
        phase += 2 * .pi * hz * dt * (1 + 0.41 * low)
        if phase > 2 * .pi { phase -= 2 * .pi }
        let tone = sin(phase)
        switch material {
        case .rubber:
            return 0.32 * low + 0.12 * mid + (0.023 + 0.067 * low) * tone + 0.015 * sin(phase * 3)
        case .metal:
            // Stick-slip at the trough lip excites a brighter rasp as it
            // accelerates. Keep phase continuous across touch samples.
            let roughness = 0.17 * mid + (0.035 + 0.16 * speed) * (high - mid)
            let lip = tone * (0.054 + 0.16 * low) + sin(phase * 2) * (0.013 + 0.026 * mid)
            return roughness + lip
        case .water:
            return 0.19 * mid + 0.09 * (noise - high) + (0.05 * low * tone)
        default:
            return (0.155 * mid + 0.092 * (high - mid)) * (0.81 + 0.19 * tone)
        }
    }
}
