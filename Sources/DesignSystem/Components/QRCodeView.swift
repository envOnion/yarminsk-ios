import SwiftUI

public struct QRCodeView: View {
    public let data: String
    public let size: CGFloat
    public let padding: CGFloat
    public let cornerRadius: CGFloat
    public let boxColor: Color

    private struct RenderedCode {
        let payload: String
        let image: UIImage?
    }
    @State private var renderedCode: RenderedCode?

    public init(
        data: String,
        size: CGFloat = 200,
        padding: CGFloat = 16,
        cornerRadius: CGFloat = 16,
        boxColor: Color = .white
    ) {
        self.data = data
        self.size = size
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.boxColor = boxColor
    }

    public var body: some View {
        Group {
            if renderedCode?.payload == data, let qrImage = renderedCode?.image {
                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    // Match the light pixels to the margin while keeping black modules black.
                    .overlay(boxColor.blendMode(.multiply))
                    .compositingGroup()
            } else {
                Image(systemName: "qrcode")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.passGreen)
            }
        }
        .frame(width: size, height: size)
        .padding(padding)
        .background(boxColor)
        .cornerRadius(cornerRadius)
        .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
        .accessibilityLabel("QR-код карты гостя")
        .task(id: data) {
            let payload = data
            let image = await Task.detached(priority: .userInitiated) {
                QRCodeRenderer.shared.image(for: payload)
            }.value
            guard !Task.isCancelled else { return }
            renderedCode = RenderedCode(payload: payload, image: image)
        }
    }
}

#Preview {
    ZStack {
        Color.yarSubject95.ignoresSafeArea()
        QRCodeView(data: "A1B2C3", size: 180, boxColor: .passSage)
    }
}
