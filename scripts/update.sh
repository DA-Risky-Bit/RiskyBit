#!/usr/bin/env bash

SECRETS_FILE="/etc/riskybit-secrets.gpg"
HOST_KEY_FILE="/etc/riskybit-host.key"
ENV_FILE="/etc/docker-app.env"

set -e
set -o pipefail
step="starting up"
on_err() { echo "Error: update failed while ${step} (exit $1) at line $2: $3" >&2; }
trap 'on_err $? $LINENO "$BASH_COMMAND"' ERR

die() { echo "Error: $1" >&2; exit "${2:-1}"; }

# Run a command as the owner of the project directory instead of root,
# so files git creates (objects, refs, submodules...) are not owned by root.
as_repo_owner() {
    if [ "$EUID" -eq "$REPO_UID" ]; then
        "$@"
    elif [ "$EUID" -eq 0 ]; then
        # Already root: drop straight to the owner. No sudo/doas, no password.
        : "${REPO_GID:=$(stat -c %g .)}"
        : "${REPO_HOME:=$(awk -F: -v u="$REPO_UID" '$3 == u { print $6; exit }' /etc/passwd)}"
        [ -n "$REPO_GID" ] && [ -n "$REPO_HOME" ] \
            || die "could not look up the group or home directory of $REPO_USER."
        setpriv --reuid="$REPO_UID" --regid="$REPO_GID" --init-groups \
            env HOME="$REPO_HOME" USER="$REPO_USER" LOGNAME="$REPO_USER" "$@"
    else
        die "cannot run git as $REPO_USER: run this script as root or as $REPO_USER."
    fi
}

# Helper to parse key=value lines into an associative array
parse_env() {
    local -n _arr=$1
    shift
    while IFS='=' read -r key val; do
        [[ -z "$key" || "$key" =~ ^# ]] && continue
        # Trim leading/trailing whitespace or quotes if needed
        key=$(echo "$key" | xargs)
        val=$(echo "$val" | xargs)
        for target in "$@"; do
            if [[ "$key" == "$target" ]]; then
                _arr[$key]="$val"
            fi
        done
    done
}

dev=0
gpu=2
for a in "$@"; do
  case $a in
    --dev)  dev=1 ;;
    amd)    gpu=0 ;;
    nvidia) gpu=1 ;;
    null)   gpu=2 ;;
    *) die "unknown option: $a (supported: --dev, amd, nvidia, null)" 2 ;;
  esac
done

if [ "$EUID" -ne 0 ]; then
    die "this script must be run as root. Run it via the main script or with sudo."
fi

step="running pre-flight checks"
for cmd in docker git find sed grep gpg stat; do
    command -v "$cmd" >/dev/null 2>&1 || die "required command not found: $cmd"
done
docker compose version >/dev/null 2>&1 \
    || die "the 'docker compose' plugin is not available. Install Docker Compose v2."
docker info >/dev/null 2>&1 \
    || die "cannot connect to the Docker daemon. Is it running, and do you have permission to use it?"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || die "'$(pwd)' is not inside a git repository. Run update from the project directory."
[ -d config ] || die "config directory not found in '$(pwd)'. Run this from the project directory."

# Only now do we know we're in the project directory, so read its owner here
REPO_UID=$(stat -c %u .)
REPO_GID=$(stat -c %g .)
REPO_USER=$(stat -c %U .)
REPO_HOME=$(getent passwd "$REPO_UID" 2>/dev/null | cut -d: -f6) || true
[ -n "$REPO_HOME" ] || REPO_HOME=$(awk -F: -v u="$REPO_UID" '$3 == u { print $6; exit }' /etc/passwd)
if [ "$EUID" -eq 0 ] && [ "$REPO_UID" -ne 0 ]; then
    command -v setpriv >/dev/null 2>&1 \
        || die "required command not found: setpriv (part of util-linux; needed to run git as $REPO_USER)"
    [ -n "$REPO_HOME" ] || die "could not find the home directory of $REPO_USER."
fi

step="checking setup configuration"
for f in "$SECRETS_FILE" "$HOST_KEY_FILE" "$ENV_FILE"; do
    [ -f "$f" ] || die "$f is missing. Please run the setup command first."
done

compose_files="-f ./docker-compose.yaml"
if [[ $gpu -eq 0 ]]; then
    compose_files="$compose_files -f ./compose.amd.yaml"
elif [[ $gpu -eq 1 ]]; then
    compose_files="$compose_files -f ./compose.nvidia.yaml"
fi

step="pulling Github commits"
echo "Pulling last Github commits..."
as_repo_owner git fetch >/dev/null
as_repo_owner git pull --ff-only >/dev/null \
    || die "git pull failed (local changes or diverged branch?). Resolve it manually and re-run update."

if [ $dev -eq 1 ]; then
    step="updating git submodules"
    echo "Updating git submodules..."
    as_repo_owner git submodule sync --recursive >/dev/null
    as_repo_owner git submodule update --init --recursive --remote >/dev/null
    as_repo_owner git submodule foreach --recursive 'git switch main >/dev/null && git pull --ff-only >/dev/null'
fi

step="preparing config files"
echo "Preparing files for docker..."
trap - ERR; set +e
as_repo_owner find config -type f -exec sh -c '
    for f; do
        grep -qI . "$f" && sed -i "s/\r$//" "$f"
    done
' sh {} +
set -e; trap 'on_err $? $LINENO "$BASH_COMMAND"' ERR

step="reading $ENV_FILE"
declare -A APP_ENV=()
parse_env APP_ENV ADMIN_EMAIL DOMAIN < "$ENV_FILE"
[ -n "${APP_ENV[ADMIN_EMAIL]:-}" ] || die "ADMIN_EMAIL is missing in $ENV_FILE. Re-run the setup command."
[ -n "${APP_ENV[DOMAIN]:-}" ]      || die "DOMAIN is missing in $ENV_FILE. Re-run the setup command."
ADMIN_EMAIL="${APP_ENV[ADMIN_EMAIL]}"
DOMAIN="${APP_ENV[DOMAIN]}"
export ADMIN_EMAIL DOMAIN

step="decrypting secrets"
if ! secrets_plain=$(gpg --batch --decrypt --passphrase-file "$HOST_KEY_FILE" "$SECRETS_FILE" 2>/dev/null); then
    die "could not decrypt $SECRETS_FILE (wrong or damaged $HOST_KEY_FILE?). Re-run the setup command."
fi

secret_keys=(ADMIN_PASSWORD DB_PASS JWT_SECRET CSRF_SECRET INTERNAL_SECRET)
declare -A SECRETS=()
parse_env SECRETS "${secret_keys[@]}" <<<"$secrets_plain"
unset secrets_plain
for k in "${secret_keys[@]}"; do
    [ -n "${SECRETS[$k]:-}" ] || die "$k is missing or empty in the decrypted secrets. Re-run the setup command."
done

ADMIN_PASSWORD="${SECRETS[ADMIN_PASSWORD]}"
DB_PASS="${SECRETS[DB_PASS]}"
JWT_SECRET="${SECRETS[JWT_SECRET]}"
CSRF_SECRET="${SECRETS[CSRF_SECRET]}"
INTERNAL_SECRET="${SECRETS[INTERNAL_SECRET]}"
export ADMIN_PASSWORD DB_PASS JWT_SECRET CSRF_SECRET INTERNAL_SECRET

step="updating docker images"
echo "Updating docker images..."
if [ $dev -eq 1 ]; then
    docker compose $compose_files build
    docker compose $compose_files pull traefik db ollama
else
    docker compose $compose_files pull
fi

# Clean up sensitive vars from memory environment
unset ADMIN_PASSWORD DB_PASS JWT_SECRET CSRF_SECRET INTERNAL_SECRET

step="checking running containers"
if [ -n "$(docker compose ps -q 2>/dev/null)" ]; then
    echo ""
    echo "Update finished. Containers are still running the old images."
    echo "Run './riskybit.sh run' to recreate them with the updated images."
else
    echo ""
    echo "Update finished. Run './riskybit.sh run' to start the project."
fi

exit 0
