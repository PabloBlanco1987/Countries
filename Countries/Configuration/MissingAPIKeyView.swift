import SwiftUI

/// What the app shows when it was built without an API key: what is missing
/// and how to add it. It does nothing else, because nothing the app does at
/// run time can give it a key.
///
/// The screen speaks to whoever builds the app, and not to a user of it: an
/// app that reaches a user has its key. That is why it lives in the app, next
/// to the configuration it explains, and not with the screens of the
/// presentation layer. And that is why its texts are verbatim and belong to no
/// String Catalog: they name files of the repository, which read the same in
/// any language.
struct MissingAPIKeyView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Image(systemName: "key.slash")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)

                    Text(verbatim: "Missing API Key")
                        .font(.title2.bold())

                    Text(verbatim: "The app was built without a REST Countries API key, so it cannot search. To set it up:")
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            // The steps of Config/Countries.xcconfig and of
            // Config/Secrets.example.xcconfig, in their words.
            Section {
                step(1, "Copy Config/Secrets.example.xcconfig to Config/Secrets.xcconfig.")
                step(2, "Paste your API key in Config/Secrets.xcconfig, after the equals sign and unquoted. The file says where to get a free key.")
                step(3, "Build and run the app again.")
            }
        }
    }

    private func step(_ number: Int, _ instruction: String) -> some View {
        Label {
            Text(verbatim: instruction)
        } icon: {
            Image(systemName: "\(number).circle.fill")
        }
    }
}
