# SKY Support

**SKY Support** is the remote-support client of [SKY](https://sky.bg) (Bulgaria), used by SKY technicians
to help customers on Windows and Android. It is a fork of [RustDesk](https://github.com/rustdesk/rustdesk)
1.5.0 and is licensed, like RustDesk, under the **GNU AGPL-3.0** (see `LICENCE`).

This repository is the complete corresponding source of the SKY Support binaries distributed at
<https://zapper.sky.bg/softuer>. Our changes live on the `sky` branch and are listed below; everything else
is upstream RustDesk. RustDesk is a trademark of Purslane Tech Pte. Ltd.; SKY Support is not affiliated with
or endorsed by them.

## What we changed (branch `sky`)

- Built-in server: `libs/hbb_common/src/config.rs` (`RENDEZVOUS_SERVERS`, `RS_PUB_KEY`,
  `DEFAULT_API_SERVER`), `src/common.rs` (`get_api_server_`). The submodule `libs/hbb_common` points to
  our fork <https://github.com/skycobg/hbb_common>.
- Branding: app name `SKY-Support` (technical: files, pipes, services, uri scheme) with the display name
  `SKY Support` (`APP_DISPLAY_NAME` in `libs/hbb_common/src/config.rs`, `get_app_display_name()` in
  `src/common.rs`, shown in title bars and substituted for "RustDesk" in all translated texts by `src/lang.rs`),
  Android package `bg.sky.support`, icons in `res/`, `flutter/assets/`, `flutter/android/.../mipmap-*`,
  Windows resource strings.
- `--noinstall` (upstream flag: run portable, never install) additionally hides the "Install" card and
  buttons (`src/core_main.rs`). The SKY Zapper desktop app starts SKY Support with it.
- Monitor layout per peer (desktop): `flutter/lib/common/sky_display_layout.dart` remembers on which local
  screen each remote display was shown (per set of local screens) and restores it on the next connection.
  Recorded when a session is established and on every window move/resize/fullscreen; a display switched away
  from is forgotten; windows the user closes get a "closed at" time, so a window closed long before the end
  of the session stays closed while the ones closed together at the end come back. Thin hooks in `model.dart`
  (`handlePeerInfo`), `tabbar_widget.dart` (`_saveFrame`), `remote_tab_page.dart`, `remote_page.dart`
  (`dispose`), `common.dart` (`openMonitorInTheSameTab`, exact frame through `screen_rect.f`),
  `multi_window_manager.dart`, `desktop_home_page.dart`; `src/ui_interface.rs` serializes
  `set_peer_flutter_option` (several windows write the same peer file).
- Automatic updates from our server: `src/sky_update.rs` reads `SKY_UPDATE_INFO_URL`
  (`https://zapper.sky.bg/support/version.json`, written by our release script), compares the version with
  `crate::VERSION`, downloads the signed exe, verifies its sha256 and hands it to the upstream `--update`
  path; hooked into `src/updater.rs` (installed Windows clients, service process) and on by default
  (`apply_defaults()` in `core_main`). The service looks 30 s after it starts and then daily, and also when
  the app asks: every time the app's window starts (upstream's start-up check, which asked rustdesk.com, now
  asks the service over IPC: `sky-check-update`) and from "Check for updates" in About, which also shows the
  version on our server; such a check waits a minute after the last one, not ten. It installs only while no
  session is open, then brings the tray and the window back. Our versions are `<upstream>-<n>` (1.5.0-2, …, n ≤ 9) in `Cargo.toml`
  and `Cargo.lock`; the registry DWORD `VersionBuild` takes the number before the dash (`src/platform/windows.rs`).
- Our own server, not the public one: `using_public_server()` returns false (`src/common.rs`), so there is no
  "set up your own server" tip, no cap on custom image quality and the direct-connection options are shown.
- Audit records to our API server (lejianwen/rustdesk-api): its `{"code":0,...}` answer counts as success
  (`src/server/connection.rs`); before, every record was posted three times.
- A note at the end of each session is asked for by default (`allow-ask-for-note`, `apply_defaults()` in
  `src/sky_update.rs`); our API server keeps it with the connection log.
- The window is not locked for the person connected remotely: `allow-remote-config-modification` is on by
  default (`apply_defaults()`); upstream darkens the main window and the settings and takes no clicks. Settings,
  Security turns it off. Options that are on by default are stored as `N` when turned off (`kOptionsOnByDefault`).
- iPhone: our name, icon, bundle id `bg.sky.support`, team and link scheme `sky-support` (`flutter/ios`). iOS lets the app
  control other devices only; an iPhone itself cannot be controlled. iOS 15 or later (the oldest Xcode 27 builds for);
  no push and WiFi entitlements, the app does not use them.
- About: links to this source code and to sky.bg instead of rustdesk.com (desktop and mobile settings); the
  install page links to our licence.
- Windows app list: the shown name `SKY Support` and the publisher `SKY COMPANY EOOD` (`src/platform/windows.rs`,
  also written on update). The portable exe's Details carry our names (`libs/portable/Cargo.toml`) and our
  version (`SKY_VERSION` in `libs/portable/build.rs`).
- macOS: the bundle is `SKY-Support.app` (the Rust side expects `/Applications/<APP_NAME>.app`), bundle id
  `bg.sky.support`, shown name `SKY Support`, URL scheme `sky-support`, our icon (`flutter/macos/...`, `build.py`).
  Built unsigned (ad-hoc signed, not notarized) until SKY has an Apple Developer ID.
- Android and macOS (Apple Silicon) look at the same `version.json` when the app starts, then once a day, and from
  "Check for updates" (`flutter/lib/common/sky_update.dart`). A newer version shows a notice with a button: Android
  downloads the apk, checks its sha256 and opens the system installer (`SkyFileProvider`, `sky_install_apk`); macOS
  opens the dmg's address. The `macos` entry is added when the dmg is uploaded.
- IDs: a custom ID ("Change ID", `--set-id`) is 6 to 30 of a-z, A-Z, 0-9, `-` and `_` in any order, so only
  digits or only letters too; upstream asks for a letter first and at most 16 (`is_valid_custom_id` in `libs/hbb_common/src/lib.rs`,
  the rules of `changeIdDialog` in `flutter/lib/common/widgets/dialog.dart`, the `id_change_tip` text). Our server
  checks the same: <https://github.com/skycobg/rustdesk-server>. The home page shows the whole ID, with a smaller
  font and then on more lines (`flutter/lib/common/widgets/sky_id_field.dart`).
- The computer cards and tiles fill the row to the window's edge (`flutter/lib/common/widgets/sky_card_width.dart`;
  upstream: 220 px each). Changing an ID or a name starts with the current one instead of an empty field.
- Peer menu as in Radmin (`flutter/lib/common/widgets/peer_card.dart`): a right click on a computer opens
  its menu where the pointer is (upstream only has the "more" button); it starts with "Full Control" and
  "View only", the mode of that connection. A double click starts in the default mode (Settings, View
  mode), so a "View only" from before does not stick to the computer (upstream keeps it per peer). The
  mode goes to the peer's config before the session starts (`main_set_peer_view_only` in
  `src/flutter_ffi.rs`).
- Logged in to our API server, connecting timed out ("Failed to secure tcp: deadline has elapsed"): the
  client sends the API access token to the rendezvous server only after a key exchange that our hbbs (OSS)
  does not do, and hbbs has no use for the token. So it is not sent (`io_loop` in
  `src/ui_session_interface.rs`) and the rendezvous goes as for a client not logged in; the token stays
  with the API server. Known limit: switching sides needs the same exchange.
- Help requests (`src/sky_help.rs`, `flutter/lib/common/sky_help.dart`; the server side is our rustdesk-api,
  `/api/sky/help`): the customer phones SKY and presses "Start remote help"; SKY Support sends its ID, its
  one-time password and rows about the computer (name and user, OS, CPU, memory, Wi-Fi network, local IP,
  version) plus what the program that started it passed, keeps telling the server it is still waiting and
  what its password is, and a technician who is logged in accepts the request and connects with no digits
  or questions (the one-time password changes as soon as it has let him in, which also tells the server
  that he is in). Started as `--sky-help <file>` by the SKY Zapper app (the file must be a
  `sky-help-*.json` straight in the user's temp folder; it is read once and deleted), or by the link
  `sky-support://sky-help?f=<path in hex>` (a second start while SKY Support is open: `send_to_running`) or
  `?d=<base64url JSON>` (Android, from the SKY Zapper app; Windows and macOS, from a browser: the "SKY
  Support" button of the SKY Zapper cloud opens the link, the installed SKY Support starts, or the open one
  gets it from the runner as any other link; on Windows `take_link` lets that start run as a plain one).
  The data in `d=` is taken only if it is at most 64 KB and a JSON object with a `product`; otherwise the
  window opens without it (`skyHelpLinkData`). Only the installed SKY Support registers the
  `sky-support://` scheme on Windows, the portable copy (`--noinstall`) does not. Technicians see the requests at the top of the
  connection page (desktop and mobile): the main window comes to the front with a sound when a new one
  arrives, "Accept" connects. The phones shown to the customer come from the server.
- `--connect <id>` to an open SKY Support: the main window's title is the display name ("SKY Support"),
  so `core_main_invoke_new_connection` looks for that (it looked for "SKY-Support", found nothing, and the
  open SKY Support never got the connection).
- Address book: a "+" (Add ID) next to search/refresh and right after the address book tab icon; the
  address books are a list, one under another, instead of a drop-down; "My address book" shows the
  owner's own name from the server (`sky_name` of `/api/ab/personal`).
- Permanent password: at least 6 characters (upstream: 8); a digit, an uppercase and a lowercase letter
  are still asked for (`setPasswordDialog` in `flutter/lib/desktop/pages/desktop_home_page.dart`).
- Windows service, session changes: when the session changed twice within a second (an RDP login over
  another user's console), the Close for the server came before the server had opened its IPC and was
  lost; the server stayed in the old session and, since the IPC authorization of 1.5.1, the user's window
  got no one-time password and "Failed" on setting a password. The service now closes a server that is
  not in the session it serves, on every tick until it is gone (`sky_close_server_in_other_session` in
  `src/platform/windows.rs`).
- Displays while somebody is connected (Windows, installed): Settings, Security has "Displays while
  somebody is connected" (Off, 2, 3, 4; option `sky-displays-on-connection`). When a remote session starts,
  the computer plugs in as many virtual displays (the upstream Amyuni driver, at most 4) as it lacks to
  reach that number, for whoever connects, and plugs them out one by one after the last session (upstream
  sends all its plug-outs at once and the driver drops some)
  (`src/sky_virtual_displays.rs`, two hooks in `AuthedConnID` in `src/server/connection.rs`,
  `skyDisplaysOnConnection` in `flutter/lib/desktop/pages/desktop_setting_page.dart`).
- Microsoft Store build (Windows): `--features store` leaves out the remote printer and the virtual
  displays, so the binary has no code that installs a driver (the Store refuses products with drivers
  that are not Microsoft's, policy 10.2.4.2). The calls into `remote_printer` go through
  `src/sky_store.rs`; `virtual_display_manager` has empty `rustdesk_idd`/`amyuni_idd` modules for it;
  the printer and display settings are hidden; the Store build updates itself only from `windows_store`
  in the version info. The Store package also drops `dylib_virtual_display.dll`, the printer driver
  and `usbmmidd_v2`. Only `librustdesk.dll` differs from the build for the site. Since 1.5.1-5 the Store
  build has not even the command line switches for drivers (`--install-idd`, `--uninstall-amyuni-idd`,
  `--install-remote-printer`, `--uninstall-remote-printer`, `--uninstall-cert`, in
  `sky_store::handle_driver_cli`), its install, update and uninstall scripts do not call them, and it
  does not build `windows_delete_test_cert.cc` (the Store refused 1.5.1-3 as well, with no driver code left).
- Wrong password in a shared address book: upstream sends the book's password on every connection, so a
  password typed after a refusal with "Remember password" was saved but never used. The refused one is now
  marked in the peer's options and the remembered one is used until the book's password changes
  (`OPTION_REFUSED_AB_PASSWORD` in `src/client.rs`).
- Controlled Windows computer without a mouse: Windows hides the cursor there except while a window is
  resized, so the controlling side kept the resize arrow for good. The normal arrow is reported while the
  cursor is hidden for lack of a mouse (`get_cursor` in `src/platform/windows.rs`).
- Address books: the user can arrange the computers, by dragging them with the mouse or with "Move to top/up/down"
  in the computer's menu (phones, keyboard, screen readers); "Manual order" in "Sort by". The order is the
  same for everybody who sees the book, is changed by those who may change the book, and is kept by our API server
  (`flutter/lib/common/sky_ab_order.dart`, `common/widgets/sky_ab_drag.dart`, `ab_model.dart`).
- Build: `.github/workflows/sky-build.yml` builds Windows x64, Android arm64 and macOS (arm64 and Intel) with
  GitHub Actions; a manual run can be limited to `win-android` or `macos`.

Only the public key of our server is embedded; private keys and credentials are never in this repository.

Builds: GitHub Actions workflow `sky-build.yml` (manual run or tag `sky-*`).
