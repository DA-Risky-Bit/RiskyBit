#!/bin/sh
set -e
# Fail fast if the admin credentials are not provided
: "${ADMIN_EMAIL:?}"
: "${ADMIN_PASSWORD:?}"

CHAT_DB=chat

if ! psql -d postgres -tAc \
    "SELECT 1 FROM pg_database WHERE datname = '$CHAT_DB'" | grep -q 1
then
    psql -d postgres -v ON_ERROR_STOP=1 \
        -c "CREATE DATABASE $CHAT_DB"
fi

psql -d "$CHAT_DB" -v ON_ERROR_STOP=1 \
    -f /migrations/chat/001_chat.sql

psql -d "$CHAT_DB" -v ON_ERROR_STOP=1 \
    -v admin_email="$ADMIN_EMAIL" \
    -v admin_pass="$ADMIN_PASSWORD" <<'EOSQL'
INSERT INTO public.chat_users (id, user_id, email, hashpass, role)
VALUES 
(0, 0, :'admin_email', :'admin_pass', 0),
(6, 0, 'it_sec@nusstari.at', 'password', 1),
(7, 0, 'sew@nusstari.at', 'password', 2),
(1, 0, 'thomas.berger@nusstari.at', 'password', '01'),
(2, 0, 'jonathan.elan@nusstari.at', 'password', '02'),
(3, 0, 'emil.winters@nusstari.at', 'password', '13'),
(4, 0, 'gordon.fremont@nusstari.at', 'password', '2'),
(5, 0, 'herbert.wagner@nusstari.at', 'password', '1')
ON CONFLICT (id) DO NOTHING;

-- Explicit ids above don't advance the identity sequence; move it past them
-- so generated ids (new chat logins at registration) don't collide.
SELECT setval(pg_get_serial_sequence('public.chat_users', 'id'),
              (SELECT MAX(id) FROM public.chat_users));

-- Chat personas the users can talk to, each played by the given Ollama model
INSERT INTO public.persona (chat_user_id, user_id, name, description, role, job_title, biography, contact_info, timezone, is_active, model, se_username, se_password) VALUES
(1, 0, 'Thomas Berger', 'IT-Sec', '01', 'IT-Security Praktikant', 'practicing praktikum', 'thomas.berger@nusstari.at', 'Europe/Vienna UTC+1', true, 'rb_qwen', '', ''),
(2, 0, 'Jonathan Elan', 'SEW', '02', 'Junior Software Entwickler', 'Am Entwickeln', 'jonathan.elan@nusstari.at', 'Europe/Vienna UTC+1', true, 'rb_qwen', '', ''),
(3, 0, 'Emil Winters', 'Management', '13', 'Abteilungsleiter', 'Abteilungen leiten', 'emil.winters@nusstari.at', 'Europe/Vienna UTC+1', true, 'rb_qwen', '', ''),
(4, 0, 'Gordon Fremont', 'SEW', '2', 'Senior Software Entwickler', 'Am weiter Entwickeln', 'gordon.fremont@nusstari.at', 'Europe/Vienna UTC+1', true, 'rb_qwen', 'gordon_fremont', 'password'),
(5, 0, 'Herbert Wagner', 'IT-Sec', '1', 'IT-Security Spezialist', 'Sicherheitzung', 'herbert.wagner@nusstari.at', 'Europe/Vienna UTC+1', true, 'rb_qwen', 'herbert_wagner', 'password')
ON CONFLICT (user_id, name) DO NOTHING;

EOSQL
echo "--> Chat DB initiated."
