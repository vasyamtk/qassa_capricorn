#!/bin/sh
# Build the QASSA builder image and create the rootless Podman container.
# Usage: ./setup_container.sh [/path/to/qassa/source]
set -eu
SRC="${1:-$HOME/rom/qassa}"
KIT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$SRC"
podman build -t localhost/qassa-builder:latest "$KIT/container"
podman volume create qassa-ccache >/dev/null 2>&1 || true
podman rm -f qassa-build >/dev/null 2>&1 || true
podman run -d --name qassa-build \
  -v "$SRC:/workspace" \
  -v qassa-ccache:/ccache \
  localhost/qassa-builder:latest sleep infinity
podman exec qassa-build bash -lc 'ccache -M 20G'
echo "containers ready; workspace=$SRC"
