import SwiftUI

/// 原生 macOS 指标卡片容器，采用系统控件底色与极细分隔描边
public struct MetricTile<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    private let cornerRadius: CGFloat
    private let content: Content

    public init(
        cornerRadius: CGFloat = 10,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        let _ = colorScheme
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor).opacity(0.75), lineWidth: 0.5)
                    }
            }
    }
}
