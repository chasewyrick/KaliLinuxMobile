// This file is overwritten by CI from repository secrets before archiving or
// building an IPA. The committed copy intentionally contains no server
// addresses or token, so local and fork builds have no preconfigured server.
enum KaliBuildDefaults {
    struct Endpoint {
        let name: String
        let host: String
    }

    static let endpoints: [Endpoint] = []
    static let accessToken: String = ""
}
