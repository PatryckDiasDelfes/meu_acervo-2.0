#!/bin/bash
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if [ -n "${FOLIATE_SOURCE:-}" ]; then cp -r "$FOLIATE_SOURCE" "$tmp/src"; else
git clone -q https://github.com/johnfactotum/foliate-js "$tmp/src"
fi
git -C "$tmp/src" checkout --quiet 78914aef4466eb960965702401634c2cb348e9b1
cp "$tmp/src/LICENSE" assets/foliate/LICENSE
sed -i 's/allow-same-origin allow-scripts/allow-same-origin/g' "$tmp/src"/{fixed-layout,paginator}.js
sed -i '90,120c\        const { EPUB } = await import("./epub.js"); book = await new EPUB(loader).init()\n    }' "$tmp/src/view.js"
sed -i 's/new BlobReader(file)/file.rangeReader ? Object.assign(new BlobReader(new Blob()),file.rangeReader) : new BlobReader(file)/;s/|| book.isDirectory)/|| book.rangeReader || book.isDirectory)/;s/await isZip(file)/file.rangeReader || await isZip(file)/' "$tmp/src/view.js"
# A tap toggles the overlay. Snap only when a drag actually moved the viewport.
sed -i '/^    #onTouchEnd() {/a\        if (!this.#touchScrolled) return' "$tmp/src/paginator.js"
# Shorten the native page slide without changing its navigation lock.
sed -i 's/offset, 300, easeOutQuad/offset, 200, easeOutQuad/' "$tmp/src/paginator.js"
cp tooling/foliate/{reader,controls,pagination,appearance}.js "$tmp/src/"
npx --yes esbuild@0.25.12 "$tmp/src/reader.js" --bundle --minify --format=iife --outfile=assets/foliate/reader.js
