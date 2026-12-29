#!/bin/bash
# One-time setup after clone (rerun after editing document/cortex/ or the version), like tuist generate.
#
#   document/cortex/**/*.md  → package/llmemory/Sources/LLMemory/Resource/Seed.swift     (seed brain notes)
#   manifest.toml            → package/llmemory/Sources/LLMemory/Resource/Release.swift  (the version)
#
# Resource/ is gitignored: a persistent local artifact like .build. The package does
# not compile without it, so a fresh clone runs this first:
#
#   git clone … && tool/set-up.sh && swift build --package-path package/llmemory
#
# Drift between the generated sources and what they are made from is caught by tests.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p package/llmemory/Sources/LLMemory/Resource

# Generated into a temporary file and moved into place only on success. `>`
# truncates the target the moment it opens, so any failure inside a generation
# block (a document that vanished mid-run, an unreadable file) would otherwise
# leave a half-written source behind and destroy the working one.
scratch=$(mktemp)
trap 'rm -f "$scratch"' EXIT

# document/cortex/ is the shipped subtree of a brain's cortex/, laid out exactly
# as it will be planted, so a seed's id is read the one way every id is read,
# off its location: `a/b.md` is `a.b`. Every path component must therefore be a
# label, the same shape NoteAddress.idRegex spells in Swift. Checking only for a dot
# would let `Knowledge_Fragmentation.md` through and ship a seed that the brain's own
# lint calls an invalid id.
#
LABEL='^[a-z0-9][a-z0-9-]*$'
seeds=()

while IFS= read -r file; do
  relative=${file#document/cortex/}

  IFS='/' read -ra labels <<< "${relative%.md}"

  for label in "${labels[@]}"; do
    if [[ ! $label =~ $LABEL ]]; then
      echo "seed path component is not a label ([a-z0-9][a-z0-9-]*): $file" >&2
      exit 1
    fi
  done

  seeds+=("$relative")
done < <(find document/cortex -type f -name '*.md' | LC_ALL=C sort)

# An empty seed set is never intended, and `find` cannot report its own failure
# from inside a process substitution.
if [ ${#seeds[@]} -eq 0 ]; then
  echo "no seed documents under document/cortex/" >&2
  exit 1
fi

{
  echo "// Generated from document/cortex/**/*.md by tool/set-up.sh. Do not edit by hand."
  echo "// Drift against the markdown is caught by the Seed byte-equality test."
  echo ""
  echo "/// The knowledge llmemory ships with: what an agent needs to run a memory"
  echo "/// well (how to fragment, how fragments stay reachable). They are planted into"
  echo "/// the cortex as ordinary notes so the normal retrieval descent finds them, at"
  echo "/// whatever addresses document/cortex/ gives them. They carry \`locked: true\`,"
  echo "/// so ops cannot rewrite them; \`init\` and \`update\` restate them from here."
  echo "public enum Seed {"
  echo "    public struct Note: Sendable {"
  echo "        public let id: String"
  echo "        public let markdown: String"
  echo "    }"
  echo ""
  echo "    public static let notes: [Note] = ["
  for relative in "${seeds[@]}"; do
    # The location is the address (the same rule the cortex follows), so a seed
    # cannot declare an id that disagrees with where it will be planted.
    id=${relative%.md}
    id=${id//\//.}
    echo "        Note(id: \"$id\", markdown: #\"\"\""
    cat "document/cortex/$relative"
    echo ""
    echo "\"\"\"#),"
  done
  echo "    ]"
  echo "}"
} > "$scratch"
mv "$scratch" package/llmemory/Sources/LLMemory/Resource/Seed.swift
echo "generated package/llmemory/Sources/LLMemory/Resource/Seed.swift"

version=$(awk -F'"' '/^\[/ { package = ($0 == "[package]") } package && /^version *=/ { print $2; exit }' manifest.toml)

if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+ ]]; then
  echo "manifest.toml has no version under [package]" >&2
  exit 1
fi

{
  echo "// Generated from manifest.toml by tool/set-up.sh. Do not edit by hand."
  echo ""
  echo "public enum Release {"
  echo "    public static let version = \"$version\""
  echo "}"
} > "$scratch"
mv "$scratch" package/llmemory/Sources/LLMemory/Resource/Release.swift
echo "generated package/llmemory/Sources/LLMemory/Resource/Release.swift"
