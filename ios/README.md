# Site Context Studio for iPhone

The iPhone build opens the current Site Context web tool in WebKit. It displays the Kaniks logo while connecting, then opens `/#/home` so the site's existing logo reveal and scrolling home page run normally. Captures still use the online Node/Python server. PNG and JPEG exports save to Photos after the iPhone grants add-only access. ZIP, SVG, GeoJSON, and JSON exports save to Files → On My iPhone → Site Context Studio, and can also be shared from the on-screen button.

## Installed device

The current development build is signed for the connected iPhone 15. The app's bundle identifier is `studio.kaniks.sitecontext.iphone`. Its signed `.ipa` is in `release/`. This package is tied to the Apple development provisioning profile; it is not an App Store or public sideload release.

## Passwordless pairing

The iPhone does not contain the web demo password. Instead, this device is paired over USB with a separate random token. The token stays outside Git in `.local/iphone-device-token.txt`. The server must start with `IPHONE_DEVICE_TOKEN_FILE` pointing to that file. The browser demo continues to require its existing password.

After installing or updating the app, run:

```sh
./ios/scripts/pair-iphone.sh <connected-device-UDID> https://your-current-server.example
```

The script transfers a one-time setup file to the app's private Documents folder; the app imports the token into the iPhone Keychain and deletes the setup file. Do not commit or share that setup file. If the temporary tunnel address changes, pair again or enter the new HTTPS address in the app's offline screen.

## Rebuild

Open `SiteContextStudio.xcodeproj` in Xcode, choose your Apple development team under **Signing & Capabilities**, select the connected iPhone, and press **Run**. The phone may need to be unlocked and in Developer Mode. The Mac and tunnel must stay online while the app is in use. A stable hosted server is needed for a dependable release.
