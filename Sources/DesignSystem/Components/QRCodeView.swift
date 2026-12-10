import SwiftUI

public struct QRCodeView: View {
    public let data: String
    public let size: CGFloat
    public let padding: CGFloat
    public let cornerRadius: CGFloat
    public let boxColor: Color

    private struct Request: Equatable {
        let payload: String
        let attempt: Int
    }
    private struct RenderedCode {
        let request: Request
        let image: UIImage?
    }
    @State private var attempt = 0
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
        let request = Request(payload: data, attempt: attempt)
        VStack(spacing: 12) {
            if let result = renderedCode, result.request == request {
                if let image = result.image {
                    CardCodeBitmap(image: image, size: size, padding: padding,
                                   cornerRadius: cornerRadius, boxColor: boxColor)
                    Text("Покажите при расчёте").font(.callout)
                        .foregroundColor(.guestDescription).accessibilityHidden(true)
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.circle").font(.title2).accessibilityHidden(true)
                        Text("Не удалось показать QR-код").font(.headline)
                        Text("Попробуйте ещё раз. Если код не появится, обратитесь к сотруднику.")
                            .font(.callout).foregroundColor(.guestDescription)
                        Button { attempt += 1 } label: {
                            Label("Повторить", systemImage: "arrow.clockwise")
                                .font(.headline).frame(minWidth: 44, minHeight: 44)
                        }
                        .foregroundColor(.guestAccent)
                        .accessibilityIdentifier("card.retryQR")
                    }
                    .multilineTextAlignment(.center)
                    .padding(16).frame(maxWidth: .infinity)
                    .guestPanel(.guestBackground, radius: cornerRadius)
                }
            } else {
                ProgressView("Готовим QR-код…")
                    .frame(minHeight: size + 2 * padding)
            }
        }
        .task(id: request) {
            let image = await Task.detached(priority: .userInitiated) {
                QRCodeRenderer.shared.image(for: request.payload, retryFailure: request.attempt > 0)
            }.value
            guard !Task.isCancelled else { return }
            renderedCode = RenderedCode(request: request, image: image)
        }
    }
}

/// Shared by the card and the on-device decoding test.
struct CardCodeBitmap: View {
    let image: UIImage
    let size: CGFloat
    let padding: CGFloat
    let cornerRadius: CGFloat
    let boxColor: Color

    var body: some View {
        Image(uiImage: image)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .overlay(boxColor.blendMode(.multiply))
            .compositingGroup()
            .frame(width: size, height: size)
            .padding(padding)
            .background(boxColor)
            .cornerRadius(cornerRadius)
            .accessibilityLabel("QR-код карты гостя. Покажите при расчёте")
            .accessibilityIdentifier("card.qr")
    }
}

#Preview {
    ZStack {
        Color.yarSubject95.ignoresSafeArea()
        QRCodeView(data: "A1B2C3", size: 180, boxColor: .passSage)
    }
}
