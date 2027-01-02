#!/usr/bin/env bash
# Gets a GitHub Linux machine ready for this game: Godot, or the npm packages. Add "ios" for the iOS export template.
# Never remove the checksums. To move to a new Godot version, change all three values together.
set -euo pipefail
GODOT_VERSION=4.7.2
GODOT_SHA512=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
TEMPLATES_SHA512=ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079
engine=$(node -p "require('./game.json').engine")
if [ "$engine" != godot ]; then
	if [ -f package-lock.json ]; then npm ci; fi
	exit 0
fi
cd "$RUNNER_TEMP"
from=https://github.com/godotengine/godot/releases/download/$GODOT_VERSION-stable
curl -fsSL --retry 3 -o godot.zip "$from/Godot_v$GODOT_VERSION-stable_linux.x86_64.zip"
printf '%s  godot.zip\n' "$GODOT_SHA512" | sha512sum -c -
unzip -q godot.zip
echo "GODOT=$RUNNER_TEMP/Godot_v$GODOT_VERSION-stable_linux.x86_64" >> "$GITHUB_ENV"
if [ "${1:-}" = ios ]; then
	curl -fsSL --retry 3 -o templates.tpz "$from/Godot_v$GODOT_VERSION-stable_export_templates.tpz"
	printf '%s  templates.tpz\n' "$TEMPLATES_SHA512" | sha512sum -c -
	to="$HOME/.local/share/godot/export_templates/$GODOT_VERSION.stable"
	mkdir -p "$to"
	unzip -qoj templates.tpz templates/ios.zip templates/version.txt -d "$to"
fi
