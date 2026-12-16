# Shipping the Pastey Mac app

> **Status:** the notarized download (Developer ID) is the route in use. The Mac App Store route below is **not being pursued**; it is kept only in case it is wanted later.

Two routes, both built by `release.sh`:

- **Mac App Store** (`./release.sh appstore`): sandboxed `.pkg` you upload with Transporter.
- **Developer ID** (`./release.sh developerid`): notarized zip you can host yourself. It opens on any Mac with no warning, and needs no App Review. This is the fallback if review is a problem, and a good first target because it is much quicker.

**Not tested.** Everything here was written without a Mac, so none of it has been compiled, signed, run, or sent to Apple. Expect to fix small things on the first run. The Swift code itself was last tried only as an unsandboxed ad-hoc build (PR #13), and the sandbox may change behaviour (see *Sandbox checks*).

## What is in the repo

| File | Purpose |
| --- | --- |
| `Pastey-AppStore.entitlements` | App Sandbox, outgoing network, read-only access to files the user picks or drops |
| `Pastey-DeveloperID.entitlements` | Empty; Developer ID uses the hardened runtime only |
| `PrivacyInfo.xcprivacy` | Privacy manifest: no tracking, no collected data, UserDefaults reason `CA92.1` |
| `Info.plist` | Bundle id `com.itschefff.pastey.menubar`, version 1.0, `LSUIElement` (menu bar only), category Productivity, "no non-exempt encryption" |
| `release.sh` | Builds a universal app, adds icon and manifest, signs, then makes the `.pkg` or notarizes |

Version: `CFBundleShortVersionString` in `Info.plist` is the version people see (1.0). The build number is set by `BUILD_NUMBER` (default: date and time) and must be higher on every upload.

No Xcode project is needed. Apple accepts a `.pkg` made this way. If you would rather use Xcode's Organizer later, open `Package.swift` in Xcode, but you would have to rebuild the signing setup there.

## Things that may get the app rejected, and what to do

1. **It needs a server of your own (guideline 2.1, "app completeness").** Reviewers cannot test an app that does nothing without a private server. Fix: run a small throwaway Pastey on a separate address (for example `demo.itschefff.com`, on its own DreamHost site, not your real library), put its settings address in *App Review Information → Notes* and say how to use it. Do not use your real library or key. Delete or rotate the key after approval.
2. **"Minimum functionality" (4.2).** A menu bar uploader is thin. Explain in the notes that it is the Mac companion to a self-hosted media site, with drag-to-upload, galleries, and Keychain-stored keys.
3. **User-generated content (1.2).** The app posts to the person's own server only. Say so in the notes; no public feed exists in the app.
4. **Name taken.** "Pastey" may already be used on the Mac App Store. If App Store Connect refuses it, use "Pastey for Mac" (the name on the store can differ from the app's menu bar name).
5. **Privacy policy URL is required.** Put a short page on your site saying: Pastey sends files only to the server address the user enters; the developer collects nothing.
6. **Icon.** `AppIcon.png` is 512×512 and gets scaled up for the 1024 size. Replace it with a 1024×1024 PNG before submitting, or the icon looks soft.
7. **HTTP servers.** App Transport Security blocks `http://` addresses. Pastey is https only, which is also what Apple wants.

## Sandbox checks (do these on the Mac first)

The sandbox is new to this app, so test a Mac App Store build before uploading:

- Drag a video, then several photos, onto the menu bar icon: should upload.
- *Upload Files…*: should upload.
- *Upload files from the clipboard* (copy a file in Finder first): may fail under the sandbox, because clipboard file paths are not always readable. If it does, remove that menu item for the App Store build or make it copy the file first.
- Settings: paste the address; quit and reopen; it should remember it. Existing settings from the unsandboxed build do not carry over, so paste again.
- Notification appears, link is on the clipboard.

## What only you can do

### One-time setup (developer.apple.com)

1. Open **developer.apple.com/account** and sign in. Note your **Team ID** under *Membership details*.
2. **Certificates, IDs & Profiles → Identifiers → +** → *App IDs* → *App* → Description `Pastey`, Bundle ID *Explicit* `com.itschefff.pastey.menubar` → Continue → Register. (No capabilities needed.)
3. **Certificates → +** and make these, one at a time. For each, the page asks for a certificate request:
   - On the Mac open **Keychain Access → Certificate Assistant → Request a Certificate From a Certificate Authority**, enter your email, *Saved to disk*, Continue. Upload that file on the Apple page, then download the `.cer` and double-click it to install.
   - **Apple Distribution** (or *Mac App Distribution* if offered), for signing the app.
   - **Mac Installer Distribution**, for signing the `.pkg`.
   - **Developer ID Application** (for the notarized fallback).
4. **Profiles → +** → *Mac App Store Connect* → pick the `Pastey` App ID → pick the Apple Distribution certificate → name it `Pastey App Store` → Generate → Download. Remember where it was saved.
5. In **appleid.apple.com → Sign-In and Security → App-Specific Passwords** make one named `notarytool` (only for the notarized route).

### App Store Connect record (appstoreconnect.apple.com)

1. **Apps → + → New App**. Platform *macOS*, Name `Pastey`, Primary language English, Bundle ID `com.itschefff.pastey.menubar`, SKU `pastey-mac`. Create.
2. **App Information:** Category *Productivity*; paste your privacy policy URL.
3. **Pricing and Availability:** Free (or pick a price), all countries.
4. **App Privacy → Get Started:** answer *No, we do not collect data from this app*. Publish.
5. **Age Rating:** answer the questionnaire; user-generated content *None* (the app only talks to the person's own server).
6. **Version page (1.0):**
   - Screenshots: 1 to 10 at 1280×800, 1440×900, 2560×1600 or 2880×1800. Take them with ⌘⇧4 then Space on the open menu and the settings window.
   - Description, keywords, support URL, and marketing URL (your Pastey site or the GitHub repo).
   - **App Review Information:** contact details, and the Notes from risk 1 (demo server address, key, and a two-line how-to). No sign-in is needed for the app itself.
   - Export compliance is already answered by `Info.plist`.

### Build and upload

In Terminal on the Mac, in the repo:

```sh
git pull
export TEAM_ID=XXXXXXXXXX
export PROFILE=~/Downloads/Pastey_App_Store.provisionprofile
export APP_CERT="Apple Distribution: Your Name (XXXXXXXXXX)"
export PKG_CERT="3rd Party Mac Developer Installer: Your Name (XXXXXXXXXX)"
./macos/release.sh appstore
```

Check the exact certificate names with `security find-identity -v` (the installer one may say `Mac Installer Distribution`; use `-p basic` to also list it). If the app certificate is named `3rd Party Mac Developer Application`, use that name instead.

Then install **Transporter** from the Mac App Store, sign in with your Apple ID, drag `macos/build/Pastey.pkg` in, and press **Deliver**. After a few minutes the build shows under *TestFlight* and on the version page (**Build → +**). Select it and press **Add for Review → Submit**. Review usually takes a day or two.

### Notarized build instead (or as well)

```sh
xcrun notarytool store-credentials pastey --apple-id you@example.com --team-id XXXXXXXXXX --password <app-specific password>
export TEAM_ID=XXXXXXXXXX
export APP_CERT="Developer ID Application: Your Name (XXXXXXXXXX)"
export NOTARY_PROFILE=pastey
./macos/release.sh developerid
```

`macos/build/Pastey-notarized.zip` can be hosted on your site or a GitHub release; people open it with no warning. If notarization fails, `xcrun notarytool log <submission id> --keychain-profile pastey` says why.
