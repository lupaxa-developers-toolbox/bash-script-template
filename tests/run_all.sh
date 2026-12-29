#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash tests/test_version.sh
bash tests/test_cli.sh
bash tests/test_runtime.sh
echo "PASS: all bash-script-template tests"
