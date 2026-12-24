import Foundation

extension URLSession {
    /// For requests that carry a sign-in, and for the stores' searches: nothing of them stays on the Mac. The shared session
    /// keeps answers with their requests in ~/Library/Caches and cookies in ~/Library/HTTPStorages, where any program may
    /// read them (audit of 24.12.2026; no sign-in lay there on the dev Mac, the stores asked for none to be kept).
    static let unkept: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration)
    }()
}
