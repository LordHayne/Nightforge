import AppKit
import WebKit

/// Epic's own sign-in page (7.2), on the stage (SignInStage). Password, two-factor code and captcha
/// stay on Epic's page – Nightforge never reads them. It only waits for the page Epic ends with,
/// which shows a one-time code for legendary. Nothing of the visit is kept (no cookies, no cache).
@MainActor
enum EpicSignIn {
    /// Epic's sign-in, sending the player on to the page with the code (the launcher's client ID,
    /// as legendary uses it).
    nonisolated static let signInURL: URL = {
        let redirect = "https://www.epicgames.com/id/api/redirect?clientId=34a02cf8f4414e29b15921876da36f9a&responseType=code"
        var components = URLComponents(string: "https://www.epicgames.com/id/login")!
        components.queryItems = [URLQueryItem(name: "redirectUrl", value: redirect)]
        return components.url!
    }()

    /// The code from the page Epic ends with: `{"redirectUrl": …, "authorizationCode": "…", …}`.
    nonisolated static func code(fromPage text: String) -> String? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"), start < end,
              let object = try? JSONSerialization.jsonObject(with: Data(text[start...end].utf8)) as? [String: Any],
              let code = object["authorizationCode"] as? String,
              !code.isEmpty, code.allSatisfy({ $0.isLetter || $0.isNumber })
        else { return nil }
        return code
    }

    /// Why the sign-in didn't work, as far as legendary's log shows it.
    enum Refusal: Equatable {
        /// Epic wants the player to confirm something in the account first (new privacy terms).
        case confirm
        /// No way through to Epic.
        case unreachable
        /// Epic answered with an error of its own (500 and up).
        case outage
        /// Anything else: Epic's code is in the log, its meaning isn't known here.
        case unknown

        var text: String {
            switch self {
            case .confirm:
                return L10n.t("Epic Games wants you to confirm something first, new privacy terms for example. Sign in at epicgames.com in a browser and confirm it, then sign in here again.")
            case .unreachable:
                return L10n.t("Epic Games couldn't be reached. Check your internet connection, then sign in again.")
            case .outage:
                return L10n.t("Signing in to Epic Games isn't working at the moment, and the fault is with Epic. Please try again later.")
            case .unknown:
                return L10n.t("Epic Games didn't accept the sign-in. Please try again.")
            }
        }
    }

    /// legendary's last line says only "Login attempt failed, please see log for details."; the reason stands above it
    /// (0.21.1: `egs.start_session`, `core.auth_code`). It names one code of Epic's itself, the one for `confirm`.
    nonisolated static func refusal(inLog log: String) -> Refusal {
        if code(inLog: log) == "errors.com.epicgames.oauth.corrective_action_required" || log.contains("open the following URL to take action") { return .confirm }
        // Only the line about the sign-in: legendary also says when its own search for updates found no connection.
        let verdict = log.split(whereSeparator: \.isNewline).last { $0.contains("Logging in failed with") }.map(String.init) ?? log
        if DownloadLine.connectionLost(inLog: verdict) { return .unreachable }
        return verdict.range(of: #"\b5\d\d Server Error"#, options: .regularExpression) != nil ? .outage : .unknown
    }

    /// Epic's own code for it, for wine.log: nothing of the account is in it.
    nonisolated static func code(inLog log: String) -> String? {
        log.range(of: #"errors\.com\.epicgames\.[A-Za-z0-9_.]*[A-Za-z0-9_]"#, options: .regularExpression).map { String(log[$0]) }
    }

    /// Watches where the page goes: only the last page, Epic's answer with the code, is read.
    final class PageWatcher: SignInPageWatcher {
        override func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard let url = webView.url, url.host?.hasSuffix("epicgames.com") == true, url.path == "/id/api/redirect" else {
                return super.webView(webView, didFinish: navigation)
            }
            webView.evaluateJavaScript("document.body.innerText") { [weak self] result, _ in
                MainActor.assumeIsolated { self?.lastPage(result as? String) }
            }
        }

        /// What Epic's last page says: its code, or the stage says the page didn't answer, not a spinner for good.
        func lastPage(_ text: String?) {
            if let code = text.flatMap(EpicSignIn.code(fromPage:)) { found(code) } else { changed(.failed) }
        }
    }
}
