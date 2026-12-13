import Foundation
import NetworkExtension
import Combine

@MainActor
final class VPNManager: ObservableObject {
    @Published private(set) var status: NEVPNStatus = .invalid
    @Published private(set) var isBusy = false
    @Published var lastError: String?

    private let configurationKey = "ReksaVPNConfiguration"
    private var manager: NETunnelProviderManager?

    init() {
        loadConfiguration()
        Task {
            await loadManager()
        }
    }

    var configuration: VPNConfiguration {
        get {
            guard let data = UserDefaults.standard.data(forKey: configurationKey),
                  let saved = try? JSONDecoder().decode(VPNConfiguration.self, from: data) else {
                return .default
            }
            return saved
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: configurationKey)
            }
        }
    }

    func loadManager() async {
        do {
            let managers = try await NETunnelProviderManager.loadAllFromPreferences()
            let manager = managers.first ?? NETunnelProviderManager()
            self.manager = manager
            observe(manager)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func connect() async {
        guard configuration.isValid else {
            lastError = "Complete all VPN configuration fields."
            return
        }

        isBusy = true
        lastError = nil
        defer { isBusy = false }

        do {
            let manager = try await prepareManager()
            try await manager.saveToPreferences()
            try await manager.loadFromPreferences()

            try manager.connection.startVPNTunnel()
        } catch {
            lastError = error.localizedDescription
        }
    }

    func disconnect() {
        manager?.connection.stopVPNTunnel()
    }

    private func prepareManager() async throws -> NETunnelProviderManager {
        if manager == nil {
            await loadManager()
        }

        let manager = manager ?? NETunnelProviderManager()
        let protocolConfiguration = NEVPNProtocolIKEv2()
        protocolConfiguration.serverAddress = configuration.serverAddress
        protocolConfiguration.remoteIdentifier = configuration.remoteIdentifier
        protocolConfiguration.username = configuration.username
        protocolConfiguration.authenticationMethod = .sharedSecret
        protocolConfiguration.sharedSecretReference = try makeSharedSecretReference()
        protocolConfiguration.passwordReference = try makePasswordReference()
        protocolConfiguration.useExtendedAuthentication = true
        protocolConfiguration.disconnectOnSleep = false
        protocolConfiguration.enablePFS = true
        protocolConfiguration.enableDeadPeerDetection = true

        manager.localizedDescription = "Reksa VPN"
        manager.protocolConfiguration = protocolConfiguration
        manager.isEnabled = true
        manager.isOnDemandEnabled = configuration.enabledOnDemand
        manager.onDemandRules = configuration.enabledOnDemand
            ? [NEOnDemandRuleEvaluateConnection()]
            : nil
        self.manager = manager
        observe(manager)
        return manager
    }

    private func makeSharedSecretReference() throws -> Data {
        try makeKeychainReference(
            identifier: "com.reksa.ReksaVPN.shared-secret",
            value: Data(configuration.sharedSecret.utf8)
        )
    }

    private func makePasswordReference() throws -> Data {
        try makeKeychainReference(
            identifier: "com.reksa.ReksaVPN.password",
            value: Data(configuration.password.utf8)
        )
    }

    private func makeKeychainReference(identifier: String, value: Data) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: identifier,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecValueData as String: value
        ]

        SecItemDelete(query)
        let result = SecItemAdd(query as CFDictionary, nil)
        guard result == errSecSuccess else {
            throw NSError(
                domain: NSOSStatusErrorDomain,
                code: Int(result),
                userInfo: [NSLocalizedDescriptionKey: "Unable to store the shared secret in the keychain."]
            )
        }

        var item: CFTypeRef?
        let readQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: identifier,
            kSecReturnPersistentRef as String: true
        ]
        guard SecItemCopyMatching(readQuery as CFDictionary, &item) == errSecSuccess,
              let reference = item as? Data else {
            throw NSError(
                domain: NSOSStatusErrorDomain,
                code: Int(errSecItemNotFound),
                userInfo: [NSLocalizedDescriptionKey: "Unable to reference the stored shared secret."]
            )
        }
        return reference
    }

    private func observe(_ manager: NETunnelProviderManager) {
        status = manager.connection.status
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name.NEVPNStatusDidChange,
            object: manager.connection,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.status = manager.connection.status
            }
        }
    }

    private func loadConfiguration() {
        _ = configuration
    }
}
