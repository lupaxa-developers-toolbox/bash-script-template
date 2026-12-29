#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${ROOT}/src/bash-script-template.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

cp "${SCRIPT}" "${TMP}/rollback-fail.sh"
chmod +x "${TMP}/rollback-fail.sh"
awk '
  /^function wrapper\(\)/ {
    print
    print "{"
    print "    add_rollback rollback_probe"
    print "    false"
    print "    return"
    in_wrapper=1
    next
  }
  in_wrapper && /^}/ { print; in_wrapper=0; next }
  in_wrapper { next }
  { print }
' "${SCRIPT}" > "${TMP}/rollback-fail.sh"
# Insert the probe after the shebang so it exists before main runs.
# Appending after main is too late: bash executes as it reads the file.
{
    IFS= read -r shebang
    printf '%s\n' "${shebang}"
    cat <<'EOF'
rollback_probe()
{
    printf '%s\n' "ROLLBACK_RAN" >&2
}

EOF
    cat
} < "${TMP}/rollback-fail.sh" > "${TMP}/rollback-fail-with-probe.sh"
mv "${TMP}/rollback-fail-with-probe.sh" "${TMP}/rollback-fail.sh"
chmod +x "${TMP}/rollback-fail.sh"
set +e
fail_out="$("${TMP}/rollback-fail.sh" 2>&1)"
set -e
printf '%s\n' "${fail_out}"
exit 0
