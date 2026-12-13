import Foundation

struct VPNConfiguration: Codable, Equatable {
    var serverAddress: String
    var remoteIdentifier: String
    var username: String
    var password: String
    var sharedSecret: String
    var enabledOnDemand: Bool

    static let `default` = VPNConfiguration(
        serverAddress: "",
        remoteIdentifier: "",
        username: "",
        password: "",
        sharedSecret: "",
        enabledOnDemand: false
    )

    var isValid: Bool {
        !serverAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !remoteIdentifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !password.isEmpty &&
        !sharedSecret.isEmpty
    }
}
