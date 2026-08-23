#!/usr/bin/env bash
# Sample consumer of arch-check-base.sh, mirroring how a real project wires it up.
set -euo pipefail

cd "$(dirname "$0")"

INTERNAL="internal"
EXEMPT=""
INFRA="config|respond"

# shellcheck source=../arch-check-base.sh
source ../arch-check-base.sh
