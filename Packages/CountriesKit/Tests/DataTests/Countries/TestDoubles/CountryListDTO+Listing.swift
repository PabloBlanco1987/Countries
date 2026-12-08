@testable import CountriesData
import CountriesDomain

extension CountryListDTO {
    /// A list with a country for each of `names`, as the API would send it if
    /// it knew nothing else about them. The name of each country is also its
    /// identifier, because nothing else tells them apart.
    static func listing(_ names: String...) -> CountryListDTO {
        CountryListDTO(data: Payload(objects: names.map { name in
            Lenient(value: CountryDTO(
                uuid: name,
                names: CountryDTO.Names(common: name, official: nil),
                flag: nil,
                capitals: nil,
                region: nil,
                subregion: nil,
                population: nil,
                languages: nil
            ))
        }))
    }
}

extension Country {
    /// The country the repository reads in `CountryListDTO.listing(_:)` for
    /// `name`.
    static func listed(_ name: String) -> Country {
        Country(id: name, name: name)
    }
}
