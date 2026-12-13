# Reksa VPN

Reksa VPN is a native iOS IKEv2 VPN app built with `NetworkExtension`.

## Targets

- **ReksaVPN**: SwiftUI application and VPN configuration UI.
- **PacketTunnel**: network extension target used to establish the tunnel.

## Requirements

- macOS with Xcode 15 or newer
- iOS 16 or newer
- An Apple Developer account with Network Extensions enabled
- A reachable IKEv2 server

Before running the app, add the Network Extension and App Groups capabilities in Xcode and update the bundle identifiers. Then open `ReksaVPN.xcodeproj` and select a Development Team for both targets.

See `docs/DEVELOPMENT.md` for setup instructions.
