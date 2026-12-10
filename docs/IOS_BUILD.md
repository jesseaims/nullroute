# iOS build and sideloading (Windows, free Apple ID)

> Last verified: 2026-12-10. Third-party tools change often: when a step here disagrees with a
> tool's official docs, trust the official docs and open an issue to update this page.

## 1. How the build works

`.github/workflows/ios-unsigned.yml` runs on a GitHub-hosted macOS runner
and produces an **unsigned** `.ipa`. No Apple account, certificate or secret is involved.

The repository is **public**, so standard GitHub-hosted runners (macOS included) cost no Actions
minutes. The iOS workflow still runs only on demand (and on `v*` tags), not on every push.
Artifacts of a public repository can be downloaded by any signed-in GitHub user.

1. Installs the Godot version pinned in `.godot-version` and its iOS export template, verifying
   both against the release's `SHA512-SUMS.txt` (`tools/ci/install_godot.sh`).
2. Writes the short git SHA into `project.godot` (`nullroute/build/commit`), shown in the app.
3. Builds the `NullrouteNative` extension for local notifications and alternate icons
   (`tools/ci/build_native.sh`, see `docs/ARCHITECTURE.md`): an arm64 iOS library the exporter
   embeds as a framework. Then imports the project.
4. Generates the icons (`tools/gen_icons.gd`, after the import because it uses the game's
   classes; the step fails unless the script reports "done") and imports them: the procedural
   app icon (a local, git-ignored `assets/icons/source/icon_source.(png|jpg)` is used instead if
   present; never commit one), from which the exporter derives every iOS icon size, and the
   alternate icons.
5. Exports the Xcode project only (`application/export_project_only=true`). The exporter refuses
   an empty Team ID, so the preset uses the placeholder `ABCDE12345`; the signing tool re-signs.
6. Adds the alternate home-screen icons to the exported asset catalog
   (`tools/ci/add_alt_icons.sh`), then `xcodebuild archive` with code signing disabled (and the
   icon names in `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`); checks that the archived
   `Info.plist` declares them and zips `Payload/<App>.app` into
   `nullroute-<version>-<sha>-unsigned.ipa`, plus a `.sha256` file.
7. Uploads both as the `nullroute-ios-unsigned` artifact (kept 14 days). On `v*` tags, a separate
   job attaches them to a GitHub Release.

Trigger it manually: GitHub → **Actions** → **iOS unsigned IPA** → **Run workflow**.

**Debug build (testing only).** Tick **Debug build** in the Run workflow form (or
`gh workflow run "iOS unsigned IPA" --ref main -f debug=true`). It exports with Godot's debug
library, so the DIAG debug tools (+500 credits, time warp, …) are available on the iPhone. The
file is `nullroute-<version>-<sha>-debug-unsigned.ipa` in the `nullroute-ios-unsigned-debug`
artifact. Tag builds are always release builds; never publish a debug IPA. Installing it over the
release build keeps the same bundle ID and save data, so debug cheats affect your real save:
export it first if you want to keep it clean.

### Releasing a version

1. Set `config/version` in `project.godot` (for example `0.2.0`).
2. Move the `[Unreleased]` entries of `CHANGELOG.md` into a `## [0.2.0] - <date>` section and
   update the compare links at the bottom.
3. Run the tests, commit, push, and wait for CI to pass.
4. Tag and push: `git tag -a v0.2.0 -m "NULLROUTE 0.2.0"` then `git push origin v0.2.0`.

The workflow refuses a tag that does not match `config/version` or has no CHANGELOG section. It
builds the release IPA and creates the GitHub Release, with that CHANGELOG section as its notes
(`tools/ci/release_notes.sh`). A release is permanent and public: double-check before tagging.

## 2. One-time setup on Windows

1. **Apple ID.** A free Apple ID works. A **separate free Apple ID just for sideloading** is
   recommended so your main account's password never goes into a third-party tool. Using your main
   Apple ID also works; it is your call. Either way you need two-factor authentication enabled.
2. **iTunes and iCloud from Apple's website, not the Microsoft Store.** Sideloadly needs the
   standalone installers. If you have the Microsoft Store versions, uninstall them first. Follow the
   current instructions on <https://sideloadly.io> (download links are there).
3. **Install Sideloadly** from <https://sideloadly.io> only. Its FAQ: <https://sideloadly.io/faq>.

## 3. Installing a build

1. Download the `.ipa` and its `.sha256` from the
   [Releases](https://github.com/jesseaims/nullroute/releases) page (published versions), or the
   artifact of a workflow run (a `.zip` containing both; test builds).
   Optional: check the hash in PowerShell with `Get-FileHash <file>.ipa -Algorithm SHA256`.
2. **Back up your save first** if a previous version is installed (Settings → Export save, from
   Phase 4 on). Reinstalling normally keeps data, but it is not guaranteed.
3. Connect the iPhone by USB, unlock it, tap **Trust this computer**.
4. Open Sideloadly, drag in the `.ipa`, enter your Apple ID, click **Start**. Enter the 2FA code
   if asked. Do not change the bundle ID between installs, or iOS treats it as a different app
   (and the old app's data stays with the old app).
5. **Developer Mode** (iOS 16+). It is normal that you do not see it yet: the toggle appears in
   **Settings → Privacy & Security → Developer Mode** only after the first sideload attempt. Turn it
   on, let the phone restart, and confirm.
6. **Trust the developer profile:** Settings → General → **VPN & Device Management** → your
   Apple ID → **Trust**.
7. Launch NULLROUTE.

## 4. Living with a free Apple ID

- **7-day expiry:** the app stops launching 7 days after signing. Re-sign and reinstall with
  Sideloadly before then (same Apple ID, same `.ipa` or a newer one). Your data normally survives.
- **3-app limit:** a free Apple ID can have at most 3 sideloaded apps active on a device.
- **10 App IDs per 7 days:** each new bundle ID consumes one. Keep the same bundle ID.
- **Backup before refresh:** export your save (Settings → Export save) before reinstalling. The
  save folder is also visible in the **Files** app (On My iPhone → NULLROUTE), because the preset
  enables `user_data/accessible_from_files_app`.

## 5. Alternative: SideStore (on-device refresh)

[SideStore](https://sidestore.io) refreshes apps from the phone itself, so you do not need the
PC every week. Setup still needs a computer once (currently via
[iloader](https://github.com/nab138/iloader)) to create a pairing file. Refreshes go through a
local VPN app (LocalDevVPN) that makes the phone talk to itself as if it were a computer. It works,
but it is fragile: iOS updates or a device reset can invalidate the pairing file, and you have to
redo the setup. Follow the official SideStore docs; do not use old guides.

## 6. Troubleshooting

| Symptom | Things to try |
|---|---|
| Sideloadly does not see the phone | Unlock the phone, re-plug, accept "Trust"; make sure iTunes is the Apple-website version. |
| "Untrusted Developer" on launch | Trust the profile (section 3, step 6). |
| App opens then closes immediately | Developer Mode is off, or the 7-day signature expired: re-sign. |
| "Maximum number of apps" error | Remove another sideloaded app (3-app limit). |
| Login / 2FA errors in Sideloadly | Check Sideloadly's FAQ; Apple occasionally changes its login flow. |
| Workflow fails at "Export Xcode project" | Open the job log; usually a missing export template or a preset option renamed in a new Godot version. |
| Workflow fails at "Archive without signing" | Check the Xcode version printed in the log against Godot's iOS requirements for the pinned version. |

For anything else, report it with the **Diagnostics** screen's "Copy diagnostics" output (Phase 4).
