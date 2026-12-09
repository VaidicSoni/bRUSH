import SwiftUI
import PencilKit

/// Fill painted behind the strokes, inside the zoomable canvas content.
enum CanvasBackgroundFill: Equatable {
    case color(UIColor)
    case image(UIImage)
}

/// A PencilKit canvas that pinch-zooms (two fingers) while one finger keeps drawing.
///
/// The canvas is a fixed page the size of the view. Strokes are stored in page
/// coordinates, so zooming in gives finer control and zooming back out shows the
/// whole page from further away. The background lives inside the zoomed content so
/// textures scale together with the drawing.
final class ZoomableCanvasView: PKCanvasView {
    static let maxZoomScale: CGFloat = 5

    private let backgroundView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.isUserInteractionEnabled = false
        return view
    }()

    /// The page in drawing coordinates; unaffected by zoom or scroll (unlike `bounds`).
    var canvasRect: CGRect { CGRect(origin: .zero, size: frame.size) }

    var isZoomedIn: Bool { zoomScale > minimumZoomScale + 0.01 }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        minimumZoomScale = 1
        maximumZoomScale = Self.maxZoomScale
        bouncesZoom = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        insertSubview(backgroundView, at: 0)
    }

    private var currentBackground: CanvasBackgroundFill?

    func setBackground(_ fill: CanvasBackgroundFill) {
        // SwiftUI re-applies this on every update (the timer ticks each second).
        guard fill != currentBackground else { return }
        currentBackground = fill
        switch fill {
        case .color(let color):
            backgroundView.backgroundColor = color
            backgroundView.image = nil
        case .image(let image):
            backgroundView.backgroundColor = .white
            backgroundView.image = image
        }
    }

    func resetZoom(animated: Bool) {
        setZoomScale(minimumZoomScale, animated: animated)
        if !animated { contentOffset = .zero }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Keep the scrollable content exactly one page, scaled by the current zoom.
        let zoomedSize = CGSize(width: frame.width * zoomScale, height: frame.height * zoomScale)
        if contentSize != zoomedSize { contentSize = zoomedSize }
        backgroundView.frame = CGRect(origin: .zero, size: zoomedSize)
        if subviews.first !== backgroundView { sendSubviewToBack(backgroundView) }
    }
}

struct PKCanvas: UIViewRepresentable {
    @Binding var canvasView: ZoomableCanvasView
    var background: CanvasBackgroundFill = .color(.white)
    // This closure will be called whenever the drawing changes.
    let onDrawingChanged: () -> Void
    /// Called when the canvas crosses between its original size and zoomed in.
    var onZoomChanged: (Bool) -> Void = { _ in }

    func makeUIView(context: Context) -> ZoomableCanvasView {
        canvasView.drawingPolicy = .anyInput
        canvasView.isOpaque = false
        // Set the coordinator as the delegate to receive drawing change notifications.
        canvasView.delegate = context.coordinator
        canvasView.setBackground(background)

        // Present a per-instance tool picker (shared(for:) is deprecated in iOS 14)
        let picker = context.coordinator.toolPicker
        picker.setVisible(true, forFirstResponder: canvasView)
        picker.addObserver(canvasView)
        canvasView.becomeFirstResponder()

        return canvasView
    }

    func updateUIView(_ uiView: ZoomableCanvasView, context: Context) {
        context.coordinator.onZoomChanged = onZoomChanged
        uiView.setBackground(background)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onDrawingChanged: onDrawingChanged, onZoomChanged: onZoomChanged)
    }

    // MARK: - Coordinator
    class Coordinator: NSObject, PKCanvasViewDelegate {
        let onDrawingChanged: () -> Void
        var onZoomChanged: (Bool) -> Void
        let toolPicker = PKToolPicker()
        private var wasZoomedIn = false

        init(onDrawingChanged: @escaping () -> Void, onZoomChanged: @escaping (Bool) -> Void) {
            self.onDrawingChanged = onDrawingChanged
            self.onZoomChanged = onZoomChanged
        }

        /// This delegate method is called automatically by PencilKit whenever the user draws or erases.
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            // Notify the parent DrawingView that it needs to update the state of the undo/redo buttons.
            onDrawingChanged()
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            scrollView.setNeedsLayout()
            guard let canvas = scrollView as? ZoomableCanvasView else { return }
            let isZoomedIn = canvas.isZoomedIn
            if isZoomedIn != wasZoomedIn {
                wasZoomedIn = isZoomedIn
                onZoomChanged(isZoomedIn)
            }
        }
    }
}
