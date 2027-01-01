import SwiftUI
import UIKit
import XCTest

@testable import Silkscreen

private struct LayoutBench: View {
    let studio: Studio
    var type: DynamicTypeSize = .large
    @Namespace private var space

    var body: some View {
        Bench(studio: studio, space: space)
            .background(.white)
            .fontDesign(.rounded)
            .tint(.studioRed)
            .foregroundStyle(Color.graphite)
            .environment(\.dynamicTypeSize, type)
    }
}

final class LayoutTests: XCTestCase {
    /// These sizes describe the usable area inside an iPad window. Resize the
    /// same hosted bench so that a layout change cannot silently reset the work.
    @MainActor
    func testBenchAtWindowSizes() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        window.rootViewController = container
        window.overrideUserInterfaceStyle = .light
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }

        let studio = Studio()
        studio.work = Impression.ready()
        studio.work.readyToPull()
        studio.work.pull(to: 0.39, pressure: 0.72)
        studio.refresh()
        let originalID = studio.work.id
        let deposit = try XCTUnwrap(studio.work.press.layers.first?.deposit)
        let host = UIHostingController(rootView: LayoutBench(studio: studio))
        host.safeAreaRegions = []
        container.addChild(host)
        container.view.addSubview(host.view)
        host.didMove(toParent: container)

        @MainActor
        func capture(_ name: String, width: CGFloat, height: CGFloat) async throws {
            let size = CGSize(width: width, height: height)
            host.view.frame = CGRect(
                x: (container.view.bounds.midX - width / 2).rounded(),
                y: (container.view.bounds.midY - height / 2).rounded(),
                width: width, height: height)
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(580))
            let bounds = CGRect(origin: .zero, size: size)
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                host.view.drawHierarchy(in: bounds, afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)

            let opening = studio.screenRect
            XCTAssertGreaterThan(opening.width, 0, name)
            XCTAssertTrue(bounds.contains(opening), name)
            XCTAssertEqual(opening.width, opening.height * 0.8, accuracy: 1, name)
            XCTAssertEqual(studio.work.id, originalID, name)
            XCTAssertEqual(studio.work.blade, 0.39, accuracy: 0.0001, name)
            XCTAssertTrue(studio.work.press.layers.first?.deposit == deposit, name)
        }

        try await capture("Landscape partial pull", width: 728, height: 568)
        try await capture("Portrait same pull", width: 568, height: 728)
        XCTAssertEqual(studio.stage, .pull)
        try await capture("Narrow pull", width: 340, height: 660)

        studio.work.lifted = 1
        studio.work.stage = .reveal
        studio.refresh()
        try await capture("Narrow reveal actions", width: 340, height: 660)
        host.rootView = LayoutBench(studio: studio, type: .accessibility2)
        try await capture("Large type reveal", width: 568, height: 728)
    }

    @MainActor
    func testDrawingAtHighZoom() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        let studio = Studio()
        studio.choose(.blank)
        let sample = try XCTUnwrap(UIImage(cgImage: Impression.sample().printImage(height: 900)).pngData())
        studio.setReference(try FilmReference(sample))
        studio.viewport = FilmViewport(scale: 2, pan: .init(x: 0.18, y: 0.17))
        studio.penWidth = 0.034
        let host = UIHostingController(rootView: LayoutBench(studio: studio))
        let parent = UIViewController()
        window.rootViewController = parent
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        parent.addChild(host)
        parent.view.addSubview(host.view)
        host.didMove(toParent: parent)
        host.safeAreaRegions = []
        func capture(_ name: String, _ size: CGSize) async throws {
            host.view.frame = CGRect(origin: .zero, size: size)
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(450))
            let image = UIGraphicsImageRenderer(size: size).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            XCTAssertTrue(host.view.bounds.contains(studio.screenRect))
        }
        studio.previewNib = true
        try await capture("Width preview on reference", .init(width: 728, height: 568))
        studio.previewNib = false
        studio.begin(.init(x: 0.26, y: 0.42), force: nil)
        studio.drag(.init(x: 0.54, y: 0.42), force: nil)
        studio.end(.init(x: 0.54, y: 0.42))
        studio.tool = .eraser
        studio.begin(.init(x: 0.4, y: 0.36), force: nil)
        studio.drag(.init(x: 0.4, y: 0.46), force: nil)
        try await capture("Active eraser on reference", .init(width: 568, height: 728))
        studio.end(.init(x: 0.4, y: 0.46))
        try await capture("Narrow reference", .init(width: 340, height: 660))
        studio.editReference()
        try await capture("Narrow image tools", .init(width: 340, height: 660))
        studio.finishReference(remove: true)
        try await capture("Return to drawing", .init(width: 340, height: 660))
        XCTAssertNil(studio.work.reference)
        XCTAssertFalse(studio.editingReference)
        XCTAssertEqual(studio.instruction, "Draw in black where you want ink to pass through.")
        XCTAssertTrue(studio.hasInk)
    }
}
