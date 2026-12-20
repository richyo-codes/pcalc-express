#!/usr/bin/env bash
set -euo pipefail
umask 077
export LC_ALL=C

tools_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
release_dir="$tools_dir/../build/app/outputs/bundle/release"
bundle="$release_dir/app-release.aab"
signed="$release_dir/pcalc-express-play.aab"
jdk=${JAVA_HOME:-"$HOME/android-studio/jbr"}
certificate=${PCALC_UPLOAD_CERT:-"$HOME/.local/share/pcalc-play-signing/upload-certificate.pem"}

case "${1:-}" in
  --help) echo 'Usage: sign_play_bundle.sh [--check]'; exit 0 ;;
  --check|'') ;;
  *) echo 'Usage: sign_play_bundle.sh [--check]' >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || exit 2
for binary in java jarsigner keytool; do
  [[ -x "$jdk/bin/$binary" ]] || { echo "Set JAVA_HOME to a JDK containing $binary." >&2; exit 1; }
done
[[ -r "$bundle" ]] || { echo "Missing unsigned release bundle: $bundle" >&2; exit 1; }
[[ -r "$certificate" ]] || { echo "Missing trusted upload certificate: $certificate" >&2; exit 1; }
/usr/bin/python3 -c 'from ykman.device import list_all_devices; from yubikit.piv import PivSession; from cryptography import x509'
verification=$("$jdk/bin/jarsigner" -verify "$bundle")
[[ "$verification" == *'jar is unsigned.'* ]] || { echo 'Expected an unsigned release bundle.' >&2; exit 1; }
sha256sum "$bundle"
expected=$("$jdk/bin/keytool" -printcert -file "$certificate" | awk '$1 == "SHA256:" {print $2}')
[[ -n "$expected" ]] || { echo 'Cannot read upload certificate fingerprint.' >&2; exit 1; }
echo "Upload certificate SHA-256: $expected"
[[ "${1:-}" != --check ]] || exit 0
[[ -t 0 ]] || { echo 'Run signing from an interactive terminal.' >&2; exit 1; }

scratch=$(mktemp -d "$release_dir/.play-sign.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
"$jdk/bin/java" "$tools_dir/play_signing/PcalcBundleSigner.java" \
  "$bundle" "$scratch/signed.aab" "$certificate" "$scratch" "$tools_dir/play_signing/piv_sign.py"
verification=$("$jdk/bin/jarsigner" -verify "$scratch/signed.aab")
[[ "$verification" == *'jar verified.'* ]] || { echo 'Signature verification failed.' >&2; exit 1; }
actual=$("$jdk/bin/keytool" -printcert -jarfile "$scratch/signed.aab" | awk '$1 == "SHA256:" {print $2}')
[[ "$actual" == "$expected" ]] || { echo 'Unexpected signing certificate.' >&2; exit 1; }
mv -f -- "$scratch/signed.aab" "$signed"
echo "Signed bundle: $signed"
