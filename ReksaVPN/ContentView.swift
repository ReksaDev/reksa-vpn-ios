import SwiftUI
import NetworkExtension

struct ContentView: View {
    @EnvironmentObject private var vpnManager: VPNManager
    @State private var draft: VPNConfiguration = .default

    var body: some View {
        NavigationStack {
            Form {
                Section("Connection") {
                    TextField("Server address", text: $draft.serverAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Remote identifier", text: $draft.remoteIdentifier)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Username", text: $draft.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $draft.password)
                    SecureField("Shared secret", text: $draft.sharedSecret)
                    Toggle("Connect on demand", isOn: $draft.enabledOnDemand)
                }

                Section {
                    statusRow
                    actionButton
                }

                if let error = vpnManager.lastError {
                    Section("Error") {
                        Text(error)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Reksa VPN")
            .onAppear {
                draft = vpnManager.configuration
            }
            .onChange(of: draft) { newValue in
                vpnManager.configuration = newValue
            }
        }
    }

    private var statusRow: some View {
        HStack {
            Text("Status")
            Spacer()
            Text(statusText)
                .foregroundStyle(statusColor)
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if vpnManager.status == .connected || vpnManager.status == .connecting {
            Button("Disconnect", role: .destructive) {
                vpnManager.disconnect()
            }
        } else {
            Button("Connect") {
                Task {
                    await vpnManager.connect()
                }
            }
            .disabled(vpnManager.isBusy)
        }
    }

    private var statusText: String {
        switch vpnManager.status {
        case .connected: return "Connected"
        case .connecting: return "Connecting"
        case .disconnecting: return "Disconnecting"
        case .reasserting: return "Reconnecting"
        case .disconnected: return "Disconnected"
        case .invalid: return "Not configured"
        @unknown default: return "Unknown"
        }
    }

    private var statusColor: Color {
        switch vpnManager.status {
        case .connected: return .green
        case .connecting, .reasserting: return .orange
        case .disconnected, .invalid: return .secondary
        case .disconnecting: return .orange
        @unknown default: return .secondary
        }
    }
}
