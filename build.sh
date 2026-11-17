#!/usr/bin/env bash
# Build one variant of the worker (variants.txt) and, with --push, push it to Docker Hub.
#
#   ./build.sh cydonia 0.4.2 --push    →  brianlandes/runpod-worker-ollama:0.4.2
#   ./build.sh artemis 0.4.2 --push    →  brianlandes/runpod-worker-ollama:0.4.2-artemis
#   ./build.sh all     0.4.2 --push    →  both
#
# Same Dockerfile for every variant; only --build-arg TEXT_MODEL changes. The model layer is ~15-17 GB: the build
# needs ~25 GB of free disk and pulls the weights from Hugging Face. See DEPLOY.md.
set -euo pipefail
cd "$(dirname "$0")"

REPO=brianlandes/runpod-worker-ollama
variant=${1:-}; version=${2:-}; push=${3:-}
if [[ -z "$variant" || -z "$version" ]]; then
    echo "usage: $0 <variant|all> <version> [--push]"; echo "variants:"; grep -v '^#' variants.txt | sed '/^$/d; s/^/  /'
    exit 2
fi

build_one() {
    local name=$1 suffix=$2 model=$3
    [[ "$suffix" == "-" ]] && suffix=""
    local tag="$REPO:$version$suffix"
    echo "== $name: TEXT_MODEL=$model → $tag"
    local out=(--load)
    [[ "$push" == "--push" ]] && out=(--push)
    docker buildx build --platform linux/amd64 --build-arg "TEXT_MODEL=$model" -t "$tag" "${out[@]}" .
    [[ "$push" == "--push" ]] && docker buildx imagetools inspect "$tag" | grep -m1 -i "platform" || true
}

found=0
while read -r name suffix model; do
    [[ -z "$name" || "$name" == \#* ]] && continue
    if [[ "$variant" == "all" || "$variant" == "$name" ]]; then
        build_one "$name" "$suffix" "$model"; found=1
    fi
done < variants.txt
[[ $found == 1 ]] || { echo "no variant '$variant' in variants.txt"; exit 2; }
