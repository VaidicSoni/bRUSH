import SwiftUI

struct ShareCardPreviewView: View {
    @Binding var backgroundColor: Color
    @Binding var cardColor: Color
    @Binding var cardText: String
    @Binding var textColor: Color
    
    var userProfile: UserProfile?
    
    // Toggle to hide buttons in the Edit View mini-preview
    var showActions: Bool = true
    
    // Track current page for custom dots
    @Binding var currentPage: Int
    
    // Share sheet state
    @State private var isSharing = false
    @State private var cardImage: UIImage? = nil
    
    // Template 5 - Custom drawing state
    @State private var selectedDrawing: Item? = nil
    @State private var showDrawingPicker = false
    @State private var showTemplate5Edit = false
    @State private var showUsername = true
    @State private var showPrompt = true
    
    @ObservedObject var videoExporter = ShareCardVideoExporter.shared
    @State private var showShareMenu = false
    @State private var shareItems: [Any] = []
    
    @EnvironmentObject var dataModel: DataModel
    
    @Namespace private var namespace
    
    /// Width / height of the Showcase card; matches the canvas and the export.
    static let showcaseAspectRatio: CGFloat = 9.0 / 16.0

    private var canEditTemplateFive: Bool {
        currentPage == 4
    }
    
    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let width = geometry.size.width
            
            let cardHeightFactor: CGFloat = 0.7
            let cardHeight = height * cardHeightFactor
            let cardWidth = cardHeight * (2/3)
            
            let horizontalPadding = max(30, (width - cardWidth) / 2)
            let verticalPadding: CGFloat = 24
            
            let customizationBinding = Binding<CardCustomization>(
                get: {
                    CardCustomization(
                        backgroundColor: backgroundColor,
                        cardColor: cardColor,
                        cardText: cardText,
                        textColor: textColor,
                        cardIcon: .user
                    )
                },
                set: { _ in }
            )
            
            VStack(spacing: 20) {
                
                // MARK: - Layer 1: ScrollView
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        CardTemplateOneView(customization: customizationBinding, userProfile: userProfile)
                            .frame(height: cardHeight)
                            .padding(.horizontal, horizontalPadding)
                            .padding(.vertical, verticalPadding)
                            .containerRelativeFrame(.horizontal)
                            .id(0)
                            .scrollTransition { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.8)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                        
                        CardTemplateTwoView(customization: customizationBinding, userProfile: userProfile)
                            .frame(height: cardHeight)
                            .padding(.horizontal, horizontalPadding)
                            .padding(.vertical, verticalPadding)
                            .containerRelativeFrame(.horizontal)
                            .id(1)
                            .scrollTransition { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.8)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                        
                        CardTemplateThreeView(customization: customizationBinding, userProfile: userProfile)
                            .frame(height: cardHeight)
                            .padding(.horizontal, horizontalPadding)
                            .padding(.vertical, verticalPadding)
                            .containerRelativeFrame(.horizontal)
                            .id(2)
                            .scrollTransition { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.8)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                        
                        CardTemplateFourView(customization: customizationBinding, userProfile: userProfile)
                            .frame(height: cardHeight)
                            .padding(.horizontal, horizontalPadding)
                            .padding(.vertical, verticalPadding)
                            .containerRelativeFrame(.horizontal)
                            .id(3)
                            .scrollTransition { content, phase in
                                content
                                    .opacity(phase.isIdentity ? 1 : 0.8)
                                    .scaleEffect(phase.isIdentity ? 1 : 0.9)
                            }
                        
                        CardTemplateFiveView(
                            customization: customizationBinding,
                            selectedDrawing: $selectedDrawing,
                            showUsername: showUsername,
                            showPrompt: showPrompt,
                            userProfile: userProfile,
                            onTapAddDrawing: {
                                showDrawingPicker = true
                            }
                        )
                        // Drawings are 9:16, and the image/video export renders this card
                        // at 9:16 too. Previewing it at the other cards' 2:3 left blurred
                        // filler bars on both sides that the export didn't have.
                        .frame(width: cardHeight * Self.showcaseAspectRatio, height: cardHeight)
                        .padding(.horizontal, horizontalPadding)
                        .padding(.vertical, verticalPadding)
                        .containerRelativeFrame(.horizontal)
                        .id(4)
                        .scrollTransition { content, phase in
                            content
                                .opacity(phase.isIdentity ? 1 : 0.7)
                                .scaleEffect(phase.isIdentity ? 1 : 0.9)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: Binding<Int?>(
                    get: { currentPage },
                    set: { if let val = $0 { currentPage = val } }
                ))
                
                if showActions {
                    VStack(spacing: 0) {
                        
                        HStack(spacing: 8) {
                            ForEach(0..<5) { index in
                                Capsule()
                                    .fill(Color.white.opacity(currentPage == index ? 1.0 : 0.4))
                                    .frame(
                                        width: currentPage == index ? 24 : 8,
                                        height: 8
                                    )
                                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentPage)
                            }
                        }
                        .padding(.bottom, UIDevice.current.userInterfaceIdiom == .pad ? 20 : 40)
                        
                        GlassEffectContainer(spacing: 12.0) {
                            HStack(alignment: .center, spacing: 12) {
                                Button(action: {
                                    showShareMenu = true
                                }) {
                                    HStack(alignment: .bottom, spacing: 8) {
                                        Image(systemName: "square.and.arrow.up")
                                            .font(.system(size: 16, weight: .bold))
                                            .padding(.bottom, 2)
                                            .foregroundColor(.white)
                                        Text("Share")
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundColor(.white)
                                    }
                                    .padding(.horizontal, 30)
                                    .padding(.top, 14)
                                    .padding(.bottom, 16)
                                    .glassEffect(.clear.tint(buttonTintColor(for: currentPage).opacity(0.2)).interactive())
                                    .glassEffectID("shareButton", in: namespace)
                                }
                                .confirmationDialog("Share Card", isPresented: $showShareMenu, titleVisibility: .visible) {
                                    Button("Export as Image") {
                                        exportImage()
                                    }
                                    
                                    Button("Export as Video") {
                                        exportVideo()
                                    }
                                    
                                    Button("Cancel", role: .cancel) {}
                                }
                                .disabled(currentPage == 4 && selectedDrawing == nil)
                                
                                if canEditTemplateFive {
                                    Button(action: {
                                        showTemplate5Edit = true
                                    }) {
                                        Image(systemName: "pencil")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundColor(.white)
                                            .frame(width: 53, height: 53)
                                            .glassEffect(.clear.tint(buttonTintColor(for: currentPage).opacity(0.2)).interactive())
                                            .glassEffectID("editPencilButton", in: namespace)
                                    }
                                    .disabled(selectedDrawing == nil)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: canEditTemplateFive)
                        
                        Spacer(minLength: 0)
                    }
                }
            }
            
            // MARK: - Overlays
            if videoExporter.isExporting {
                ZStack {
                    Color.black.opacity(0.4).ignoresSafeArea()
                    CustomExportAnimation(progress: videoExporter.progress)
                }
                .transition(.opacity)
                .zIndex(100)
            }
        }
        .onDisappear {
            videoExporter.cancelExport()
        }
        .sheet(isPresented: Binding(
            get: { self.isSharing },
            set: { self.isSharing = $0 }
        )) {
            ShareSheet(activityItems: shareItems)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showDrawingPicker) {
            DrawingPickerView(
                selectedDrawing: $selectedDrawing,
                isPresented: $showDrawingPicker
            )
            .environmentObject(dataModel)
            .transaction { tx in
                tx.animation = nil
            }
        }
        .sheet(isPresented: $showTemplate5Edit) {
            TemplateFiveEditSheet(
                showUsername: $showUsername,
                showPrompt: $showPrompt,
                showDrawingPicker: $showDrawingPicker,
                isPresented: $showTemplate5Edit
            )
        }
    }
    
    // MARK: - Helper Functions
        
    /// Returns the tint color for the share button based on current template
    private func buttonTintColor(for templateIndex: Int) -> Color {
        switch templateIndex {
        case 0:
            return Color(hex: "#CC522A") ?? .orange
        case 1:
            return Color(hex: "#B0186E") ?? .pink
        case 2:
            return Color(hex: "#1E445A") ?? .blue
        case 3:
            return Color(hex: "#7A0040") ?? .red
        case 4:
            return Color(hex: "#054336") ?? .green
        default:
            return .orange
        }
    }
    
    // Helper to get colors for video export (matching ShareCardGeneratorView)
    private func gradientColors(for templateIndex: Int) -> [Color] {
        switch templateIndex {
        case 0:
            return [
                Color(hex: "#CC522A") ?? .orange,
                Color(hex: "#D66A2E") ?? .orange,
                Color(hex: "#D68645") ?? .orange
            ]
        case 1:
            return [
                Color(hex: "#B0186E") ?? .pink,
                Color(hex: "#8F0F63") ?? .purple,
                Color(hex: "#6D3B74") ?? .purple
            ]
        case 2:
            return [
                Color(hex: "#1E445A") ?? .blue,
                Color(hex: "#356B7F") ?? .blue,
                Color(hex: "#4FA5B8") ?? .cyan
            ]
        case 3:
            return [
                Color(hex: "#7A0040") ?? .pink,
                Color(hex: "#C0282E") ?? .red,
                Color(hex: "#FF5400") ?? .orange
            ]
        case 4:
            return [
                Color(hex: "#054336") ?? .green,
                Color(hex: "#065F46") ?? .green,
                Color(hex: "#10B981") ?? .teal
            ]
        default:
            return [.orange, .yellow, .red]
        }
    }
    
    private func captureCard() -> UIImage? {
        let customization = CardCustomization(
            backgroundColor: backgroundColor,
            cardColor: cardColor,
            cardText: cardText,
            textColor: textColor,
            cardIcon: .user
        )
        
        // Create the view to render based on current page
        let cardView: AnyView
        switch currentPage {
        case 0:
            cardView = AnyView(CardTemplateOneView(customization: .constant(customization), userProfile: userProfile))
        case 1:
            cardView = AnyView(CardTemplateTwoView(customization: .constant(customization), userProfile: userProfile))
        case 2:
            cardView = AnyView(CardTemplateThreeView(customization: .constant(customization), userProfile: userProfile))
        case 3:
            cardView = AnyView(CardTemplateFourView(customization: .constant(customization), userProfile: userProfile))
        case 4:
            cardView = AnyView(CardTemplateFiveView(customization: .constant(customization), selectedDrawing: .constant(selectedDrawing), showUsername: showUsername, showPrompt: showPrompt, userProfile: userProfile, onTapAddDrawing: {}))
        default:
            cardView = AnyView(CardTemplateOneView(customization: .constant(customization), userProfile: userProfile))
        }
                
        let fullScreenHeight = UIScreen.main.bounds.height
        let shadowBuffer: CGFloat = 40.0
        
        let finalCardHeight: CGFloat
        let finalCardWidth: CGFloat
        
        let ratio2_3: CGFloat = 2.0 / 3.0
        let ratio9_16: CGFloat = Self.showcaseAspectRatio
        
        if currentPage == 4 {
            let exportHeightFactor: CGFloat = 0.9
            finalCardHeight = fullScreenHeight * exportHeightFactor
            finalCardWidth = finalCardHeight * ratio9_16
        } else {
            let cardHeightFactor: CGFloat = 0.65
            finalCardHeight = fullScreenHeight * cardHeightFactor
            finalCardWidth = finalCardHeight * ratio2_3
        }

        let renderContent = cardView
            .frame(width: finalCardWidth, height: finalCardHeight)
            .padding(shadowBuffer / 2)
            .background(Color.clear)
        
        let renderer = ImageRenderer(content: renderContent)
        
        renderer.scale = 3.0
        
        renderer.proposedSize = .init(width: finalCardWidth + shadowBuffer, height: finalCardHeight + shadowBuffer)
        
        guard let uiImage = renderer.uiImage else {
            return nil
        }
        
        if let pngData = uiImage.pngData(), let finalImage = UIImage(data: pngData) {
            return finalImage
        }
        
        return uiImage
    }
    
    private func exportImage() {
        Task {
            let image = captureCard()
            await MainActor.run {
                if let image = image {
                    self.shareItems = [
                        ImageActivityItemSource(title: "Brush Share Card", image: image),
                        AppInviteActivityItemSource(username: userProfile?.displayName)
                    ]
                    self.isSharing = true
                }
            }
        }
    }
    
    private func exportVideo() {
        let customization = CardCustomization(
            backgroundColor: backgroundColor,
            cardColor: cardColor,
            cardText: cardText,
            textColor: textColor,
            cardIcon: .user
        )
        
        videoExporter.exportVideo(
            templateIndex: currentPage,
            customization: customization,
            userProfile: userProfile,
            selectedDrawing: selectedDrawing,
            showUsername: showUsername,
            showPrompt: showPrompt,
            colors: gradientColors(for: currentPage)
        ) { url in
            if let url = url {
                DispatchQueue.main.async {
                    self.shareItems = [url, AppInviteActivityItemSource(username: self.userProfile?.displayName)]
                    self.isSharing = true
                }
            }
        }
    }
}
