#!/bin/sh
set -e
: "${ADMIN_EMAIL:?}"
: "${ADMIN_PASSWORD:?}"

psql -v ON_ERROR_STOP=1 \
     -v admin_email="$ADMIN_EMAIL" \
     -v admin_pass="$ADMIN_PASSWORD" <<'EOSQL'
INSERT INTO public.users (id, username, email, role, hashpass)
OVERRIDING SYSTEM VALUE
VALUES (0, 'admin', :'admin_email', 1, :'admin_pass')
ON CONFLICT (id) DO NOTHING;

INSERT INTO public.lobby_code (code)
VALUES (public.generate_lobby_code())
ON CONFLICT (id) DO NOTHING;
EOSQL
echo "--> Admin user and lobby code ensured."
