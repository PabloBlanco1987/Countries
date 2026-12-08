# Countries

English | [Español](README.es.md)

An iOS app with two SwiftUI screens: a search field that lists the countries whose name matches what you type, and a detail screen (flag, names, region, capital, population, languages).

## The API

[REST Countries](https://restcountries.com) v5. It requires a key in every request (`Authorization: Bearer <key>`); the free plan allows 1,000 requests a month, so the app debounces typing and asks for one page with only the fields it uses. The detail reuses the country from the list and makes no request.

## Running it

1. Get a free key at <https://restcountries.com/sign-up>.
2. `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig` and put the key after the equals sign, without quotes.
3. Open `Countries.xcodeproj` and run the `Countries` scheme on an iPhone simulator.

Without a key the app starts but shows a "Missing API Key" screen. No third-party dependencies. Built with Xcode 27.2 (also Xcode 26.6). The deployment target is iOS 18.6, the oldest version I ran the tests on.

## Tests

```bash
xcodebuild test \
  -project Countries.xcodeproj \
  -scheme Countries \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  DIAGNOSE_MISSING_TARGET_DEPENDENCIES=YES_ERROR
```

Use the name of a simulator you have. The last argument is optional: it turns an import that breaks the module rules into an error even in incremental builds. 138 tests, none needs a key or a network. Domain is tested with hand-written repositories; Data with a fake network client, a `URLProtocol` stub and recorded JSON; the view models with a manual clock. Time is injected, so the 5 minutes and the 350 ms debounce are checked without waiting.

## Main decisions

- **Architecture:** Data, Domain and Presentation are three modules of a local package (`Packages/CountriesKit`). `Package.swift` declares the dependencies (Data and Presentation on Domain, Domain on nothing). `CompositionRoot.swift` is the only file that knows all three. MVVM with `@Observable` view models.
- **Cache:** `DefaultCountryRepository` keeps each query in a `TTLCache` (an actor) for 5 minutes. A valid entry answers without touching the network; an expired one is refreshed from the API. The key is the normalized query (" Spain " and "spain" share an entry). Empty results are cached, errors are not. The HTTP cache is off, so there is only one cache.
- **Cancellation:** `SearchViewModel` holds at most one search task. A new query cancels it, debounce included, and `URLSession` cancels the request. Every outcome, results or error, goes through one `guard !Task.isCancelled`, so a replaced search never reaches the screen.
- **Swift 6** language mode, with no `@unchecked Sendable`.

More detail in [ARCHITECTURE.md](ARCHITECTURE.md).

## Limitations

Both caches (search results and flag images) are in memory and unbounded. Results are one page of up to 100 countries, without pagination. The API key ends up in `Info.plist`, so anyone with the app can read it.
