# Countries

English | [Español](README.es.md)

An iOS app with two SwiftUI screens. The first one has a search field and lists the countries whose name matches what you type. Tapping a country opens its detail: flag, names, region, capital, population and languages.

## The API

The data comes from [REST Countries](https://restcountries.com), version 5. The keyless v3.1 is no longer an option: it is deprecated, and its URLs now return an error that points to v5. Version 5 requires a key in every request (`Authorization: Bearer <key>`), and the free plan allows 1,000 requests a month.

With so few requests, I tried not to waste them. The app waits for a pause in the typing before it searches, and it asks for a single page with only the ten fields it uses. The detail shows the country the list already had and makes no API request.

## Running it

You need a key. Without one the project still builds and the app starts, but all you get is a "Missing API Key" screen that explains how to add it.

1. Get a free key at <https://restcountries.com/sign-up>.
2. Copy the example file: `cp Config/Secrets.example.xcconfig Config/Secrets.xcconfig`
3. Open `Config/Secrets.xcconfig` and replace the placeholder after the equals sign with your key, without quotes.
4. Open `Countries.xcodeproj` and run the `Countries` scheme on an iPhone simulator.

If you skip step 3 the app does start, but every search fails with "API Key Not Accepted".

There are no third-party dependencies. I built and tested with Xcode 27.2, on the iOS 27.2 and 18.6 simulators. It also builds with Xcode 26.6, the oldest I tried, and that build passes the same tests on iOS 26.5. The deployment target is iOS 17, but I had no iOS 17 simulator to run it on.

## Tests

```bash
xcodebuild test \
  -project Countries.xcodeproj \
  -scheme Countries \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  DIAGNOSE_MISSING_TARGET_DEPENDENCIES=YES_ERROR
```

Put the name of a simulator you have. The last argument is optional, and the Architecture section says what it does.

The scheme runs 138 tests. They need no key, because none of them calls the real API. The domain is tested with hand-written repositories, and the data layer with a fake network client, a `URLProtocol` stub and JSON recorded from the real API. `TTLCache` and `SearchViewModel` get the time from outside, and in the tests it only moves when a test says so. That is how the 5 minutes and the 350 ms debounce are checked without waiting. The UI test of the search launches a Debug build with `--ui-test-countries`, an argument that makes it answer every search with three fixed countries.

## Architecture

The three layers of Clean Architecture are three modules of a local Swift package, `Packages/CountriesKit`: `CountriesDomain`, `CountriesData` and `CountriesPresentation`. I preferred modules to folders because folders are only a convention, while `Package.swift` declares the dependencies: Data and Presentation on Domain, and Domain on nothing. A clean build fails if a module imports one it has not declared. An incremental build can let the import through with a warning, since the other module is already built, and the last argument of the test command turns that warning into an error.

The app target only puts the pieces together. `CompositionRoot.swift` is the one file that imports the three modules, and it builds the whole graph once, at launch.

In the domain, `SearchCountriesUseCase` does two things. It orders the results, with the names that start with the text first, and it throws instead of returning them if the search was cancelled while the repository was answering. It takes a `SearchQuery`, which can only be created from text that still has 2 characters or more after trimming and lowercasing. One letter matches too many countries, and it would cost a request on every first keystroke.

The data layer has one `SessionManager` and one `NetworkClient` for the whole app, created once in `CompositionRoot` and shared by both repositories. `SessionManager` owns the `URLSession`, the base URL and the key, and `DefaultNetworkClient` maps status codes to errors and decodes the body. The flag image is the only download that is not an API call. It comes from `flags.restcountries.com`, a public host, and it still goes through that client and that session, as a plain GET that does not carry the key. This is why I did not use `AsyncImage`, which would have gone around both the client and the cache. The flag has a repository of its own, `DefaultFlagImageRepository`, but no use case, because there was no rule to put in one.

The presentation is MVVM. `SearchViewModel` and `CountryDetailViewModel` are `@Observable` classes on the main actor, and the views draw their state. A failed search reaches the view as one of four domain errors (no connection, too many requests, key rejected, service unavailable) and the view chooses the words. All of them offer "Try Again" except the rejected key, where searching again would get the same answer.

## Cache

`DefaultCountryRepository` keeps the result of each query in a `TTLCache` for 5 minutes. Search "spain", clear the field and search "spain" again within that time, and the second search does not touch the network. Once the 5 minutes are over it goes back to the API, and the new result replaces the old one. The key is the `SearchQuery`, which is already normalized: " Spain " and "spain" share an entry.

An empty result is cached like any other. An error is not, because a cached error would keep the next attempt from reaching the network.

`TTLCache` is an actor. It measures time with `ContinuousClock` instead of the date of the device, which can be changed while an entry is alive.

I turned the HTTP cache off (the `URLSession` is ephemeral and its `urlCache` is `nil`) because I wanted a single cache, with an expiry I could test.

Flag images have a second `TTLCache`, keyed by URL, with the same 5 minutes.

## Concurrency

`SearchViewModel` holds at most one search task. When the text becomes a different query, it cancels that task and starts a new one. The debounce is inside the task, which begins by sleeping 350 ms, so a keystroke cancels the sleep or the request, whichever the task had reached. Typing "portugal" without pausing sends one request. Adding a space at the end sends none, because the query is the same.

The cancellation goes all the way down, and `URLSession` cancels the request in flight. Even so, a cancelled search can still finish, because its response may already be on the way back when the next key is pressed. Two things keep it off the screen. The old results are removed as soon as the text changes, not when the new ones arrive. And every outcome, results or error, goes through a single `guard !Task.isCancelled` before it is assigned to the state. The guard and `cancel()` both run on the main actor, with no `await` between the check and the assignment, so a search cannot be replaced in between.

I check the cancellation and not the text. If you type "spain", then "france", then "spain" again, the first search matches the current text, and comparing texts would let it through.

In the detail, the flag is loaded in a `.task`. If you go back before it arrives, the download is cancelled. If it fails, the screen shows the flag emoji that came with the search results.

The whole project builds in Swift 6 language mode, with no `@unchecked Sendable` and no `nonisolated(unsafe)`.

## Limitations

The key stays out of the repository, but not out of the app. The build copies it from `Config/Secrets.xcconfig`, which is git-ignored, into `Info.plist`, where `AppConfiguration` reads it and where anyone who has the app can read it too.

Both caches live in memory and have no size limit. They are gone when the app is closed.

A search returns one page of up to 100 countries and I did not paginate. If more match, the list is cut there.
