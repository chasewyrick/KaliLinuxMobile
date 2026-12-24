import Foundation

/// Shared wording for the first-run gate and the in-app legal notice.
enum SafetyText {
    static let heading = "Authorized use only"

    static let summary = "Kali Linux Mobile is a remote console for a Kali Linux system that you run yourself. It does not contain Kali Linux on the iPhone."

    static let points: [String] = [
        "Use Kali Linux Mobile only on systems, accounts, applications, and networks that you own or have explicit written permission to test.",
        "Scanning, brute force, exploitation, traffic capture, and wireless tools can disrupt services, lock accounts, and violate privacy or computer-misuse laws when used without authorization.",
        "You are responsible for staying inside the scope of your engagement, following your rules of engagement, and complying with all applicable laws.",
        "The app talks only to the Kali Mobile Bridge address you configure. Your server list and access tokens are stored in this iPhone's Keychain.",
        "Kali Linux Mobile is an independent project and is not affiliated with or endorsed by Offensive Security or the Kali Linux project."
    ]
}
