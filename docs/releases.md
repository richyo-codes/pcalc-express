# Tagged releases

Push a version tag such as `v1.2.3` to run all platform builds and publish a
GitHub Release with generated release notes. Tags containing a hyphen, such as
`v1.2.3-rc.1`, publish as prereleases.

```sh
git tag -a v1.2.3 -m 'pcalc express v1.2.3'
git push origin v1.2.3
```

The build workflow calls the separate release workflow after every platform job
succeeds. It attaches the Android APK, Linux GTK3 and GTK4 bundles, DEB and RPM
packages, both Flatpaks, Windows ZIP, macOS app archive, WebAssembly web ZIP, and
`SHA256SUMS`. Unix bundles are archived on the build host to preserve executable
permissions and symlinks. The macOS archive retains its `.app` directory.

All asset filenames use the triggering tag. These are the existing release-mode
builds; this workflow does not add signing or notarization. The web ZIP must be
served over HTTP; GitHub Pages deployment remains a separate workflow.

A failed build prevents publishing. Fix the build and rerun the tag workflow
(or dispatch the build workflow against the tag). Uploads happen to a draft,
which is published only after they succeed. Reruns can complete a draft; an
already published release is left unchanged. CI artifacts still expire after
seven days; published release assets are retained with the release.

The workflow uses the repository's `GITHUB_TOKEN` with `contents: write`; no
additional release token is required.

## Google Play bundle with a YubiKey

Build the unsigned release bundle from the repository root.

```sh
PCALC_PLAY_UNSIGNED=1 flutter build appbundle --release
```

With the existing upload YubiKey connected, run the repository helper from
an interactive terminal. Enter the PIV PIN and touch the key when prompted.

```sh
tools/sign_play_bundle.sh
```

The helper verifies the signature and upload certificate before replacing
`build/app/outputs/bundle/release/pcalc-express-play.aab`. Upload that file to
Play Console. Use `tools/sign_play_bundle.sh --check` to check the unsigned
bundle and local dependencies without accessing the YubiKey.

The signer uses the RSA-2048 key in PIV slot 9c and checks its certificate
against `~/.local/share/pcalc-play-signing/upload-certificate.pem`. Set
`PCALC_UPLOAD_CERT` to use another trusted copy of that upload certificate.
It uses `JAVA_HOME` or the Android Studio JDK at `~/android-studio/jbr`, and
the system Python with YubiKey Manager and cryptography installed.

For one-time setup, inspect the PIV card with `ykman piv info` and
`ykman piv keys info 9c`. Use slot `9c` only if the device explicitly
reports that it has no key there. If the card still uses factory credentials,
change the PIN and PUK interactively, then generate a PIN-protected management
key. Keep the new PIN and PUK in your password manager.

```sh
ykman piv access change-pin
ykman piv access change-puk
ykman piv access change-management-key --protect
ykman piv keys generate --algorithm RSA2048 --pin-policy always \
  --touch-policy always 9c pcalc-play-upload-public.pem
ykman piv certificates generate --subject 'CN=Richard Young' --valid-days 10000 \
  --no-update-chuid 9c pcalc-play-upload-public.pem
mkdir -p ~/.local/share/pcalc-play-signing
ykman piv certificates export 9c ~/.local/share/pcalc-play-signing/upload-certificate.pem
```
