# Pastey

Your own little media host. Upload a clip, a photo, a set of photos or a sound, get a short link like `clips.example.com/k7Qx2mP`, and paste it into a forum, Discord, Slack or a chat. The link unfurls into a playable video, and the page itself is a clean player that works well on phones.

It is self-hosted, so setting it up takes some technical skill (about 15 minutes on a typical PHP host, see [Install](#install-on-your-own-php-host)). It is built to run on ordinary **shared PHP hosting** (or any server with PHP and SQLite): no Docker, no background workers, no database server and no ffmpeg on the server.

## What it does

- **Upload from anywhere.** Drag and drop on a computer, tap to pick from your camera roll on a phone, or paste a file. Share videos straight to Pastey from your phone's share menu: on Android through the installed app, on iPhone through a small Shortcut.
- **Converts in your browser.** Phone videos (like iPhone HEVC `.mov`), `.webm`, `.mkv` and 4K clips are converted to a standard H.264 MP4 (up to 1080p) on your own device before upload, using the browser's built-in video encoder. Files that are already web-friendly MP4s are uploaded untouched. A thumbnail is made at the same time.
- **Reliable uploads.** Files go up in small pieces with automatic retries, so big videos get past hosting limits and flaky phone connections. Interrupted uploads resume where they stopped.
- **Photos, galleries, audio and files too.** JPEG, PNG, GIF, WebP and HEIC photos, MP3, M4A, AAC, WAV, FLAC and OGG audio, and PDF and ZIP files each get their own link and page. Pick several photos at once and they become **one gallery** with one link (a grid that opens into a full-screen viewer you can swipe through). See [Photos, audio and files](#photos-audio-and-files).
- **Short links and rich embeds.** Every video gets a 7-character link with OpenGraph and Twitter player tags (inline video in Discord, Slack, Telegram, X and most forums) plus oEmbed, and an iframe player at `/e/<id>`.
- **Only you can upload.** Uploading needs your password; watching only needs the link. Rename and delete videos from your library.

## Install on your own PHP host

Pastey is self-hosted, so you need a little technical skill: you'll upload files to a web host, edit a text file, and (ideally) run one command over SSH. Expect about 15 minutes on a typical PHP host. If you have never set up a website before, ask a technically minded friend to do this part once; afterwards everything happens from your phone or computer.

### What you need

- **A web host with PHP 8.1 or newer** and a domain or subdomain pointing at it (shared hosting, a VPS, or your own server all work).
- **PHP extensions:** `pdo_sqlite` (the database is a single SQLite file), `mbstring`, `fileinfo` and `gd`. Most hosts enable these by default. `gd` is optional but makes thumbnails and photo clean-up work on the server; `imagick` is used for HEIC if present.
- **Apache** (or a host that honours `.htaccess`) with `mod_rewrite`. On nginx or another server, see [Other web servers](#other-web-servers).
- **HTTPS.** Discord, X and others only show inline video for `https://` links, and iPhone Shortcuts and Home Screen apps expect it. Most hosts offer a free Let's Encrypt certificate.
- **Shell access (SSH)** is the easiest way to run setup. Without it you can still install by hand, see below.
- **Disk space** for your uploads. Videos are stored as ordinary files, so plan for how much you'll upload.

### Steps

1. **Create the site.** Add a domain or subdomain (for example `media.example.com`) in your host's control panel, choose PHP 8.1 or newer, and turn on HTTPS.
2. **Put the code in the site's web folder** (the "document root" the domain points to). With SSH and git:

   ```sh
   cd /path/to/your/web-folder      # must be empty
   git clone https://github.com/syntaxless/pastey.git .
   ```

   No git? Download the repository as a ZIP from GitHub and upload its contents with SFTP, keeping the hidden `.htaccess` files (`.htaccess`, `data/.htaccess`, `media/.htaccess`) and `.user.ini`. They matter for security and upload limits.

3. **Make sure `data/` and `media/` are writable** by the web server's PHP user. On most shared hosts they already are; if uploads fail with a "can't write" error, set both folders to permission `755` (or `775`, depending on your host).
4. **Create `config.php`.** Easiest, over SSH:

   ```sh
   php lib/setup.php
   ```

   It asks for your site address, a name and an upload password, and writes `config.php` with the password stored as a hash. Without SSH, copy `config.sample.php` to `config.php`, edit it (see [Settings](#settings)) and upload it. Put your password there as a hash: `php -r 'echo password_hash("your-password", PASSWORD_DEFAULT), "\n";'` on any computer with PHP.
5. **Check the upload limits** (next section) so big videos get through.
6. **Open the site,** sign in with your password and upload a video. That is also your "first sign-in": there are no user accounts, just the one password in `config.php`. Under **Settings** you'll then find the upload address and key used by the iPhone shortcuts and Mac app.

To update later, run `git pull` in the site folder (or upload the new files over the old ones). `config.php`, `data/` (the database) and `media/` (your files) are never part of the repository, so updates don't touch them.

### Upload size limits

Browser uploads go up in small pieces (8 MB by default, shrinking automatically if the host refuses), so they work even on hosts with low limits. The iPhone shortcut and Mac app send a whole file in one request, so for those PHP must allow big requests:

| Setting | Suggested value |
| --- | --- |
| `upload_max_filesize` | `1024M` |
| `post_max_size` | `1024M` |
| `max_execution_time` | `120` |
| `max_input_time` | `900` |
| `memory_limit` | `128M` or more |

The repository ships a `.user.ini` with these values, which works on hosts running PHP as CGI/FastCGI (most shared hosting) and is picked up within a few minutes. If your limits don't change, set them where your host allows: the control panel's PHP settings, your own `php.ini`, `php_value` lines in `.htaccess` (only for Apache with mod_php), or the FPM pool config on a VPS. Check the result with `php -i | grep -E 'upload_max|post_max'` over SSH. If your host caps requests lower, the shortcuts can only send files up to that size (pick a smaller video size in the shortcut); browser uploads still work at any size.

### Other web servers

The `.htaccess` files do three jobs: short links (`/k7Qx2mP` serves `watch.php?id=…`, `/e/<id>` serves `embed.php`, `/oembed` serves `oembed.php`), blocking `config.php`, `lib/` and `data/` from the web, and restricting `media/` to safe file types. On nginx or Caddy you must reproduce these yourself: `router.php` shows the rules in PHP form, and `media/.htaccess` lists the allowed file types. Never let the web server run PHP from `media/` or serve `data/`.

<details>
<summary>Worked example: DreamHost</summary>

On DreamHost shared (or VPS) hosting, with PHP 8.2 or newer:

1. In the panel go to *Websites → Add Website*, add a domain or subdomain such as `media.example.com`, and choose PHP 8.2 or newer.
2. Under *Websites → Secure Certificates*, add the free Let's Encrypt certificate.
3. Enable SSH: *Websites → Manage Websites → (your site) → Manage → SFTP Users & Files*, edit the user and set it to *SSH*.
4. SSH in. DreamHost puts placeholder files in new site folders, so move them aside first:

   ```sh
   cd ~/media.example.com
   mkdir -p ~/media-old && mv ./* ./.[!.]* ~/media-old/ 2>/dev/null
   git clone https://github.com/syntaxless/pastey.git .
   php lib/setup.php
   ```

The bundled `.user.ini` is already tuned for DreamHost's FastCGI PHP, so no limit changes are needed there.

</details>

### Optional: deploy automatically on every push

If you fork the repository and host over SSH, the workflow in `.github/workflows/deploy.yml` copies the code to your server whenever `main` changes. It skips itself until you add these secrets in GitHub (*Settings → Secrets and variables → Actions*):

| Secret | Value |
| --- | --- |
| `DH_HOST` | Your server's host name (or your domain). The `DH_` prefix is historical; any SSH host works |
| `DH_USER` | Your SSH user |
| `DH_PATH` | The site folder, e.g. `/home/youruser/media.example.com` |
| `DH_SSH_KEY` | A private SSH key. Make one with `ssh-keygen -t ed25519 -f pastey-deploy -N ""`, put the contents of `pastey-deploy.pub` on its own line in `~/.ssh/authorized_keys` on the server, and paste the contents of `pastey-deploy` here |

You still run `php lib/setup.php` on the server once.

### Moving to a new address

Nothing in the database or the video files contains the site's address: every link is built from `base_url` in `config.php`. So moving to a new domain is "copy the folder, change one line, redirect the old address", and the old site keeps working until the new one is ready.

1. **Add the new site** in your host's control panel (e.g. `media.example.com`, same PHP version and same SSH user) with an HTTPS certificate. Don't delete the old site.
2. **Copy everything,** including the database and videos. If your host put placeholder files in the new folder, move them out first. `-a` keeps permissions and the hidden `.htaccess` files:

   ```sh
   cp -a ~/clips.example.com/. ~/media.example.com/
   ```

3. **Point it at the new address:** in `~/media.example.com/config.php` set `'base_url' => 'https://media.example.com'`. Open the new address, sign in and play a video.
4. **Switch over.** Bring across anything uploaded since step 2, then move the old folder aside as a backup and leave only a redirect in its place, so links you already shared keep working:

   ```sh
   rsync -a ~/clips.example.com/data/ ~/media.example.com/data/
   rsync -a ~/clips.example.com/media/ ~/media.example.com/media/
   mv ~/clips.example.com ~/clips.example.com-backup
   mkdir ~/clips.example.com
   cp -a ~/clips.example.com-backup/.well-known ~/clips.example.com/ 2>/dev/null
   cat > ~/clips.example.com/.htaccess <<'HT'
   RewriteEngine On
   RewriteRule ^\.well-known/ - [L]
   # 308 keeps uploads from a not-yet-updated iPhone shortcut working (POST stays POST)
   RewriteRule ^share\.php$ https://media.example.com/share.php [R=308,L,QSA]
   RewriteRule ^(.*)$ https://media.example.com/$1 [R=301,L,QSA]
   HT
   ```

   Keep the old site in your host's panel so the redirect keeps answering. Once the new site has worked for a while, you can delete `~/clips.example.com-backup`.
5. **Update the rest:**
   - *Auto-deploy (if you use it):* change the `DH_PATH` secret (and `DH_HOST` if it was the old domain) to the new folder.
   - *iPhone shortcut:* copy the new address from **Settings** and paste it into *Get Contents of URL*. The secret key stays the same, only the domain changes.
   - *Home Screen app:* an installed app belongs to its address, so delete the old icon and add the new address to the Home Screen again.
   - *Sign-in:* you'll need to sign in once on the new address.

## Using it from your phone

- **iPhone:** open the site in Safari, tap *Share → Add to Home Screen*. Pastey then opens like an app. Tap the upload box to pick a video from Photos. After upload the link is ready to copy or send with the *Share* button.
- **iPhone share menu, quick way:** on your iPhone open [Pastey Videos](https://www.icloud.com/shortcuts/72a75e6a08954bcca669758b80eb7b2c) and [Pastey Photos](https://www.icloud.com/shortcuts/eb846ac8f1754313a39774a1eb304b2e) and tap *Set Up Shortcut*. When asked, paste the *Upload address* from your own Pastey **Settings** page (the whole address, ending in `share.php?key=…`), then *Add Shortcut*. In the share sheet, *Edit Actions…* lets you pin them to Favorites. The links are the same for everyone and carry no key; the manual steps below build the same shortcuts by hand.
- **iPhone share menu:** Safari can't add itself to the share menu, so a Shortcut does it. Sign in to Pastey, tap **Settings** (next to *Sign out*) and copy the *Upload address*. Then, on the iPhone:
  1. In the **Shortcuts** app tap **+** and name it *Pastey*.
  2. Open its details (ⓘ), turn on **Show in Share Sheet**, and set it to receive **Media** only.
  3. Add **Encode Media** from the action search. Its input must show a blue **Shortcut Input** chip (tap the grey *Media* and pick Shortcut Input if not). Under the **>** set Size to **1920×1080** (not HEVC). This makes an H.264 MP4 that plays everywhere.
  4. Add **Get Contents of URL** and paste the copied address. Under the **>** choose Method **POST**, Request Body **Form**, tap **Add new field → File**, type `video` as the key, then tap the value and pick **Encoded Media** from the bar above the keyboard. The row must show a blue *Encoded Media* chip; a blank or grey value sends an empty form.
  5. Add **Copy to Clipboard** (*Contents of URL*) and **Show Notification** (*Contents of URL*).

  Test it from Photos (open a video → Share → *Pastey*), not from inside the Shortcuts app, which has no video to send. When it works, the link is on your clipboard as the notification appears. When it doesn't, the notification starts with "Pastey:" and says what the server received.

  The address contains a secret key; *Make a new key* on the Settings page turns the old one off (paste the new address into the shortcut). The video goes up in one request, so it is limited by `upload_max_filesize` in `.user.ini` (1 GB); choose 1280×720 in step 3 for long clips. The thumbnail is made the next time you open your library.
- **iPhone share menu for photos:** the video shortcut above stays as it is. For photos make a second one, so several photos shared at once become one gallery:
  1. In **Shortcuts** tap **+** and name it *Pastey Photos*. In its details (ⓘ) turn on **Show in Share Sheet** and set it to receive **Images** only.
  2. Add **Date** (it gives *Current Date*). This marks the photos of one share as belonging together.
  3. Add **Repeat with Each** and set it to *Shortcut Input*.
  4. Inside the repeat, add **Convert Image**: input *Repeat Item*, format **JPEG**, and under **>** turn **Preserve Metadata** off. (This makes HEIC photos viewable everywhere and leaves their location behind.)
  5. Inside the repeat, add **Get Contents of URL** with the same address as the video shortcut. Method **POST**, Request Body **Form**, add a **File** field named `file` set to *Converted Image*, and a **Text** field named `group` set to the *Date* from step 2.
  6. After *End Repeat*, add **Get Item from List** (*Last Item* of *Repeat Results*), then **Copy to Clipboard** and **Show Notification** with that item.

  Share one or more photos from Photos to *Pastey Photos*. One photo gets its own link; two or more become a gallery, and the gallery's link ends up on your clipboard. Sending several files in one request also makes a gallery, and any file type Pastey takes works through either shortcut.
- **Android:** open the site in Chrome, tap the menu → *Add to Home screen* (or *Install app*). Pastey then shows up in the share sheet: share videos, photos or audio to Pastey and they upload straight away (several photos make a gallery).
- Keep the page open while a video converts and uploads. The screen is kept awake automatically where the browser allows it. If you lock the phone or switch apps anyway, the upload pauses and continues from the last piece when you come back (a conversion starts over by itself). Even if the phone reloads the page, the upload picks up again the next time you open Pastey.

## Mac menu bar app

**Ready-to-run download: coming soon** (a notarized `Pastey.app` zip on the [GitHub Releases page](https://github.com/syntaxless/pastey/releases)). The repository itself contains only the app's source in `macos/`, not a built app, so until the release exists you build it yourself with the steps below. The app is optional and separate from the server install above.

A small native app for macOS 12+ that sits in the menu bar. Drop files on its icon (or click it and choose *Upload Files…*) and they upload in the background; the link is copied to the clipboard and a notification appears. Several photos dropped together become a gallery. It uses the same upload key as the iPhone shortcuts.

**Easiest:** download [Pastey-notarized.zip](https://github.com/syntaxless/pastey/releases/latest/download/Pastey-notarized.zip) (signed and notarized by Apple, runs on Apple silicon and Intel), unzip it, drag Pastey to `/Applications` and open it. Then do step 4 below to paste your address.

Or build it yourself:

1. Install Xcode or the Command Line Tools (`xcode-select --install`).
2. In Terminal: `./macos/build.sh`. This makes `macos/build/Pastey.app`.
3. Copy it to `/Applications` and open it (the first time, right-click → *Open*, because it is signed only for your own Mac).
4. In Pastey on the web, sign in, tap **Settings** and copy the shortcut address. Paste it into the app's settings window, which opens by itself on first launch. The key is stored in your Keychain. *Make a new key* on the site turns it off; paste the new address again.

To make a notarized download that opens on any Mac without warnings, see [macos/APP_STORE.md](macos/APP_STORE.md) (the Mac App Store part there is optional and not used).

To start it at login, add it under System Settings → General → Login Items. Uploads go up in one request, so the 1 GB `upload_max_filesize` limit applies, the same as for the iPhone shortcut.


## Photos, audio and files

- **What is accepted.** Videos (converted as above), photos (JPEG, PNG, GIF, WebP, AVIF, HEIC), audio (MP3, M4A, AAC, WAV, FLAC, OGG) and PDF and ZIP files. The type is decided from the file's contents, never its name, and files are stored under a name Pastey picks (`media/<id>.<ext>`). `media/.htaccess` serves only those names and types, so an uploaded script or web page can never run or be served from your site.
- **Your location stays private.** Photos from phones carry where they were taken. Pastey removes that (and the camera details) from JPEGs as they arrive, without re-compressing them; the rotation and colour profile are kept. HEIC photos are redrawn as JPEG, which drops it too.
- **HEIC.** iPhone photos picked in Safari usually arrive as JPEG already. A HEIC that does arrive is turned into JPEG in your browser before upload, or on the server if its ImageMagick can read HEIC. If neither can, the photo waits, not publicly visible, until you next open your library in Safari on the iPhone, which converts it.
- **Galleries.** Two or more photos picked or shared together make a gallery. Its link previews as the first photo; each photo also has its own page. Deleting a gallery deletes its photos. Videos and audio picked along with photos still get their own links.
- **Limits.** Everything uses the same `max_upload_mb` limit as videos. Thumbnails are made by the server (PHP GD) where it can, otherwise by your browser the next time you open your library, the same as for videos from the iPhone shortcut.
- **Existing links.** Old video links, embeds and files are untouched. The database gains a few columns automatically on the first visit after updating (no manual step).

## Browser support for conversion

Conversion uses WebCodecs, available in current Chrome, Edge, Safari (16.4+, including iPhone) and Firefox (130+). A browser that can't decode the source format (for example HEVC on some Linux desktop browsers) shows a clear error; already-compatible MP4s always upload as-is.

## Settings

All in `config.php`:

| Key | Default | Meaning |
| --- | --- | --- |
| `site_name` | `Pastey` | Name in the header, page titles and embeds |
| `base_url` | auto | Public address, e.g. `https://clips.example.com` |
| `password` | | Upload password (plain or `password_hash` output) |
| `max_upload_mb` | `2048` | Largest upload after conversion |
| `chunk_mb` | `8` | Upload piece size; shrinks automatically if the host refuses |
| `max_dimension` | `1920` | Longest side of converted video in pixels (1920 = 1080p) |

To change the app name on phones' home screens, also edit `name` and `short_name` in `manifest.webmanifest`.

## Running locally

```sh
cp config.sample.php config.php   # set a password
php -S localhost:8080 router.php
```

`router.php` mirrors the `.htaccess` rules for PHP's built-in server.

## How it's put together

| Path | What |
| --- | --- |
| `index.php` | Sign-in, upload area and your library |
| `lib/media.php` | Accepted file types, photo clean-up, thumbnails, galleries |
| `assets/gallery.js` | Full-screen photo viewer on gallery pages |
| `api.php` | Upload (init, chunk, status, finish), thumbnails, rename and delete; needs sign-in |
| `share.php` | One-request upload with the secret key, used by the iPhone shortcut |
| `settings.php` | Shows the upload address (iPhone shortcuts and Mac app) and makes a new key; needs sign-in |
| `watch.php` | Public page (video, photo, gallery, audio or file) with OpenGraph / Twitter / oEmbed tags |
| `embed.php` | Bare player for iframes (`/e/<id>`) |
| `oembed.php` | oEmbed JSON endpoint (`/oembed?url=…`) |
| `assets/upload.js` | In-browser conversion, thumbnail and chunked upload |
| `sw.js`, `manifest.webmanifest` | Home-screen install and Android share target |
| `data/` | SQLite database, sessions, partial uploads (blocked from the web) |
| `media/` | Finished `<id>.<ext>` files and `<id>.jpg` / `<id>_t.jpg` thumbnails, served directly by Apache |

Video conversion uses [Mediabunny](https://mediabunny.dev) (MPL-2.0), vendored in `assets/vendor/`.
