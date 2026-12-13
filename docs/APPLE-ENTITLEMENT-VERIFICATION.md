# Apple entitlement verification — ReksaVPN

## Why this check is a release gate

IKEv2 Personal VPN uses Apple's built-in VPN stack through `NEVPNManager` and requires the Personal VPN entitlement:

- `com.apple.developer.networking.vpn.api`
- value: `allow-vpn`

The custom Packet Tunnel path is separate and requires the Network Extensions entitlement for `packet-tunnel-provider`.

The repository's entitlement files declare the requested capabilities, but an entitlement plist is only a request. It does **not** prove that Apple's signing service has issued a provisioning profile containing those entitlements.

## What is known about a free Apple Account

Apple documents that a free Personal Team can provision apps for on-device testing, but the provisioning profile expires after 7 days and must be renewed. Apple also states that advanced app capabilities require Apple Developer Program membership.

Apple's public supported-capabilities page says capability availability depends on program membership. The currently accessible page text does not expose a reliable yes/no cell for the Personal VPN and Network Extensions rows. Therefore this repository does not claim that a free Personal Team can sign either VPN capability.

## Required verification before device testing

On a Mac with Xcode and the same Apple Account:

1. Open `ReksaVPN.xcodeproj`.
2. Select the `ReksaVPN` app target → **Signing & Capabilities**.
3. Confirm the **Personal VPN** capability can be enabled without a signing or provisioning error.
4. Select the `PacketTunnel` target and confirm **Network Extensions → Packet Tunnel Provider** can be enabled.
5. Keep **Automatically manage signing** enabled for the first test.
6. Build for a registered physical iPhone.
7. Inspect the generated app and extension provisioning profiles / signed entitlements. Confirm the app profile contains `com.apple.developer.networking.vpn.api = [allow-vpn]` and the extension profile contains `com.apple.developer.networking.networkextension = [packet-tunnel-provider]`.
8. If Xcode reports that the capability is unavailable, or the generated profile omits either entitlement, stop: the VPN cannot be tested with that team. Do not work around this by manually inserting entitlement keys.

## Current implementation boundary

- IKEv2 configuration is routed through `NEVPNManager`.
- Password and shared-secret values are stored in Keychain; non-secret configuration remains in UserDefaults.
- The existing Packet Tunnel extension is preserved, but it is still a placeholder and is not a working custom VPN protocol implementation.
- A reachable IKEv2 server and valid user credentials are still required for an actual connection test.
