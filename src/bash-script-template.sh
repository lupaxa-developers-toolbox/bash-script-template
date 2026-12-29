#!/usr/bin/env bash

BASH_SCRIPT_TEMPLATE_VERSION="0.1.0-rc1"

STRICT_MODE=true
VERBOSE=false
ALLOW_ZERO_INPUT=true
USE_COLOURS=true
ROOT_ONLY=false
READONLY_INFO=true
PREREQ_COMMANDS=()

FLAG_SET=false
PARAMETER=""
POSITIONAL=()
rollback_stack=()

fg_red=''
fg_green=''
fg_yellow=''
fg_cyan=''
bold=''
reset=''

get_version()
{
    printf '%s\n' "${BASH_SCRIPT_TEMPLATE_VERSION}"
}

function wrapper()
{
    printf '%s\n' "I got here!!"
    if [[ "${VERBOSE}" == true ]]; then
        printf '%s\n' "Verbose output enabled"
    fi
    if [[ "${FLAG_SET}" == true ]]; then
        printf '%s\n' "Flag Set"
    fi
    if [[ -n "${PARAMETER}" ]]; then
        printf '%s\n' "-p ${PARAMETER}"
    fi
}

usage()
{
    if [[ "${1:-}" == "--help-stdout" ]]; then
        cat <<EOF
Usage: ${FILE_NAME:-bash-script-template.sh} [options]
  -h, --help                 Print this screen
  -V, --version              Print the script version
  -v, --verbose              Verbose output
  -d, --debug                Turn on debug mode (set -o xtrace)
  -f, --flag                 Sample flag with no parameter
  -p, --parameter VALUE      Sample option with a parameter
EOF
        return 0
    fi
    if [[ -n "${1:-}" ]]; then
        printf '%s\n' "Error: ${1}" >&2
    fi
    cat <<EOF >&2
Usage: ${FILE_NAME:-bash-script-template.sh} [options]
  -h, --help                 Print this screen
  -V, --version              Print the script version
  -v, --verbose              Verbose output
  -d, --debug                Turn on debug mode (set -o xtrace)
  -f, --flag                 Sample flag with no parameter
  -p, --parameter VALUE      Sample option with a parameter
EOF
}

parse_arguments()
{
    if [[ "${ALLOW_ZERO_INPUT}" == false && $# -eq 0 ]]; then
        usage "at least one argument is required"
        clean_exit 2
    fi

    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                usage --help-stdout
                clean_exit 0
                ;;
            -V|--version)
                get_version
                clean_exit 0
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -d|--debug)
                set -o xtrace
                shift
                ;;
            -f|--flag)
                FLAG_SET=true
                shift
                ;;
            -p|--parameter)
                if [[ $# -lt 2 ]]; then
                    usage "parameter requires a value"
                    clean_exit 2
                fi
                PARAMETER="$2"
                shift 2
                ;;
            --parameter=*)
                PARAMETER="${1#--parameter=}"
                shift
                ;;
            -p?*)
                PARAMETER="${1#-p}"
                shift
                ;;
            --)
                shift
                POSITIONAL+=("$@")
                break
                ;;
            -[!-]*)
                local cluster="${1#-}"
                shift
                while [[ -n "${cluster}" ]]; do
                    local opt="${cluster:0:1}"
                    cluster="${cluster:1}"
                    case "${opt}" in
                        h) usage --help-stdout; clean_exit 0 ;;
                        V) get_version; clean_exit 0 ;;
                        v) VERBOSE=true ;;
                        d) set -o xtrace ;;
                        f) FLAG_SET=true ;;
                        p)
                            if [[ -n "${cluster}" ]]; then
                                PARAMETER="${cluster}"
                                cluster=""
                            elif [[ $# -gt 0 ]]; then
                                PARAMETER="$1"
                                shift
                            else
                                usage "parameter requires a value"
                                clean_exit 2
                            fi
                            ;;
                        *)
                            usage "unknown option -${opt}"
                            clean_exit 2
                            ;;
                    esac
                done
                ;;
            -*)
                usage "unknown option $1"
                clean_exit 2
                ;;
            *)
                POSITIONAL+=("$1")
                shift
                ;;
        esac
    done

    wrapper
    clean_exit 0
}

# -------------------------------------------------------------------------------- #
# STOP HERE! Runtime below this line.                                              #
# -------------------------------------------------------------------------------- #

init_colours()
{
    local ncolors=''

    fg_red=''
    fg_green=''
    fg_yellow=''
    fg_cyan=''
    bold=''
    reset=''

    if [[ "${USE_COLOURS}" != true ]]; then
        return 0
    fi
    if [[ -n "${NO_COLOR-}" ]]; then
        return 0
    fi
    if [[ ! -t 1 ]]; then
        case "${FORCE_COLOR-}" in
            ''|0|[Ff][Aa][Ll][Ss][Ee]|[Nn][Oo]) return 0 ;;
        esac
    fi
    ncolors="$(tput colors 2>/dev/null || true)"
    if [[ -z "${ncolors}" || "${ncolors}" -lt 8 ]]; then
        return 0
    fi
    fg_red="$(tput setaf 1)"
    fg_green="$(tput setaf 2)"
    fg_yellow="$(tput setaf 3)"
    fg_cyan="$(tput setaf 6)"
    bold="$(tput bold)"
    reset="$(tput sgr0)"
}

notify()
{
    local type="${1:-}"
    shift || true
    local message="${*:-}"
    local colour=''

    if [[ -z "${message}" ]]; then
        return 0
    fi
    case "${type}" in
        error) colour="${fg_red}" ;;
        warning) colour="${fg_yellow}" ;;
        success) colour="${fg_green}" ;;
        info) colour="${fg_cyan}" ;;
    esac
    printf '%s%s%s\n' "${colour}${bold}" "${message}" "${reset}" >&2
}

error() { notify error "$@"; }
warn() { notify warning "$@"; }
success() { notify success "$@"; }
info() { notify info "$@"; }

check_prereqs()
{
    local error_count=0
    local name
    local found

    for name in "${PREREQ_COMMANDS[@]+"${PREREQ_COMMANDS[@]}"}"; do
        found="$(command -v "${name}" || true)"
        if [[ -z "${found}" ]]; then
            warn "${name} is not in your command path"
            error_count=$((error_count + 1))
        fi
    done
    if [[ "${error_count}" -gt 0 ]]; then
        error "${error_count} errors located - fix before re-running"
        clean_exit 1
    fi
}

check_root()
{
    if [[ "${EUID}" -ne 0 ]]; then
        error "This script must be run as root"
        clean_exit 1
    fi
}

get_script_info()
{
    if [[ "$0" != "${BASH_SOURCE[0]}" ]]; then
        IS_SOURCED=true
    else
        IS_SOURCED=false
    fi
    INVOKED_FILE="${BASH_SOURCE[${#BASH_SOURCE[@]} - 1]}"
    INVOKED_PATH="$(dirname "${INVOKED_FILE}")"
    FULL_PATH="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    FILE_NAME="$(basename "${BASH_SOURCE[0]}")"
    if [[ $# -gt 0 ]]; then
        SCRIPT_ARGS="$(printf "'%s', " "$@")"
        SCRIPT_ARGS="${SCRIPT_ARGS%, }"
    else
        SCRIPT_ARGS="None"
    fi
    if [[ "${READONLY_INFO}" == true ]]; then
        readonly IS_SOURCED INVOKED_FILE INVOKED_PATH FULL_PATH FILE_NAME SCRIPT_ARGS
    fi
    export IS_SOURCED INVOKED_FILE INVOKED_PATH FULL_PATH FILE_NAME SCRIPT_ARGS
}

unset_traps()
{
    trap - INT TERM ERR
}

clean_exit()
{
    unset_traps
    if [[ -n "${2:-}" ]]; then
        error "${2}"
    fi
    exit "${1:-0}"
}

add_rollback()
{
    rollback_stack+=("$1")
}

run_rollbacks()
{
    local name

    # Command substitution and other subshells inherit the ERR trap when
    # errtrace is on. Exit immediately so the parent handles rollback once.
    if [[ "${BASH_SUBSHELL}" -gt 0 ]]; then
        exit 1
    fi
    unset_traps
    while [[ ${#rollback_stack[@]} -ge 1 ]]; do
        name="${rollback_stack[${#rollback_stack[@]} - 1]}"
        unset "rollback_stack[${#rollback_stack[@]} - 1]"
        "${name}"
    done
    error "Rollback was run"
    exit 1
}

set_traps()
{
    trap run_rollbacks INT TERM
    if [[ "${STRICT_MODE}" == true ]]; then
        # ERR is not inherited by functions unless errtrace is on.
        set -o errtrace
        trap run_rollbacks ERR
    fi
}

set_strict_mode()
{
    set -o errexit -o nounset -o pipefail
}

main()
{
    init_colours
    if [[ "${STRICT_MODE}" == true ]]; then
        set_strict_mode
    fi
    if [[ "${ROOT_ONLY}" == true ]]; then
        check_root
    fi
    set_traps
    get_script_info "$@"
    check_prereqs
    parse_arguments "$@"
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
