import MetalKit
import SwiftUI

// The print model owns pigment mass. This second, higher-frequency field
// models the free surface, capillary relaxation and water motion over it.
struct WetSurface: UIViewRepresentable {
    let studio: Studio
    struct Input {
        var paint = SIMD4<Float>(0, 0, 0, 0)
        var contact = SIMD4<Float>(0, 0, 0, 0)
        var motion = SIMD4<Float>(0, 0, 0, 0)
        var history = SIMD4<Float>(0, 0, 0, 0)
    }

    static func warmup() async {
        _ = await Task.detached(priority: .userInitiated) { Resources.shared != nil }.value
    }

    func makeUIView(context: Context) -> MTKView {
        let layer = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        layer.backgroundColor = .clear
        layer.isOpaque = false
        layer.layer.isOpaque = false
        layer.clearColor = MTLClearColorMake(0, 0, 0, 0)
        layer.isUserInteractionEnabled = false
        layer.preferredFramesPerSecond = 60
        layer.delegate = context.coordinator
        return layer
    }
    func makeCoordinator() -> Renderer { Renderer() }
    func updateUIView(_ uiView: MTKView, context: Context) {
        let s = studio
        let item = studio.work
        let stroke = item.stage == .coat
        let rinse = item.stage == .wash
        let bead = item.stage == .bead
        let direction: Float = item.stage == .flood || stroke ? -1 : 1
        let rgb = stroke ? UInt32(0x188F8D) : item.ink.rgb
        let at = rinse ? s.spray : bead ? s.knife : stroke ? item.coater : CGPoint(x: 0.5, y: item.blade)
        let mode: Float = rinse ? 1 : bead ? 2 : stroke ? 3 : 4
        let renderer = context.coordinator
        let previous = renderer.input
        let amount = stroke ? max(0.14, 1 - item.press.coating * 0.8) : item.press.bead
        renderer.input.paint = SIMD4(
            Float(rgb >> 16) / 255, Float((rgb >> 8) & 255) / 255, Float(rgb & 255) / 255, Float(amount))
        renderer.input.contact = SIMD4(Float(at?.x ?? 0.5), Float(at?.y ?? 0.5), mode, direction)
        renderer.input.motion.z = rinse || bead ? (at == nil ? 0 : 1) : Float(s.flex)
        // These columns belong to the document, so undo, lift and a resumed
        // session all reproduce the same ridges without a second gesture model.
        if !rinse { renderer.profile = stroke ? item.press.emulsionFront : item.press.inkProfile }
        if rinse, let at {
            let source = NozzlePose(at, lefty: s.lefty).mouth
            renderer.input.motion.w = Float(source.x)
            renderer.input.history.w = Float(source.y)
        }
        renderer.reduced = s.reduced
        if renderer.mask !== studio.mesh || previous.contact.z != mode {
            renderer.mask = studio.mesh
            renderer.setField(stroke ? item.press.coated : rinse ? item.press.opening : item.press.surface)
        }
        if previous.contact.z != mode { renderer.reset = true }
        renderer.endTime = CACurrentMediaTime() + (rinse ? 0.85 : 0.53)
        uiView.isPaused = false
    }

    nonisolated final class Resources: @unchecked Sendable {
        static let shared = try? Resources()
        let solve: MTLComputePipelineState
        let liquid, spray: MTLRenderPipelineState
        let device: MTLDevice
        let queue: MTLCommandQueue
        init() throws {
            guard let gpu = MTLCreateSystemDefaultDevice(), let q = gpu.makeCommandQueue() else {
                throw CocoaError(.featureUnsupported)
            }
            device = gpu
            queue = q
            let library = try gpu.makeLibrary(source: WetShader.source, options: nil)
            guard let step = library.makeFunction(name: "advance") else { throw CocoaError(.featureUnsupported) }
            solve = try gpu.makeComputePipelineState(function: step)
            func pipeline(_ vertex: String, _ fragment: String) throws -> MTLRenderPipelineState {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = library.makeFunction(name: vertex)
                d.fragmentFunction = library.makeFunction(name: fragment)
                let color = d.colorAttachments[0]!
                color.pixelFormat = .bgra8Unorm
                color.isBlendingEnabled = true
                color.sourceRGBBlendFactor = .one
                color.sourceAlphaBlendFactor = .one
                color.destinationRGBBlendFactor = .oneMinusSourceAlpha
                color.destinationAlphaBlendFactor = .oneMinusSourceAlpha
                return try gpu.makeRenderPipelineState(descriptor: d)
            }
            liquid = try pipeline("sheet", "shadeFluid")
            spray = try pipeline("jet", "droplet")
        }
        func field(_ format: MTLPixelFormat) -> MTLTexture? {
            let desc = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: format, width: Press.columns, height: Press.rows, mipmapped: false)
            desc.usage = [.shaderRead, .shaderWrite]
            return device.makeTexture(descriptor: desc)
        }
    }
    @MainActor final class Renderer: NSObject, MTKViewDelegate {
        private let resources = Resources.shared
        private var front = Resources.shared?.field(.rgba16Float)
        private var back = Resources.shared?.field(.rgba16Float)
        private var material: MTLTexture?
        var mask: CGImage?
        var input = Input()
        var profile = [Float](repeating: 0, count: Press.columns)
        var reset = true
        var reduced = false
        var endTime = 0.0
        private var time = CACurrentMediaTime()
        private var last = Input()
        func setField(_ source: Press.Field) {
            // Command buffers retain their own immutable material snapshots.
            guard let field = resources?.field(.r8Unorm) else { return }
            source.read { pixels in
                field.replace(
                    region: MTLRegionMake2D(0, 0, Press.columns, Press.rows), mipmapLevel: 0,
                    withBytes: pixels.baseAddress!, bytesPerRow: Press.columns)
            }
            material = field
        }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard let r = resources, let a = front, let b = back, let material,
                let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable,
                let cmd = r.queue.makeCommandBuffer(), let compute = cmd.makeComputeCommandEncoder()
            else {
                view.isPaused = true
                return
            }
            let now = CACurrentMediaTime()
            var u = input
            u.motion.x = reduced ? 1 : Float(now.truncatingRemainder(dividingBy: 512))
            u.motion.y = Float(min(2, max(0.3, (now - time) * 60)))
            let rinsing = u.contact.z == 1
            let beganJet = rinsing && last.motion.z == 0
            let drained = rinsing && u.motion.z == 0 && now >= endTime
            u.history.x = reset || beganJet ? u.contact.x : last.contact.x
            u.history.y = reset || beganJet ? u.contact.y : last.contact.y
            u.history.z = reset || drained ? 1 : 0
            let count = MemoryLayout<Input>.stride
            compute.setComputePipelineState(r.solve)
            compute.setTexture(a, index: 0)
            compute.setTexture(b, index: 1)
            compute.setTexture(material, index: 2)
            compute.setBytes(&u, length: count, index: 0)
            profile.withUnsafeBytes {
                compute.setBytes($0.baseAddress!, length: $0.count, index: 1)
            }
            compute.dispatchThreads(
                MTLSize(width: a.width, height: a.height, depth: 1),
                threadsPerThreadgroup: MTLSize(width: 16, height: 8, depth: 1))
            compute.endEncoding()
            guard let render = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }
            render.setRenderPipelineState(r.liquid)
            render.setFragmentTexture(b, index: 0)
            render.setFragmentBytes(&u, length: count, index: 0)
            render.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            if u.contact.z == 1 && u.motion.z > 0 {
                render.setRenderPipelineState(r.spray)
                render.setVertexBytes(&u, length: count, index: 0)
                render.drawPrimitives(type: .point, vertexStart: 0, vertexCount: 620)
            }
            render.endEncoding()
            cmd.present(drawable)
            cmd.commit()
            front = b
            back = a
            reset = false
            last = u
            time = now
            if now > endTime && !(u.contact.z == 1 && u.motion.z > 0 && !reduced) { view.isPaused = true }
        }
    }
}
