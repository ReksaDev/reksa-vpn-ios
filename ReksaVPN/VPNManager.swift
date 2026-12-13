import Foundation
import NetworkExtension
import Combine
import Security

@MainActor
final class VPNManager: ObservableObject {
    @Published private(set) var status: NEVPNStatus = .invalid
    @Published private(set) var isBusy = false
    @Published var lastError: String?

    private let configurationKey = "ReksaVPNConfiguration"
    private let keychainService = "com.reksa.ReksaVPN.ikev2"
    private let manager = NEVPNManager.shared()
    private var statusObserver: NSObjectProtocol?

    init() {
        migrateAndLoadConfiguration()
        observe(manager)
        Task { await loadManager() }
    }

    var configuration: VPNConfiguration {
        get {
            var saved = loadStoredConfiguration()
            saved.password = readKeychainString(account: "password") ?? ""
            saved.sharedSecret = readKeychainString(account: "shared-secret") ?? ""
            return saved
        }
        set {
            do {
                try storeKeychainString(newValue.password, account: "password")
                try storeKeychainString(newValue.sharedSecret, account: "shared-secret")
                var safe = newValue
                safe.password = ""
                safe.sharedSecret = ""
                let data = try JSONEncoder().encode(safe)
                UserDefaults.standard.set(data, forKey: configurationKey)
            } catch {
                lastError = "Gagal menyimpan kredensial ke Keychain: \(error.localizedDescription)"
            }
        }
    }

    func loadManager() async {
        do {
            try await manager.loadFromPreferences()
            status = manager.connection.status
        } catch {
            lastError = error.localizedDescription
        }
    }

    func connect() async {
        let current = configuration
        guard current.isValid else {
            lastError = "Lengkapi alamat server, remote identifier, username, password, dan shared secret."
            return
        }

        isBusy = true
        lastError = nil
        defer { isBusy = false }

        do {
            try await manager.loadFromPreferences()

            let ikev2 = NEVPNProtocolIKEv2()
            ikev2.serverAddress = current.serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
            ikev2.remoteIdentifier = current.remoteIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            ikev2.username = current.username
            ikev2.authenticationMethod = .sharedSecret
            ikev2.sharedSecretReference = try persistentKeychainReference(account: "shared-secret")
            ikev2.passwordReference = try persistentKeychainReference(account: "password")
            ikev2.useExtendedAuthentication = true
            ikev2.disconnectOnSleep = false
            ikev2.enablePFS = true
            ikev2.enableDeadPeerDetection = true

            manager.localizedDescription = "Reksa VPN"
            manager.protocolConfiguration = ikev2
            manager.isEnabled = true
            manager.isOnDemandEnabled = current.enabledOnDemand
            manager.onDemandRules = current.enabledOnDemand
                ? [NEOnDemandRuleConnect()]
                : []

            try await manager.saveToPreferences()
            try await manager.loadFromPreferences()
            try manager.connection.startVPNTunnel()
            status = manager.connection.status
        } catch {
            lastError = error.localizedDescription
        }
    }

    func disconnect() {
        manager.connection.stopVPNTunnel()
        status = manager.connection.status
    }

    private func observe(_ manager: NEVPNManager) {
        if let statusObserver {
            NotificationCenter.default.removeObserver(statusObserver)
        }
        status = manager.connection.status
        statusObserver = NotificationCenter.default.addObserver(
            forName: .NEVPNStatusDidChange,
            object: manager.connection,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.status = manager.connection.status
            }
        }
    }

    private func migrateAndLoadConfiguration() {
        guard let data = UserDefaults.standard.data(forKey: configurationKey),
              let oldValue = try? JSONDecoder().decode(VPNConfiguration.self, from: data) else {
            return
        }

        // Migrate credentials from the previous plaintext UserDefaults record to Keychain.
        do {
            if !oldValue.password.isEmpty {
                try storeKeychainString(oldValue.password, account: "password")
            }
            if !oldValue.sharedSecret.isEmpty {
                try storeKeychainString(oldValue.sharedSecret, account: "shared-secret")
            }
            var safe = oldValue
            safe.password = ""
            safe.sharedSecret = ""
            UserDefaults.standard.set(try JSONEncoder().encode(safe), forKey: configurationKey)
        } catch {
            lastError = "Migrasi kredensial ke Keychain gagal: \(error.localizedDescription)"
        }
    }

    private func loadStoredConfiguration() -> VPNConfiguration {
        guard let data = UserDefaults.standard.data(forKey: configurationKey),
              let saved = try? JSONDecoder().decode(VPNConfiguration.self, from: data) else {
            return .default
        }
        return saved
    }

    private func storeKeychainString(_ value: String, account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty else { return }

        var item = query
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        item[kSecValueData as String] = Data(value.utf8)
        let result = SecItemAdd(item as CFDictionary, nil)
        guard result == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(result))
        }
    }

    private func readKeychainString(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func persistentKeychainReference(account: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnPersistentRef as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let reference = result as? Data else {
            throw NSError(
                domain: NSOSStatusErrorDomain,
                code: Int(status),
                userInfo: [NSLocalizedDescriptionKey: "Kredensial tidak ditemukan di Keychain."]
            )
        }
        return reference
    }
}
