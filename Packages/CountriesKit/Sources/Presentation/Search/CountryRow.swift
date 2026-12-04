import CountriesDomain
import SwiftUI

/// A country in a list: its flag and its name.
///
/// It is a view of its own so that making a country selectable means wrapping
/// the row, not rewriting the list.
struct CountryRow: View {
    let country: Country

    var body: some View {
        Label {
            Text(country.name)
        } icon: {
            // A country without a flag shows a blank one. With nothing in its
            // place, its name would start where the flags of the other rows
            // are, and the names of a list would not line up.
            Text(country.flagEmoji ?? "🏳️")
                // VoiceOver reads an emoji flag as the name of its country,
                // which the row says already.
                .accessibilityHidden(true)
        }
    }
}
