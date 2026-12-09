import Testing
import UIKit
import PencilKit
@testable import brush

@MainActor
struct ZoomableCanvasViewTests {
    private func makeCanvas() -> (ZoomableCanvasView, UIWindow) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 800))
        let canvas = ZoomableCanvasView(frame: CGRect(x: 0, y: 0, width: 360, height: 640))
        window.addSubview(canvas)
        window.makeKeyAndVisible()
        canvas.layoutIfNeeded()
        return (canvas, window)
    }

    @Test func startsAtOriginalSizeWithOnePageOfContent() {
        let (canvas, _) = makeCanvas()
        #expect(canvas.zoomScale == 1)
        #expect(!canvas.isZoomedIn)
        #expect(canvas.contentSize == CGSize(width: 360, height: 640))
        #expect(canvas.maximumZoomScale == ZoomableCanvasView.maxZoomScale)
    }

    @Test func zoomScalesContentAndBackgroundTogether() throws {
        let (canvas, _) = makeCanvas()
        canvas.setZoomScale(2.5, animated: false)
        canvas.layoutIfNeeded()
        #expect(canvas.isZoomedIn)
        #expect(canvas.contentSize == CGSize(width: 900, height: 1600))

        let background = try #require(canvas.subviews.first as? UIImageView)
        #expect(background.frame == CGRect(x: 0, y: 0, width: 900, height: 1600))
    }

    @Test func exportRectIgnoresZoomAndScroll() {
        let (canvas, _) = makeCanvas()
        canvas.setZoomScale(3, animated: false)
        canvas.layoutIfNeeded()
        canvas.contentOffset = CGPoint(x: 400, y: 700)
        #expect(canvas.bounds.origin != .zero)          // what the old export used
        #expect(canvas.canvasRect == CGRect(x: 0, y: 0, width: 360, height: 640))
    }

    @Test func resetZoomReturnsToOriginalPage() {
        let (canvas, _) = makeCanvas()
        canvas.setZoomScale(4, animated: false)
        canvas.contentOffset = CGPoint(x: 200, y: 300)
        canvas.resetZoom(animated: false)
        canvas.layoutIfNeeded()
        #expect(canvas.zoomScale == 1)
        #expect(canvas.contentOffset == .zero)
        #expect(canvas.contentSize == CGSize(width: 360, height: 640))
    }

    @Test func zoomChangesAreReportedOnlyWhenCrossingOriginalSize() {
        let (canvas, _) = makeCanvas()
        var reports: [Bool] = []
        let coordinator = PKCanvas.Coordinator(onDrawingChanged: {}, onZoomChanged: { reports.append($0) })
        canvas.delegate = coordinator
        canvas.setZoomScale(2, animated: false)
        canvas.setZoomScale(3, animated: false)
        canvas.setZoomScale(1, animated: false)
        #expect(reports == [true, false])
        _ = coordinator
    }
}
