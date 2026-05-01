#!/usr/bin/env bash
# Update all installed agents and skills.
set -euo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "$DIR/install.sh" --force "$@"
