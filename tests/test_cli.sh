#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${ROOT}/src/bash-script-template.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }

help_out="$("${SCRIPT}" --help)"
"${SCRIPT}" --help >/dev/null
[[ "$("${SCRIPT}" --help >/dev/null; echo $?)" -eq 0 ]] || fail "--help must exit 0"
grep -q -- '--help' <<< "${help_out}" || fail "--help usage missing --help"
grep -q -- '--parameter' <<< "${help_out}" || fail "--help usage missing --parameter"

version="$("${SCRIPT}" --version)"
short_version="$("${SCRIPT}" -V)"
[[ "${version}" == "${short_version}" ]] || fail "-V must match --version"

flag_out="$("${SCRIPT}" --flag)"
grep -q 'Flag Set' <<< "${flag_out}" || fail "--flag must print Flag Set"

param_out="$("${SCRIPT}" --parameter demo)"
grep -q -- '-p demo' <<< "${param_out}" || fail "--parameter demo must print -p demo"

set +e
missing="$("${SCRIPT}" --parameter 2>&1)"
missing_rc=$?
unknown="$("${SCRIPT}" --nope 2>&1)"
unknown_rc=$?
set -e
[[ "${missing_rc}" -eq 2 ]] || fail "-p with no value must exit 2"
[[ "${unknown_rc}" -eq 2 ]] || fail "unknown flag must exit 2"
grep -qi 'parameter' <<< "${missing}" || fail "missing -p value must mention parameter"
grep -qi 'nope\|unknown\|unrecognized\|invalid' <<< "${unknown}" || fail "unknown flag must report the error"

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
grep -q -- '--help' <<< "${zero_out}" || fail "zero-input failure must print usage"

verbose_out="$("${SCRIPT}" --verbose --flag)"
grep -q 'Flag Set' <<< "${verbose_out}" || fail "--verbose --flag must still print Flag Set"

echo "PASS: test_cli.sh"
