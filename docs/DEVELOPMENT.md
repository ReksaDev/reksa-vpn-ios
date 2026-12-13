# Development

## 1. Configure signing

Open `ReksaVPN.xcodeproj` and select your Apple Development Team for both the `ReksaVPN` and `PacketTunnel` targets.

For a physical device:

1. Enable the **Network Extension** App ID capability.
2. Enable **Personal VPN** for the App ID if required by your Apple Developer account.
3. Confirm that both bundle IDs use your team prefix.

## 2. Configure the VPN

Use the app to enter:

- IKEv2 server address
- Remote identifier
- Username
- Password
- Shared secret

The password and shared secret are stored in the iOS VPN keychain by `NEVPNManager`.

## 3. Run

Build and run the `ReksaVPN` scheme on a physical iOS device. Network Extension behavior is not fully supported in the iOS Simulator.

To debug the extension, select **Debug > Attach to Process by PID or Name**, then choose `com.reksa.ReksaVPN.PacketTunnel`.

## Security notes

Never commit real credentials or certificates. This sample is intended as a starting point; production deployments should validate server certificates and manage secrets through an authenticated provisioning flow.
