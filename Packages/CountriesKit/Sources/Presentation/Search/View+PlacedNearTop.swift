import SwiftUI

extension View {
    /// Places the view at its own height in the upper part of the space it
    /// gets, with a quarter of the free space above it and the rest below.
    ///
    /// The messages of the search screen go there and not in the middle: in
    /// the middle they read as too low, under a field that sits at the top.
    /// The place is a proportion and not a fixed distance, so it holds on any
    /// screen height.
    func placedNearTop() -> some View {
        VStack(spacing: 0) {
            // Spacers share the free space equally: one above, three below.
            Spacer(minLength: 0)
            fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
    }
}
