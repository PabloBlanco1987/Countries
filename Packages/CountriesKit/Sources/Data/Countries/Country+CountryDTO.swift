import CountriesDomain
import Foundation

extension CountryListDTO {
    /// The countries of the list as the domain models them, in the order of the
    /// API. The ones that could not be read, or that lack an identifier or a
    /// name, are left out.
    var countries: [Country] {
        data.objects.compactMap(\.value).compactMap(Country.init)
    }
}

extension Country {
    /// Creates a country from the description the API gives of it, or returns
    /// `nil` when the description lacks an identifier or a name: the app can
    /// show a country without anything else, but not without those two.
    init?(_ dto: CountryDTO) {
        // `uuid` is the identifier the API keeps for each country, "independent
        // of code revisions". The ISO codes are data about the country, and
        // they do get revised.
        guard let id = dto.uuid?.nonEmpty, let name = dto.names?.common?.nonEmpty else { return nil }

        self.init(
            id: id,
            name: name,
            officialName: dto.names?.official?.nonEmpty,
            flagEmoji: dto.flag?.emoji?.nonEmpty,
            flagImageURL: dto.flag?.urlPNG.flatMap { URL(string: $0) },
            capitals: (dto.capitals ?? []).compactMap { $0.name?.nonEmpty },
            region: dto.region?.nonEmpty,
            subregion: dto.subregion?.nonEmpty,
            population: dto.population,
            languages: (dto.languages ?? []).compactMap { $0.name?.nonEmpty }
        )
    }
}

private extension String {
    /// The text, or `nil` when it is empty.
    ///
    /// The API writes a text it has no value for as an empty string instead of
    /// leaving it out: "Empty when no source data is available", says its
    /// reference of several fields. For the app, an empty text is a missing one.
    var nonEmpty: String? { isEmpty ? nil : self }
}
