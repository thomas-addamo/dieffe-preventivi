#!/bin/bash
# Prepara la versione pubblica dell'app Mac (DF-032): build/rilascio/Dieffe-mac.zip
#
#   mac/Tools/rilascio.sh              compila, controlla e fa lo zip
#   mac/Tools/rilascio.sh pubblica     e la mette su GitHub: SOLO dopo il «Sì, pubblica» di Thomas
#
# Firma locale («ad hoc»), come l'app Electron: il certificato di sviluppo contiene
# l'indirizzo email di chi firma e il repository è pubblico. Si compila qui perché
# GitHub non ha ancora Xcode 27.
#
# L'etichetta è «mac-v5.0.0», mai «v5.0.0»: quella farebbe partire la build di Electron.
# Non è mai «latest»: lì guardano gli aggiornamenti di Electron.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=build/rilascio
xcodegen --quiet
xcodebuild -project DieffeMac.xcodeproj -scheme DieffePrototype -configuration Release \
  -derivedDataPath "$OUT/dati" -destination 'generic/platform=macOS' ARCHS=arm64 \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO ${EXTRA:-} build \
  | grep -E "error:|BUILD" | sort -u

APP="$OUT/dati/Build/Products/Release/Dieffe.app"
codesign --verify --deep --strict "$APP"
SIGN=$(codesign -dvv "$APP" 2>&1)
grep -q "Signature=adhoc" <<<"$SIGN" || { echo "Firma sbagliata: non pubblicare"; exit 1; }
if codesign -d --entitlements - "$APP" 2>/dev/null | grep -q get-task-allow; then echo "È una versione di prova: non pubblicare"; exit 1; fi
EMAIL=$(git config user.email || true)
for text in "@gmail.com" ${EMAIL:+"$EMAIL"}; do
  if grep -rqaF -- "$text" "$APP"; then echo "Dentro c'è un indirizzo email: non pubblicare"; exit 1; fi
done

VERSION=$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")
rm -f "$OUT/Dieffe-mac.zip"
ditto -c -k --keepParent "$APP" "$OUT/Dieffe-mac.zip"
echo "Dieffe $VERSION · $(du -h "$OUT/Dieffe-mac.zip" | cut -f1) · $(shasum -a 256 "$OUT/Dieffe-mac.zip" | cut -d' ' -f1)"

if [ "${1:-}" = pubblica ]; then
  gh release create "mac-v$VERSION" "$OUT/Dieffe-mac.zip" --latest=false --target main \
    --title "Dieffe $VERSION per Mac" \
    --notes "La nuova app per Mac, scritta in Swift. Serve macOS 27 e un Mac con chip Apple. La prima volta: Impostazioni di Sistema, Privacy e sicurezza, «Apri comunque». Poi si aggiorna da sola."
fi
