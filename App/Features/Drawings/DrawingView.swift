import SwiftUI
import PencilKit
import Combine
import FirebaseFirestore
import FirebaseAuth
import Lottie

struct DrawingView: View {
    var onSave: (Item) -> Void = { _ in }
    let prompt: String
    
    @State private var pkCanvasView = ZoomableCanvasView()
    @State private var streakManager = StreakManager()
    @Environment(\.dismiss) var dismiss
    @Environment(\.displayScale) var displayScale
    
    @State private var showDoneAlert = false
    @State private var showCancelAlert = false
    @State private var showSubmittedPopup = false
    @State private var hasSubmitted = false
    
    @State private var canUndo = false
    @State private var canRedo = false
    @Namespace private var namespace
    
    @State private var selectedTheme: CanvasTheme = .color(.white)
    @State private var customColor: Color = .white
    @State private var isThemePickerPresented = false
    @State private var isPromptPresented = true
    @State private var isCanvasZoomed = false

    // Small countdown shown above the canvas so it's clear the outline is a timer.
    @State private var isTimerBadgeVisible = false
    @State private var timerBadgeHideTask: Task<Void, Never>?
    private static let timerBadgeDisplaySeconds: Double = 7
    
    private let totalTime: Double = 900
    @State private var timeRemaining: Double = 900
    @State private var timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    enum CanvasTheme: Equatable, Identifiable {
        case color(Color)
        case texture(String)

        var id: String {
            switch self {
            case .color(let color): return "color-\(color.hashValue)"
            case .texture(let name): return "texture-\(name)"
            }
        }
        
        func getBackgroundImage(size: CGSize) -> UIImage? {
            switch self {
            case .color(let color):
                let renderer = UIGraphicsImageRenderer(size: size)
                return renderer.image { $0.cgContext.setFillColor(color.toUIColor().cgColor); $0.cgContext.fill(CGRect(origin: .zero, size: size)) }
            case .texture(let name):
                return UIImage(named: name)
            }
        }
    }
    
    private let textureAssets = [ "notebook", "canvas", "Sticky Note", "scroll", "chalkboard", "Classroom", "bathroom", "Wall", "Brick", "Grass", "Underwater" ]
    
    private var isFlashing: Bool {
        guard timeRemaining <= 30 else { return false }
        return Int(timeRemaining) % 2 == 0
    }

    private var timerColor: Color {
        if isFlashing { return .white }

        let threeQuarterPoint = totalTime * 3 / 4
        let halfPoint = totalTime / 2
        let quarterPoint = totalTime / 4

        if timeRemaining > threeQuarterPoint {
            return Color(red: 0.65, green: 0.85, blue: 0.45)
        } else if timeRemaining > halfPoint {
            let phaseDuration = threeQuarterPoint - halfPoint
            let progress = (threeQuarterPoint - timeRemaining) / phaseDuration
            return Color(UIColor.blend(
                color1: UIColor(red: 0.65, green: 0.85, blue: 0.45, alpha: 1.0),
                color2: UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1.0),
                ratio: CGFloat(progress)
            ))
        } else if timeRemaining > quarterPoint {
            let phaseDuration = halfPoint - quarterPoint
            let progress = (halfPoint - timeRemaining) / phaseDuration
            return Color(UIColor.blend(
                color1: UIColor(red: 1.0, green: 0.85, blue: 0.45, alpha: 1.0),
                color2: UIColor(red: 1.0, green: 0.55, blue: 0.3, alpha: 1.0),
                ratio: CGFloat(progress)
            ))
        } else {
            let phaseDuration = quarterPoint
            let progress = (quarterPoint - timeRemaining) / phaseDuration
            return Color(UIColor.blend(
                color1: UIColor(red: 1.0, green: 0.55, blue: 0.3, alpha: 1.0),
                color2: UIColor(red: 0.9, green: 0.2, blue: 0.25, alpha: 1.0),
                ratio: CGFloat(progress)
            ))
        }
    }


    var body: some View {
        ZStack {
            Color(uiColor: .systemGray6)
                .ignoresSafeArea()
                .overlay(
                    VStack(spacing: 0) {
                        Spacer(minLength: 16)
                        
                        ZStack {
                            ProgressBorder(
                                progress: CGFloat(timeRemaining / totalTime),
                                cornerRadius: 40,
                                lineWidth: 6,
                                color: timerColor
                            )
                            .scaleEffect(x: -1, y: 1)
                            .animation(.linear(duration: 1.0), value: timeRemaining)
                            
                            canvasView
                                .padding(6)
                        }
                        .aspectRatio(9/16, contentMode: .fit)
                        
                        Spacer(minLength: 80)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                )
                .onAppear {
                    setupCanvas()
                    hasSubmitted = false
                    revealTimerBadge()
                }
                .onDisappear {
                    timer.upstream.connect().cancel()
                    timerBadgeHideTask?.cancel()
                }
                .onChange(of: isPromptPresented) { _, isPresented in
                    if isPresented { revealTimerBadge() }
                }
                .onChange(of: isCanvasZoomed) { _, isZoomed in
                    if isZoomed { hideTimerBadge() }
                }
                .onChange(of: customColor) { selectedTheme = .color(customColor) }
                .onReceive(timer) { _ in
                    if timeRemaining > 0 {
                        timeRemaining -= 1
                    } else {
                        submitDrawing()
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { showCancelAlert = true }
                            .confirmationDialog(
                                "Cancel Drawing",
                                isPresented: $showCancelAlert,
//                                titleVisibility: .visible
                            ) {
                                Button("Cancel", role: .destructive) {
                                    dismiss()
                                }
                                .keyboardShortcut(.defaultAction)
                            } message: {
                                Text("If you cancel, you won't get another chance to draw today.")
                            }
                    }
                    
                    ToolbarItem(placement: .principal) {
                        timerBadge
                    }
                    .sharedBackgroundVisibility(.hidden)

                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showDoneAlert = true }
                            .confirmationDialog(
                                "Submit Early",
                                isPresented: $showDoneAlert,
//                                titleVisibility: .visible
                            ) {
                                Button("Submit", role: .confirm) {
                                    submitDrawing()
                                }
                                .keyboardShortcut(.defaultAction)
                            } message: {
                                Text("You won't be able to edit this after submitting.")
                            }
                    }
                }
                .disabled(hasSubmitted)
                .toolbar(.hidden, for: .tabBar)
                .navigationBarBackButtonHidden(true)

            if showSubmittedPopup {
                SubmittedAnimationView(isShowing: $showSubmittedPopup)
                    .zIndex(1)
                    .transition(.opacity)
            }
        }
    }

    private var undoRedoControls: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                if canUndo {
                    Button {
                        pkCanvasView.undoManager?.undo()
                        updateUndoRedoState()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive())
                    .glassEffectID("undoButton", in: namespace)
                }

                if canRedo {
                    Button {
                        pkCanvasView.undoManager?.redo()
                        updateUndoRedoState()
                    } label: {
                        Image(systemName: "arrow.uturn.forward")
                    }
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive())
                    .glassEffectID("redoButton", in: namespace)
                }

                if isCanvasZoomed {
                    resetZoomButton(size: 44, font: .title3)
                }
            }
        }
        .animation(.spring(response: 0.8, dampingFraction: 0.8), value: canRedo)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isCanvasZoomed)
    }

    private func resetZoomButton(size: CGFloat, font: Font) -> some View {
        Button {
            pkCanvasView.resetZoom(animated: true)
        } label: {
            Image(systemName: "minus.magnifyingglass")
        }
        .font(font)
        .frame(width: size, height: size)
        .glassEffect(.regular.interactive())
        .glassEffectID("resetZoomButton", in: namespace)
        .accessibilityLabel("Reset canvas zoom")
        .transition(.scale.combined(with: .opacity))
    }

    /// Time left, tinted like the outline so the two read as the same timer.
    private var timerBadge: some View {
        HStack(spacing: 6) {
            Image(systemName: "timer")
                .foregroundStyle(timerColor)
            Text(formattedTimeRemaining)
                .monospacedDigit()
                .contentTransition(.numericText(countsDown: true))
                .animation(.default, value: timeRemaining)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .glassEffect(.regular)
        .opacity(isTimerBadgeVisible ? 1 : 0)
        .scaleEffect(isTimerBadgeVisible ? 1 : 0.9)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Time left: \(formattedTimeRemaining)")
        .accessibilityHidden(!isTimerBadgeVisible)
    }

    private var formattedTimeRemaining: String {
        let seconds = max(0, Int(timeRemaining))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private var canvasView: some View {
        ZStack(alignment: .top) {
            PKCanvas(
                canvasView: $pkCanvasView,
                background: canvasBackgroundFill,
                onDrawingChanged: updateUndoRedoState,
                onZoomChanged: { isCanvasZoomed = $0 }
            )
            
            HStack {
                if UIDevice.current.userInterfaceIdiom == .phone {
                    undoRedoControls
                    
                    Spacer()

                    GlassEffectContainer {
                        HStack(spacing: 12) {
                            Button {
                                isPromptPresented.toggle()
                            } label: {
                                Image(systemName: "lightbulb")
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .glassEffect(.regular.interactive())
                            }
                            .popover(isPresented: $isPromptPresented, arrowEdge: .top) {
                                promptView
                            }
                            
                            Button {
                                isThemePickerPresented = true
                            } label: {
                                Image(systemName: "paintpalette")
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .glassEffect(.regular.interactive())
                            }
                            .sheet(isPresented: $isThemePickerPresented) {
                                themePickerView
                                    .presentationDetents([.fraction(0.8)])
                            }
                            .onChange(of: isThemePickerPresented) { oldValue, newValue in
                                if let picker = (pkCanvasView.delegate as? PKCanvas.Coordinator)?.toolPicker {
                                    picker.setVisible(!newValue, forFirstResponder: pkCanvasView)
                                }
                            }
                        }
                    }
                } else {
                    // iPad Right side: Prompt Button
                    Button {
                        isPromptPresented.toggle()
                    } label: {
                        Image(systemName: "lightbulb")
                            .font(.title)
                            .frame(width: 54, height: 54)
                            .glassEffect(.regular.interactive())
                    }
                    .popover(isPresented: $isPromptPresented, arrowEdge: .top) {
                        promptView
                    }

                    if isCanvasZoomed {
                        resetZoomButton(size: 54, font: .title)
                    }
                    
                    Spacer()
                    
                    // iPad Left side: Theme Button
                    Button {
                        isThemePickerPresented = true
                    } label: {
                        Image(systemName: "paintpalette")
                            .font(.title)
                            .frame(width: 54, height: 54)
                            .glassEffect(.regular.interactive())
                    }
                    .sheet(isPresented: $isThemePickerPresented) {
                        themePickerView
                    }
                }
            }
            .foregroundColor(.accentColor)
            .padding(.top, 16)
            .padding(.horizontal, 16)
        }
        .cornerRadius(34)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isCanvasZoomed)
        .onTapGesture {
            if isPromptPresented {
                isPromptPresented = false
            }
        }
    }
    
    // MARK: - Subviews

    private var themePickerView: some View {
        NavigationView {
            Form {
                Section(header: Text("Color").foregroundColor(.primary)) {
                    ColorPicker("Custom Color", selection: $customColor, supportsOpacity: false)
                }
                
                Section(header: Text("Image").foregroundColor(.primary)) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))]) {
                        ForEach(textureAssets, id: \.self) { assetName in
                            Button {
                                selectedTheme = .texture(assetName)
                                isThemePickerPresented = false
                            } label: {
                                VStack {
                                    Image(assetName: assetName)
                                        .resizable().scaledToFill()
                                        .frame(width: 60, height: 60)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(Color.gray, lineWidth: 1))
                                    Text(assetName.displayName)
                                        .font(.caption)
                                        .foregroundColor(.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Custom Backgrounds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { isThemePickerPresented = false }
                }
            }
        }
    }
    
    @ViewBuilder
    private var promptView: some View {
        let content = Text(prompt)
            .font(.title)
            .fontWeight(.bold)
            .lineSpacing(15)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 25)
            .padding(.horizontal, 40)
            .foregroundStyle(
                LinearGradient(
                    colors: [
                        Color(red: 1.0, green: 0.35, blue: 0.2),
                        Color(red: 1.0, green: 0.25, blue: 0.25),
                        Color(red: 0.95, green: 0.4, blue: 0.15)
                    ],
                    startPoint: .bottomTrailing,
                    endPoint: .topLeading
                )
            )
        
        if UIDevice.current.userInterfaceIdiom == .pad {
            content
                .frame(width: 500)
                .presentationCompactAdaptation(.popover)
        } else {
            content
                .frame(width: 450)
                .presentationCompactAdaptation(.popover)
        }
    }
    
    /// Drawn inside the zoomable canvas so textures scale with the strokes.
    private var canvasBackgroundFill: CanvasBackgroundFill {
        switch selectedTheme {
        case .color(let color):
            return .color(color.toUIColor())
        case .texture(let name):
            guard let image = UIImage(named: name) else { return .color(.white) }
            return .image(image)
        }
    }

    // MARK: - Timer badge

    /// Shows the countdown for a few seconds, then fades it out. Never shown while zoomed.
    private func revealTimerBadge() {
        guard !isCanvasZoomed, !hasSubmitted else { return }
        timerBadgeHideTask?.cancel()
        withAnimation(.easeOut(duration: 0.35)) { isTimerBadgeVisible = true }
        timerBadgeHideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.timerBadgeDisplaySeconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 1.2)) { isTimerBadgeVisible = false }
        }
    }

    private func hideTimerBadge() {
        timerBadgeHideTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { isTimerBadgeVisible = false }
    }
    
    // MARK: - Functions
    
    private func setupCanvas() {
        pkCanvasView.isOpaque = false
        pkCanvasView.backgroundColor = .clear
        updateUndoRedoState()
    }
    
    private func updateUndoRedoState() {
        withAnimation(.spring()) {
            canUndo = pkCanvasView.undoManager?.canUndo ?? false
            canRedo = pkCanvasView.undoManager?.canRedo ?? false
        }
    }
    
    private func submitDrawing() {
        guard !hasSubmitted else { return }
        hasSubmitted = true
        timer.upstream.connect().cancel()
        hideTimerBadge()
        pkCanvasView.resetZoom(animated: false)

        saveDrawingLocallyAndUpload()

        streakManager.markCompletedToday()
        NotificationManager.shared.markTodayCompleted()

        withAnimation(.spring()) {
            showSubmittedPopup = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            dismiss()
        }
    }

    private func saveDrawingLocallyAndUpload() {
        let image = createCompositeImage()

        guard let data = image.jpegData(compressionQuality: 0.8) else {
            hasSubmitted = false
            return
        }
        let filename = UUID().uuidString + ".jpg"

        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            hasSubmitted = false
            return
        }
        let fileURL = documentsDirectory.appendingPathComponent(filename)

        do {
            try data.write(to: fileURL, options: .atomic)

            let newItem = Item(
                imageFileName: filename,
                prompt: self.prompt,
                date: Date(),
                image: image
            )

            onSave(newItem)

        } catch {
            hasSubmitted = false
            return
        }

        DrawingUploader.shared.uploadDrawing(image: image) { result in
                switch result {
                case .success:
                    break
                case .failure(let error):
                    print("❌ Upload failed: \(error.localizedDescription)")
                }
            }
    }
    
    private func createCompositeImage() -> UIImage {
        // The page rect in drawing coordinates; `bounds` shifts with zoom and scroll.
        let canvasBounds = pkCanvasView.canvasRect
        let renderer = UIGraphicsImageRenderer(size: canvasBounds.size)
        
        return renderer.image { context in
            switch selectedTheme {
            case .color(let color):
                color.toUIColor().setFill()
                context.fill(canvasBounds)
                
            case .texture(let name):
                guard let textureImage = UIImage(named: name) else {
                    UIColor.white.setFill()
                    context.fill(canvasBounds)
                    break
                }
                
                let canvasAspect = canvasBounds.width / canvasBounds.height
                let imageAspect = textureImage.size.width / textureImage.size.height
                
                var drawRect: CGRect
                if canvasAspect > imageAspect {
                    let scaledHeight = canvasBounds.width / imageAspect
                    drawRect = CGRect(x: 0, y: (canvasBounds.height - scaledHeight) / 2.0, width: canvasBounds.width, height: scaledHeight)
                } else {
                    let scaledWidth = canvasBounds.height * imageAspect
                    drawRect = CGRect(x: (canvasBounds.width - scaledWidth) / 2.0, y: 0, width: scaledWidth, height: canvasBounds.height)
                }
                textureImage.draw(in: drawRect)
            }
            
            let drawingImage = pkCanvasView.drawing.image(from: canvasBounds, scale: displayScale)
            drawingImage.draw(in: canvasBounds)
        }
    }
}

struct ProgressBorder: View {
    var progress: CGFloat
    var cornerRadius: CGFloat
    var lineWidth: CGFloat
    var color: Color
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .inset(by: lineWidth / 2)
                .stroke(color.opacity(0.2), lineWidth: lineWidth)
            
            RoundedRectangle(cornerRadius: cornerRadius)
                .inset(by: lineWidth / 2)
                .trim(from: 0, to: progress)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                )
        }
    }
}

extension Image {
    init(assetName: String) {
        if UIImage(named: assetName) != nil {
            self.init(assetName)
        } else if UIImage(named: assetName.lowercased()) != nil {
            self.init(assetName.lowercased())
        } else {
            self.init(systemName: "exclamationmark.triangle")
        }
    }
}

extension Color {
    func toUIColor() -> UIColor { UIColor(self) }
}

extension String {
    var displayName: String {
        self.capitalized
    }
}

extension UIColor {
    static func blend(color1: UIColor, color2: UIColor, ratio: CGFloat) -> UIColor {
        let clampedRatio = max(0, min(1, ratio))
        
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        color1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        color2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        
        let newRed = r1 * (1 - clampedRatio) + r2 * clampedRatio
        let newGreen = g1 * (1 - clampedRatio) + g2 * clampedRatio
        let newBlue = b1 * (1 - clampedRatio) + b2 * clampedRatio
        
        return UIColor(red: newRed, green: newGreen, blue: newBlue, alpha: 1.0)
    }
}
