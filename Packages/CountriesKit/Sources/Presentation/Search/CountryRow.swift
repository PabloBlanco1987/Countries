import CountriesDomain
import SwiftUI

/// A country in a list: its flag, its name and, below the name, where it is.
///
/// It is a view of its own so that making a country selectable means wrapping
/// the row, not rewriting the list.
struct CountryRow: View {
    let country: Country

    var body: some View {
        HStack(spacing: 12) {
            // A country without a flag shows a blank one, so every row has the
            // same tile and the names of a list line up.
            Text(country.flagEmoji ?? "🏳️")
                .font(.title2)
                .frame(width: 44, height: 44)
                .background(.tint.opacity(0.12), in: .rect(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(country.name)
                    .font(.headline)

                if let location {
                    Text(location)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .padding(.vertical, 2)
    }

    /// The capitals and the region of the country, such as "London · Europe",
    /// or `nil` when it has neither. They are data, not words of the app, so
    /// they are not looked up in the String Catalog.
    private var location: String? {
        let parts = [country.capitals.joined(separator: ", "), country.region ?? ""]
            .filter { !$0.isEmpty }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
