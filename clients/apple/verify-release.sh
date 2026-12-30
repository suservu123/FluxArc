#!/bin/bash
# Checks what a stranger downloads: the newest FluxArc release against its own appcast and source tag.
set -euo pipefail
repo=${1:-suservu123/FluxArc}
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
cd "$work"
bad=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1: $2"; else echo "FAIL $1: '$2', wanted '$3'"; bad=1; fi; }

latest=$(curl -fsSLo /dev/null -w '%{url_effective}' "https://github.com/$repo/releases/latest")
tag=${latest##*/}
build=${tag#fluxarc-}
curl -fsSLO "https://github.com/$repo/releases/latest/download/appcast.xml"
curl -fsSLO "https://github.com/$repo/releases/download/$tag/FluxArc.zip"

value() { python3 -I - "$1" <<'P'
import sys, xml.etree.ElementTree as E
s = '{http://www.andymatuschak.org/xml-namespaces/sparkle}'
item = E.parse('appcast.xml').find('.//item'); e = item.find('enclosure')
print({'version': item.findtext(s + 'version') or e.get(s + 'version'), 'length': e.get('length'), 'url': e.get('url'),
       'signed': 'yes' if e.get(s + 'edSignature') else 'no'}[sys.argv[1]])
P
}
check "appcast version" "$(value version)" "$build"
check "appcast link" "$(value url)" "https://github.com/$repo/releases/download/$tag/FluxArc.zip"
check "appcast size" "$(value length)" "$(stat -f %z FluxArc.zip)"
check "appcast signed" "$(value signed)" yes

mkdir app && ditto -xk FluxArc.zip app
app=app/FluxArc.app
key() { plutil -extract "$1" raw "$app/Contents/Info.plist"; }
check "app build" "$(key CFBundleVersion)" "$build"
check "app update feed" "$(key SUFeedURL)" "https://github.com/$repo/releases/latest/download/appcast.xml"
check "signature" "$(codesign --verify --deep --strict "$app" 2>&1 && echo valid)" valid
check "AirDrop helper sandboxed" "$(codesign -d --entitlements - --xml "$app/Contents/Resources/Radio/io.unom.punktfunk.clone.airdrop" 2>/dev/null | grep -c app-sandbox)" 1
check "model files" "$(find "$app" -name '*.dlssmodel' -o -name '*.safetensors' -o -name '*nvngx*' | wc -l | tr -d ' ')" 0
check "home folder paths" "$(grep -rlaE '/Users/[a-z]+/STREAMAC' "$app" | wc -l | tr -d ' ')" 0

source=$(git ls-remote "https://github.com/$repo" "refs/tags/$tag" "refs/tags/$tag^{}" | tail -1 | cut -f1)
check "source tag" "$([ -n "$source" ] && echo there)" there
git init -q src && git -C src fetch -q --depth 1 --filter=blob:none "https://github.com/$repo" "$source"
check "source holds the app" "$(git -C src cat-file -t "$source:clients/apple/release.sh" 2>/dev/null)" blob
check "app version" "$(key CFBundleShortVersionString)" "$(git -C src show "$source:clients/apple/Punktfunk.xcodeproj/project.pbxproj" | sed -nE 's/.*MARKETING_VERSION = (.*);/\1/p' | sort -u)"
exit $bad
