#!/bin/sh
# Publish HTML pages to a self-hosted artifact service. Needs only sh + curl.
#
#   artifact.sh publish <file.html | -> [--id ID] [--title TITLE] [--public | --private] [--pin | --unpin]
#   artifact.sh update  <id> [--title TITLE] [--public | --private] [--pin | --unpin]
#   artifact.sh list    [--all]
#   artifact.sh get     <id> [--version N]
#   artifact.sh versions <id>
#   artifact.sh restore <id> [version]
#   artifact.sh delete  <id> [--purge]
#   artifact.sh data list   <id> <collection>
#   artifact.sh data get    <id> <collection> <key>
#   artifact.sh data set    <id> <collection> <key> <file.json | ->
#   artifact.sh data delete <id> <collection> <key>
#   artifact.sh register [tailnet-url]
#   artifact.sh doctor
#
# Config: ARTIFACT_URL (or ~/.config/artifact/url, default https://artifact.jade.rip),
# ARTIFACT_REGISTER_URL (default http://artifact), and ARTIFACT_TOKEN (or the first
# line of ~/.config/artifact/token).
set -eu

config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/artifact"
token_file="$config_dir/token"
url_file="$config_dir/url"

die() {
  echo "artifact: $*" >&2
  exit 1
}

usage() {
  sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}

trim() {
  printf '%s' "$1" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
}

read_first_line() {
  if [ -r "$1" ]; then
    line=""
    IFS= read -r line <"$1" || true
    trim "$line"
  fi
}

base="${ARTIFACT_URL:-}"
if [ -z "$base" ]; then
  base=$(read_first_line "$url_file")
fi
base="${base:-https://artifact.jade.rip}"
base="${base%/}"

token="${ARTIFACT_TOKEN:-}"
if [ -z "$token" ]; then
  token=$(read_first_line "$token_file")
else
  token=$(trim "$token")
fi

# Pure-POSIX percent-encoding so query strings work on every curl version.
urlencode() {
  LC_ALL=C printf '%s' "$1" | od -An -tx1 -v | awk '
    BEGIN {
      for (i = 0; i < 16; i++) hex[substr("0123456789abcdef", i + 1, 1)] = i
    }
    {
      for (i = 1; i <= NF; i++) {
        s = tolower($i)
        n = hex[substr(s, 1, 1)] * 16 + hex[substr(s, 2, 1)]
        if ((n >= 48 && n <= 57) || (n >= 65 && n <= 90) || (n >= 97 && n <= 122) || n == 45 || n == 46 || n == 95 || n == 126) {
          printf "%c", n
        } else {
          printf "%%%s", toupper(s)
        }
      }
    }
  '
}

check_seg() {
  case "$2" in
    "" | *[!A-Za-z0-9_.-]* | . | ..) die "invalid $1: $2" ;;
  esac
}

tmpdir=""
cleanup() {
  [ -n "$tmpdir" ] && rm -rf "$tmpdir"
}
trap cleanup EXIT INT TERM

init_tmp() {
  if [ -z "$tmpdir" ]; then
    tmpdir=$(umask 077 && mktemp -d "${TMPDIR:-/tmp}/artifact.XXXXXX")
  fi
}

write_auth_cfg() {
  [ -n "$token" ] || die "no token: set ARTIFACT_TOKEN or put it in $token_file"
  init_tmp
  escaped=$(printf '%s' "$token" | sed 's/\\/\\\\/g; s/"/\\"/g')
  (umask 077 && printf 'header = "Authorization: Bearer %s"\n' "$escaped" >"$tmpdir/curl.cfg")
}

# call METHOD PATH [curl args...] -> writes response body to $body_file, fails on HTTP >= 400
call_to_file() {
  method="$1"
  path="$2"
  shift 2
  write_auth_cfg
  body_file="$tmpdir/body"
  err_file="$tmpdir/err"
  status=$(curl -sS -K "$tmpdir/curl.cfg" -X "$method" -o "$body_file" -w '%{http_code}' "$@" "$base$path" 2>"$err_file") || {
    err=$(tr '\n' ' ' <"$err_file")
    die "could not reach $base${err:+ ($err)}"
  }
  if [ "$status" -ge 400 ]; then
    die "$method $path failed (HTTP $status): $(cat "$body_file")"
  fi
}

call() {
  call_to_file "$@"
  cat "$body_file"
}

add_query() {
  q="$1" k="$2" v="$3"
  sep="?"
  [ -z "$q" ] || sep="&"
  printf '%s%s%s=%s' "$q" "$sep" "$k" "$(urlencode "$v")"
}

run_doctor() {
  command -v curl >/dev/null 2>&1 || die "curl not found in PATH"
  init_tmp
  err_file="$tmpdir/err"
  health_status=$(curl -sS -o /dev/null -w '%{http_code}' "$base/healthz" 2>"$err_file") || {
    err=$(tr '\n' ' ' <"$err_file")
    die "could not reach $base/healthz${err:+ ($err)}"
  }
  [ "$health_status" = "200" ] || die "$base/healthz returned HTTP $health_status"
  call_to_file GET /api/artifacts
  echo "ok: reachable and authenticated at $base"
}

cmd="${1:-}"
[ $# -gt 0 ] && shift

case "$cmd" in
  publish)
    file="" id="" title="" public="" pinned=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --id) id="${2:?--id needs a value}"; shift 2 ;;
        --title) title="${2:?--title needs a value}"; shift 2 ;;
        --public) public=true; shift ;;
        --private) public=false; shift ;;
        --pin) pinned=true; shift ;;
        --unpin) pinned=false; shift ;;
        -) [ -z "$file" ] || die "only one file can be published"; file="-"; shift ;;
        -*) die "unknown option $1" ;;
        *) [ -z "$file" ] || die "only one file can be published"; file="$1"; shift ;;
      esac
    done
    [ -n "$file" ] || usage
    [ "$file" = "-" ] || [ -f "$file" ] || die "no such file: $file"

    query=""
    [ -z "$title" ] || query=$(add_query "$query" title "$title")
    [ -z "$public" ] || query=$(add_query "$query" public "$public")
    [ -z "$pinned" ] || query=$(add_query "$query" pinned "$pinned")

    if [ -n "$id" ]; then
      check_seg "id" "$id"
      call_to_file PUT "/api/artifacts/$id$query" -H "Content-Type: text/html; charset=utf-8" --data-binary "@$file"
    else
      call_to_file POST "/api/artifacts$query" -H "Content-Type: text/html; charset=utf-8" --data-binary "@$file"
    fi
    # The URL is the last line, on its own, so it is easy to pick out.
    cat "$body_file"
    sed -n 's/.*"url":"\([^"]*\)".*/\1/p' "$body_file"
    ;;
  update)
    id="${1:-}"
    [ -n "$id" ] || usage
    shift
    check_seg "id" "$id"
    title="" public="" pinned=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --title) title="${2:?--title needs a value}"; shift 2 ;;
        --public) public=true; shift ;;
        --private) public=false; shift ;;
        --pin) pinned=true; shift ;;
        --unpin) pinned=false; shift ;;
        *) die "unknown option $1" ;;
      esac
    done
    query=""
    [ -z "$title" ] || query=$(add_query "$query" title "$title")
    [ -z "$public" ] || query=$(add_query "$query" public "$public")
    [ -z "$pinned" ] || query=$(add_query "$query" pinned "$pinned")
    [ -n "$query" ] || die "update requires --title, --public, --private, --pin, or --unpin"
    call_to_file PATCH "/api/artifacts/$id$query"
    cat "$body_file"
    sed -n 's/.*"url":"\([^"]*\)".*/\1/p' "$body_file"
    ;;
  list)
    query=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --all) query="?all=true"; shift ;;
        *) die "unknown option $1" ;;
      esac
    done
    call GET "/api/artifacts$query"
    ;;
  get)
    id="${1:?usage: artifact.sh get <id> [--version N]}"
    shift
    check_seg "id" "$id"
    version=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --version) version="${2:?--version needs a value}"; shift 2 ;;
        *) die "unknown option $1" ;;
      esac
    done
    query=""
    [ -z "$version" ] || query=$(add_query "$query" v "$version")
    call GET "/api/artifacts/$id$query"
    ;;
  versions)
    id="${1:?usage: artifact.sh versions <id>}"
    check_seg "id" "$id"
    call GET "/api/artifacts/$id/versions"
    ;;
  restore)
    id="${1:?usage: artifact.sh restore <id> [version]}"
    check_seg "id" "$id"
    version="${2:-}"
    query=""
    [ -z "$version" ] || query=$(add_query "$query" v "$version")
    call_to_file POST "/api/artifacts/$id/restore$query"
    cat "$body_file"
    sed -n 's/.*"url":"\([^"]*\)".*/\1/p' "$body_file"
    ;;
  delete)
    id="${1:?usage: artifact.sh delete <id> [--purge]}"
    shift
    check_seg "id" "$id"
    query=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --purge) query="?purge=true"; shift ;;
        *) die "unknown option $1" ;;
      esac
    done
    call DELETE "/api/artifacts/$id$query"
    ;;
  data)
    op="${1:-}" id="${2:-}" coll="${3:-}" key="${4:-}"
    [ -n "$id" ] && [ -n "$coll" ] || usage
    check_seg "id" "$id"
    check_seg "collection" "$coll"
    case "$op" in
      list) call GET "/data/$id/$coll" ;;
      get)
        [ -n "$key" ] || usage
        check_seg "key" "$key"
        call GET "/data/$id/$coll/$key"
        ;;
      set)
        [ -n "$key" ] && [ -n "${5:-}" ] || usage
        check_seg "key" "$key"
        [ "$5" = "-" ] || [ -f "$5" ] || die "no such file: $5"
        call PUT "/data/$id/$coll/$key" -H "Content-Type: application/json" --data-binary "@$5"
        ;;
      delete)
        [ -n "$key" ] || usage
        check_seg "key" "$key"
        call DELETE "/data/$id/$coll/$key"
        ;;
      *) usage ;;
    esac
    ;;
  register)
    command -v curl >/dev/null 2>&1 || die "curl not found in PATH"
    reg_base="${1:-${ARTIFACT_REGISTER_URL:-http://artifact}}"
    reg_base="${reg_base%/}"
    init_tmp
    body_file="$tmpdir/body"
    err_file="$tmpdir/err"
    status=$(curl -sS -X POST -o "$body_file" -w '%{http_code}' "$reg_base/register" 2>"$err_file") || {
      err=$(tr '\n' ' ' <"$err_file")
      die "could not reach $reg_base/register${err:+ ($err)}"
    }
    if [ "$status" -ge 400 ]; then
      die "POST /register failed (HTTP $status): $(cat "$body_file")"
    fi
    new_token=$(sed -n 's/.*"token":"\([^"]*\)".*/\1/p' "$body_file")
    [ -n "$new_token" ] || die "register response did not include a token: $(cat "$body_file")"
    device=$(sed -n 's/.*"device":"\([^"]*\)".*/\1/p' "$body_file")
    mkdir -p "$config_dir"
    (umask 077 && printf '%s\n' "$new_token" >"$token_file")
    token="$new_token"
    echo "registered device ${device:-unknown}; saved token to $token_file"
    run_doctor
    ;;
  doctor)
    run_doctor
    ;;
  *) usage ;;
esac
