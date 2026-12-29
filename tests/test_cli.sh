#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${ROOT}/src/bash-script-template.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }

help_out="$("${SCRIPT}" --help)"
"${SCRIPT}" --help >/dev/null
[[ "$("${SCRIPT}" --help >/dev/null; echo $?)" -eq 0 ]] || fail "--help must exit 0"
printf '%s\n' "${help_out}" | grep -q -- '--help' || fail "--help usage missing --help"
printf '%s\n' "${help_out}" | grep -q -- '--parameter' || fail "--help usage missing --parameter"

version="$("${SCRIPT}" --version)"
short_version="$("${SCRIPT}" -V)"
[[ "${version}" == "${short_version}" ]] || fail "-V must match --version"

flag_out="$("${SCRIPT}" --flag)"
printf '%s\n' "${flag_out}" | grep -q 'Flag Set' || fail "--flag must print Flag Set"

param_out="$("${SCRIPT}" --parameter demo)"
printf '%s\n' "${param_out}" | grep -q -- '-p demo' || fail "--parameter demo must print -p demo"

set +e
missing="$("${SCRIPT}" --parameter 2>&1)"
missing_rc=$?
unknown="$("${SCRIPT}" --nope 2>&1)"
unknown_rc=$?
set -e
[[ "${missing_rc}" -eq 2 ]] || fail "-p with no value must exit 2"
[[ "${unknown_rc}" -eq 2 ]] || fail "unknown flag must exit 2"
printf '%s\n' "${missing}" | grep -qi 'parameter' || fail "missing -p value must mention parameter"
printf '%s\n' "${unknown}" | grep -qi 'nope\|unknown\|unrecognized\|invalid' || fail "unknown flag must report the error"

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT
cp "${SCRIPT}" "${TMP}/needs-args.sh"
chmod +x "${TMP}/needs-args.sh"
# Force ALLOW_ZERO_INPUT=false in the copy.
if sed --version >/dev/null 2>&1; then
    sed -i 's/^ALLOW_ZERO_INPUT=.*/ALLOW_ZERO_INPUT=false/' "${TMP}/needs-args.sh"
else
    sed -i.bak 's/^ALLOW_ZERO_INPUT=.*/ALLOW_ZERO_INPUT=false/' "${TMP}/needs-args.sh"
fi
set +e
zero_out="$("${TMP}/needs-args.sh" 2>&1)"
zero_rc=$?
set -e
[[ "${zero_rc}" -eq 2 ]] || fail "ALLOW_ZERO_INPUT=false with no args must exit 2"
printf '%s\n' "${zero_out}" | grep -q -- '--help' || fail "zero-input failure must print usage"

verbose_out="$("${SCRIPT}" --verbose --flag)"
printf '%s\n' "${verbose_out}" | grep -q 'Flag Set' || fail "--verbose --flag must still print Flag Set"

echo "PASS: test_cli.sh"
