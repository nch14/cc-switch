# cc-switch - terminal profile switcher for Claude Code env vars on macOS and Linux.
# Source this file from your shell rc, then use the `cc-switch` command.
#
#   source /path/to/cc-switch.sh
#   cc-switch on            # apply default profile
#   cc-switch on work       # apply named profile
#   cc-switch off           # clear cc env vars in current shell
#   cc-switch status        # show current state
#   cc-switch list          # list profiles
#   cc-switch switch work   # make work the config default and apply it
#   cc-switch test          # quick claude API connectivity check
#   cc-switch help          # show help
#
# Config file: $HOME/.cc-switchrc (override with $CCSWITCH_CONFIG).

CCSWITCH_CONFIG="${CCSWITCH_CONFIG:-$HOME/.cc-switchrc}"

cc-switch() {
    local cmd="${1:-status}"
    [ "$#" -gt 0 ] && shift
    case "$cmd" in
        on)             _ccswitch_on "$@" ;;
        off)            _ccswitch_off ;;
        status|st)      _ccswitch_status ;;
        list|ls)        _ccswitch_list ;;
        switch|use)     _ccswitch_switch "$@" ;;
        test)           _ccswitch_test "$@" ;;
        help|-h|--help) _ccswitch_help ;;
        *)
            printf 'cc-switch: unknown command: %s\n' "$cmd" >&2
            _ccswitch_help >&2
            return 1
            ;;
    esac
}

_ccswitch_help() {
    cat <<EOF
Usage: cc-switch <command> [args]

Commands:
  on [profile]    Apply profile to current shell (default if omitted)
  off             Clear Claude Code env vars from current shell
  status          Show current Claude Code env vars
  list            List configured profiles
  switch <name>   Make <name> the config default and apply to current shell
  test            Quick connectivity test against current endpoint
  help            Show this message

Config: \$CCSWITCH_CONFIG (default: \$HOME/.cc-switchrc)
EOF
}

_ccswitch_trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

# If $1 looks like `[name]`, print `name` and return 0; otherwise return 1.
_ccswitch_section() {
    local s="$1" first last
    [ -z "$s" ] && return 1
    first="${s%"${s#?}"}"
    last="${s#"${s%?}"}"
    [ "$first" = "[" ] && [ "$last" = "]" ] || return 1
    s="${s#?}"
    s="${s%?}"
    [ -n "$s" ] || return 1
    printf '%s' "$s"
}

# Read the top-of-file `default = <name>` setting (before any [section]).
_ccswitch_get_default() {
    [ -f "$CCSWITCH_CONFIG" ] || return 0
    local line trimmed k v
    while IFS= read -r line || [ -n "$line" ]; do
        trimmed=$(_ccswitch_trim "$line")
        case "$trimmed" in
            ""|"#"*|";"*) continue ;;
        esac
        if _ccswitch_section "$trimmed" >/dev/null; then
            return 0
        fi
        case "$trimmed" in
            *=*)
                k=$(_ccswitch_trim "${trimmed%%=*}")
                v=$(_ccswitch_trim "${trimmed#*=}")
                if [ "$k" = "default" ]; then
                    printf '%s' "$v"
                    return 0
                fi
                ;;
        esac
    done < "$CCSWITCH_CONFIG"
}

# Populate _ccswitch_cur_* with the requested profile.
_ccswitch_load() {
    local want="$1"
    _ccswitch_cur_name=""
    _ccswitch_cur_token=""
    _ccswitch_cur_base_url=""
    _ccswitch_cur_model=""
    _ccswitch_cur_opus_model=""
    _ccswitch_cur_sonnet_model=""
    _ccswitch_cur_haiku_model=""

    if [ ! -f "$CCSWITCH_CONFIG" ]; then
        printf 'cc-switch: no config file at %s\n' "$CCSWITCH_CONFIG" >&2
        return 1
    fi

    if [ -z "$want" ]; then
        want=$(_ccswitch_get_default)
    fi
    if [ -z "$want" ]; then
        printf 'cc-switch: no profile specified and no default set in %s\n' "$CCSWITCH_CONFIG" >&2
        return 1
    fi

    local section="" line trimmed k v name found=0
    while IFS= read -r line || [ -n "$line" ]; do
        trimmed=$(_ccswitch_trim "$line")
        case "$trimmed" in
            ""|"#"*|";"*) continue ;;
        esac
        if name=$(_ccswitch_section "$trimmed"); then
            section="$name"
            [ "$section" = "$want" ] && found=1
            continue
        fi
        case "$trimmed" in
            *=*)
                if [ "$section" = "$want" ]; then
                    k=$(_ccswitch_trim "${trimmed%%=*}")
                    v=$(_ccswitch_trim "${trimmed#*=}")
                    case "$k" in
                        token|auth_token|api_key|api_token|anthropic_auth_token)
                            _ccswitch_cur_token="$v" ;;
                        base_url|endpoint|anthropic_base_url)
                            _ccswitch_cur_base_url="$v" ;;
                        model|anthropic_model)
                            _ccswitch_cur_model="$v" ;;
                        opus|anthropic_default_opus_model)
                            _ccswitch_cur_opus_model="$v" ;;
                        sonnet|anthropic_default_sonnet_model)
                            _ccswitch_cur_sonnet_model="$v" ;;
                        haiku|anthropic_default_haiku_model)
                            _ccswitch_cur_haiku_model="$v" ;;
                    esac
                fi
                ;;
        esac
    done < "$CCSWITCH_CONFIG"

    if [ "$found" -ne 1 ]; then
        printf 'cc-switch: profile not found: %s\n' "$want" >&2
        return 1
    fi

    if [ -z "$_ccswitch_cur_token" ]; then
        printf 'cc-switch: profile %s has no token\n' "$want" >&2
        return 1
    fi

    _ccswitch_cur_name="$want"
}

_ccswitch_on() {
    _ccswitch_load "$1" || return 1

    # Clear all optional vars so previous profile's values don't leak through
    unset ANTHROPIC_BASE_URL || true
    unset ANTHROPIC_MODEL || true
    unset ANTHROPIC_DEFAULT_OPUS_MODEL || true
    unset ANTHROPIC_DEFAULT_SONNET_MODEL || true
    unset ANTHROPIC_DEFAULT_HAIKU_MODEL || true

    export ANTHROPIC_AUTH_TOKEN="$_ccswitch_cur_token"
    if [ -n "$_ccswitch_cur_base_url" ]; then
        export ANTHROPIC_BASE_URL="$_ccswitch_cur_base_url"
    fi
    if [ -n "$_ccswitch_cur_model" ]; then
        export ANTHROPIC_MODEL="$_ccswitch_cur_model"
    fi
    if [ -n "$_ccswitch_cur_opus_model" ]; then
        export ANTHROPIC_DEFAULT_OPUS_MODEL="$_ccswitch_cur_opus_model"
    fi
    if [ -n "$_ccswitch_cur_sonnet_model" ]; then
        export ANTHROPIC_DEFAULT_SONNET_MODEL="$_ccswitch_cur_sonnet_model"
    fi
    if [ -n "$_ccswitch_cur_haiku_model" ]; then
        export ANTHROPIC_DEFAULT_HAIKU_MODEL="$_ccswitch_cur_haiku_model"
    fi
    export CCSWITCH_ACTIVE="$_ccswitch_cur_name"

    _ccswitch_status
}

_ccswitch_off() {
    unset ANTHROPIC_AUTH_TOKEN || true
    unset ANTHROPIC_BASE_URL || true
    unset ANTHROPIC_MODEL || true
    unset ANTHROPIC_DEFAULT_OPUS_MODEL || true
    unset ANTHROPIC_DEFAULT_SONNET_MODEL || true
    unset ANTHROPIC_DEFAULT_HAIKU_MODEL || true
    unset CCSWITCH_ACTIVE || true
    printf 'CC Switch: off\n'
}

_ccswitch_status() {
    if [ -z "$CCSWITCH_ACTIVE" ]; then
        if [ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]; then
            printf 'CC Switch: on [unknown]\n'
        else
            printf 'CC Switch: off\n'
            return 0
        fi
    else
        printf 'CC Switch: on [%s]\n' "$CCSWITCH_ACTIVE"
    fi
    [ -n "${ANTHROPIC_AUTH_TOKEN:-}" ]          && printf '  ANTHROPIC_AUTH_TOKEN       = %s***\n' "${ANTHROPIC_AUTH_TOKEN:0:8}"
    [ -n "${ANTHROPIC_BASE_URL:-}" ]           && printf '  ANTHROPIC_BASE_URL         = %s\n' "$ANTHROPIC_BASE_URL"
    [ -n "${ANTHROPIC_MODEL:-}" ]              && printf '  ANTHROPIC_MODEL            = %s\n' "$ANTHROPIC_MODEL"
    [ -n "${ANTHROPIC_DEFAULT_OPUS_MODEL:-}" ] && printf '  ANTHROPIC_DEFAULT_OPUS_MODEL   = %s\n' "$ANTHROPIC_DEFAULT_OPUS_MODEL"
    [ -n "${ANTHROPIC_DEFAULT_SONNET_MODEL:-}" ] && printf '  ANTHROPIC_DEFAULT_SONNET_MODEL = %s\n' "$ANTHROPIC_DEFAULT_SONNET_MODEL"
    [ -n "${ANTHROPIC_DEFAULT_HAIKU_MODEL:-}" ] && printf '  ANTHROPIC_DEFAULT_HAIKU_MODEL  = %s\n' "$ANTHROPIC_DEFAULT_HAIKU_MODEL"
}

_ccswitch_list() {
    if [ ! -f "$CCSWITCH_CONFIG" ]; then
        printf 'No config file at %s\n' "$CCSWITCH_CONFIG"
        return 0
    fi

    local default_profile
    default_profile=$(_ccswitch_get_default)

    local active_profile="${CCSWITCH_ACTIVE:-}"
    printf 'Profiles in %s:\n' "$CCSWITCH_CONFIG"
    local line trimmed name has_any=0
    while IFS= read -r line || [ -n "$line" ]; do
        trimmed=$(_ccswitch_trim "$line")
        if name=$(_ccswitch_section "$trimmed"); then
            local tag=""
            [ "$name" = "$default_profile" ] && tag="$tag(default)"
            [ "$name" = "$active_profile" ]  && tag="$tag${tag:+ }(active)"
            if [ -n "$tag" ]; then
                printf '  * %s %s\n' "$name" "$tag"
            else
                printf '    %s\n' "$name"
            fi
            has_any=1
        fi
    done < "$CCSWITCH_CONFIG"

    [ "$has_any" -eq 0 ] && printf '  (none)\n'
}

_ccswitch_test() {
    if ! command -v curl >/dev/null 2>&1; then
        printf 'cc-switch test: curl not found\n' >&2
        return 1
    fi

    local token="${ANTHROPIC_AUTH_TOKEN:-}"
    local base_url="${ANTHROPIC_BASE_URL:-https://api.anthropic.com}"
    local _fallback_model="claude-sonnet-4-6-20250514"
    local model="${ANTHROPIC_MODEL:-}"
    local using_fallback=0
    if [ -z "$model" ]; then
        model="$_fallback_model"
        using_fallback=1
    fi

    if [ -z "$token" ]; then
        printf 'cc-switch test: no ANTHROPIC_AUTH_TOKEN set\n' >&2
        return 1
    fi

    if [ "$using_fallback" -eq 1 ]; then
        printf 'POST %s/v1/messages (model: %s [fallback — set ANTHROPIC_MODEL to override])\n' "$base_url" "$model"
    else
        printf 'POST %s/v1/messages (model: %s)\n' "$base_url" "$model"
    fi

    local safe_model
    safe_model=$(printf '%s' "$model" | sed 's/\\/\\\\/g; s/"/\\"/g')
    local result code time rc
    result=$(curl -sS -o /dev/null -w '%{http_code} %{time_total}' \
        --max-time 15 \
        -X POST "$base_url/v1/messages" \
        -H "x-api-key: $token" \
        -H "anthropic-version: 2023-06-01" \
        -H "content-type: application/json" \
        -d "{\"model\":\"$safe_model\",\"max_tokens\":1,\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}]}")
    rc=$?
    if [ "$rc" -ne 0 ]; then
        printf '  FAIL: %s\n' "$result"
        return 1
    fi
    code="${result%% *}"
    time="${result##* }"
    printf '  HTTP %s in %ss\n' "$code" "$time"
    case "$code" in
        2*|3*) return 0 ;;
        *)     return 1 ;;
    esac
}

_ccswitch_profile_exists() {
    local want="$1" line trimmed name
    [ -f "$CCSWITCH_CONFIG" ] || return 1
    while IFS= read -r line || [ -n "$line" ]; do
        trimmed=$(_ccswitch_trim "$line")
        if name=$(_ccswitch_section "$trimmed"); then
            [ "$name" = "$want" ] && return 0
        fi
    done < "$CCSWITCH_CONFIG"
    return 1
}

_ccswitch_switch() {
    local name="${1:-}"
    if [ -z "$name" ]; then
        printf 'usage: cc-switch switch <profile>\n' >&2
        return 1
    fi
    if [ ! -f "$CCSWITCH_CONFIG" ]; then
        printf 'cc-switch: no config file at %s\n' "$CCSWITCH_CONFIG" >&2
        return 1
    fi
    if ! _ccswitch_profile_exists "$name"; then
        printf 'cc-switch: profile not found: %s\n' "$name" >&2
        return 1
    fi

    local current
    current=$(_ccswitch_get_default)
    if [ "$current" = "$name" ]; then
        printf 'Default already: %s\n' "$name"
        _ccswitch_on "$name"
        return
    fi

    local tmp section_seen=0 default_replaced=0 line trimmed k
    tmp=$(mktemp "${TMPDIR:-/tmp}/cc-switch.XXXXXX") || return 1
    trap 'rm -f "$tmp"' EXIT
    while IFS= read -r line || [ -n "$line" ]; do
        trimmed=$(_ccswitch_trim "$line")
        if _ccswitch_section "$trimmed" >/dev/null; then
            if [ "$section_seen" -eq 0 ] && [ "$default_replaced" -eq 0 ]; then
                printf 'default = %s\n\n' "$name" >> "$tmp"
                default_replaced=1
            fi
            section_seen=1
            printf '%s\n' "$line" >> "$tmp"
            continue
        fi
        if [ "$section_seen" -eq 0 ]; then
            case "$trimmed" in
                *=*)
                    k=$(_ccswitch_trim "${trimmed%%=*}")
                    if [ "$k" = "default" ]; then
                        printf 'default = %s\n' "$name" >> "$tmp"
                        default_replaced=1
                        continue
                    fi
                    ;;
            esac
        fi
        printf '%s\n' "$line" >> "$tmp"
    done < "$CCSWITCH_CONFIG"

    if [ "$default_replaced" -eq 0 ]; then
        printf 'default = %s\n' "$name" >> "$tmp"
    fi

    mv "$tmp" "$CCSWITCH_CONFIG"
    trap - EXIT
    printf 'Default profile -> %s\n' "$name"
    _ccswitch_on "$name"
}
