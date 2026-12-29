#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${ROOT}/src/bash-script-template.sh"
fail() { echo "FAIL: $*" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT

cp "${SCRIPT}" "${TMP}/prereq.sh"
chmod +x "${TMP}/prereq.sh"
if sed --version >/dev/null 2>&1; then
    sed -i 's/^PREREQ_COMMANDS=.*/PREREQ_COMMANDS=(definitely-missing-bst-cmd)/' "${TMP}/prereq.sh"
else
    sed -i.bak 's/^PREREQ_COMMANDS=.*/PREREQ_COMMANDS=(definitely-missing-bst-cmd)/' "${TMP}/prereq.sh"
fi
set +e
prereq_out="$("${TMP}/prereq.sh" 2>&1)"
prereq_rc=$?
set -e
[[ "${prereq_rc}" -eq 1 ]] || fail "missing prereq must exit 1"
printf '%s\n' "${prereq_out}" | grep -q 'definitely-missing-bst-cmd' || fail "missing prereq must name the command"

if [[ "${EUID}" -ne 0 ]]; then
    cp "${SCRIPT}" "${TMP}/root.sh"
    chmod +x "${TMP}/root.sh"
    if sed --version >/dev/null 2>&1; then
        sed -i 's/^ROOT_ONLY=.*/ROOT_ONLY=true/' "${TMP}/root.sh"
    else
        sed -i.bak 's/^ROOT_ONLY=.*/ROOT_ONLY=true/' "${TMP}/root.sh"
    fi
    set +e
    root_out="$("${TMP}/root.sh" 2>&1)"
    root_rc=$?
    set -e
    [[ "${root_rc}" -eq 1 ]] || fail "ROOT_ONLY=true as non-root must exit 1"
    printf '%s\n' "${root_out}" | grep -qi 'root' || fail "ROOT_ONLY failure must mention root"
fi

plain="$("${SCRIPT}" --help)"
printf '%s\n' "${plain}" | grep -q $'\033' && fail "redirected --help must not contain colour escapes"

nocolor="$(NO_COLOR=1 "${SCRIPT}" --help)"
printf '%s\n' "${nocolor}" | grep -q $'\033' && fail "NO_COLOR=1 must not emit colour escapes"

# Rewrite wrapper so it calls notify with a literal backslash-n.
awk '
  /^function wrapper\(\)/ { print; print "{"; print "    error '\''keep\\nslashes'\''"; print "    return"; in_wrapper=1; next }
  in_wrapper && /^}/ { print; in_wrapper=0; next }
  in_wrapper { next }
  { print }
' "${SCRIPT}" > "${TMP}/notify.sh"
chmod +x "${TMP}/notify.sh"
set +e
notify_out="$("${TMP}/notify.sh" 2>&1 >/dev/null)"
set -e
printf '%s\n' "${notify_out}" | grep -F -q 'keep\nslashes' || fail "notify must keep backslash-n literal"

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
fail_rc=$?
set -e
[[ "${fail_rc}" -ne 0 ]] || fail "wrapper false must fail"
printf '%s\n' "${fail_out}" | grep -q 'ROLLBACK_RAN' || fail "rollback must run on failure"

cp "${SCRIPT}" "${TMP}/rollback-ok.sh"
chmod +x "${TMP}/rollback-ok.sh"
awk '
  /^function wrapper\(\)/ {
    print
    print "{"
    print "    add_rollback rollback_probe"
    print "    return 0"
    in_wrapper=1
    next
  }
  in_wrapper && /^}/ { print; in_wrapper=0; next }
  in_wrapper { next }
  { print }
' "${SCRIPT}" > "${TMP}/rollback-ok.sh"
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
} < "${TMP}/rollback-ok.sh" > "${TMP}/rollback-ok-with-probe.sh"
mv "${TMP}/rollback-ok-with-probe.sh" "${TMP}/rollback-ok.sh"
chmod +x "${TMP}/rollback-ok.sh"
ok_out="$("${TMP}/rollback-ok.sh" 2>&1)"
printf '%s\n' "${ok_out}" | grep -q 'ROLLBACK_RAN' && fail "rollback must not run on success"

cp "${SCRIPT}" "${TMP}/rollback-cmdsub.sh"
chmod +x "${TMP}/rollback-cmdsub.sh"
awk '
  /^function wrapper\(\)/ {
    print
    print "{"
    print "    add_rollback rollback_probe"
    print "    value=\"$(false)\""
    print "    return"
    in_wrapper=1
    next
  }
  in_wrapper && /^}/ { print; in_wrapper=0; next }
  in_wrapper { next }
  { print }
' "${SCRIPT}" > "${TMP}/rollback-cmdsub.sh"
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
} < "${TMP}/rollback-cmdsub.sh" > "${TMP}/rollback-cmdsub-with-probe.sh"
mv "${TMP}/rollback-cmdsub-with-probe.sh" "${TMP}/rollback-cmdsub.sh"
chmod +x "${TMP}/rollback-cmdsub.sh"
set +e
cmdsub_out="$("${TMP}/rollback-cmdsub.sh" 2>&1)"
cmdsub_rc=$?
set -e
[[ "${cmdsub_rc}" -ne 0 ]] || fail "failing command substitution must fail"
cmdsub_count="$(printf '%s\n' "${cmdsub_out}" | grep -c 'ROLLBACK_RAN' || true)"
[[ "${cmdsub_count}" -eq 1 ]] || fail "failing command substitution must print ROLLBACK_RAN once"

echo "PASS: test_runtime.sh"
