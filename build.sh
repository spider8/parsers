#!/bin/bash
# Compila o Parsers e monta build/Parsers.app.
#   ./build.sh          compila (release)
#   ./build.sh debug    compila em modo debug
#   ./build.sh run      compila, fecha a instância anterior e abre a nova
#   ./build.sh run -route exercise:hora   abre direto numa tela
set -euo pipefail
cd "$(dirname "$0")"

CONFIG=release
[ "${1:-}" = "debug" ] && CONFIG=debug

echo "Compilando ($CONFIG)..."
swift build -c "$CONFIG" --product Parsers
BIN=$(swift build -c "$CONFIG" --show-bin-path)/Parsers

# Caminhos absolutos: o actool fala com um serviço que guarda o diretório de quem o chamou
# primeiro, e resolve caminho relativo na pasta de outro projeto que esteja compilando.
ROOT=$(pwd)
APP="$ROOT/build/Parsers.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
cp "$BIN" "$APP/Contents/MacOS/Parsers"
cp -R Resources/. "$APP/Contents/Resources/"
# O ícone em camadas do Icon Composer vira Assets.car (com o vidro do macOS 26) e um .icns de reserva.
xcrun actool "$ROOT/Icon/AppIcon.icon" --compile "$APP/Contents/Resources" --platform macosx \
  --minimum-deployment-target 26.0 --app-icon AppIcon \
  --output-partial-info-plist "$(mktemp -d)/icon.plist" >/dev/null

codesign --force --sign - "$APP" >/dev/null
# Sem isso o Finder e o Dock podem continuar com o ícone guardado da build anterior.
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Pronto: build/Parsers.app"

if [ "${1:-}" = "run" ]; then
  pkill -x Parsers 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x Parsers >/dev/null || break
    sleep 0.2
  done
  # O LaunchServices leva cerca de 1 s para soltar o app fechado; antes disso o open dá -600.
  for attempt in 1 2 3 4; do
    open "$APP" --args "${@:2}" 2>/dev/null && break
    if [ "$attempt" = 4 ]; then
      echo "Não consegui abrir o app. Tente: open build/Parsers.app" >&2
      exit 1
    fi
    sleep 1
  done
fi
