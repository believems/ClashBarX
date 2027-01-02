import SwiftUI

/// Full-width hairline divider between stacked blocks, the panel's standard separator.
struct HairlineSeparator: View {
    var color: Color = .init(nsColor: .separatorColor)

    var body: some View {
        Rectangle()
            .fill(self.color)
            .frame(height: MenuBarLayoutTokens.stroke)
    }
}
