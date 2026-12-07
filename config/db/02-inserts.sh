#!/bin/sh
set -e
# Fail fast if the admin credentials are not provided
: "${ADMIN_EMAIL:?}"
: "${ADMIN_PASSWORD:?}"

psql -v ON_ERROR_STOP=1 \
     -v admin_email="$ADMIN_EMAIL" \
     -v admin_pass="$ADMIN_PASSWORD" <<'EOSQL'
-- Admin account with the fixed id 0 (OVERRIDING SYSTEM VALUE lets us set the identity column).
-- The password goes in as cleartext; the enforce_secure_pwd_storage trigger bcrypt-hashes it.
-- Skipped if the admin already exists, so this script is safe to run on every boot.
INSERT INTO public.users (id, username, email, role, hashpass)
OVERRIDING SYSTEM VALUE
VALUES (0, 'admin', :'admin_email', 1, :'admin_pass')
ON CONFLICT (id) DO NOTHING;

-- Initial lobby code. lobby_code is a singleton (id is always true),
-- so an existing code is kept and never overwritten here.
INSERT INTO public.lobby_code (code)
VALUES (public.generate_lobby_code())
ON CONFLICT (id) DO NOTHING;

-- Queue a container for every active user that has never had a 'create' job,
-- e.g. users that existed before the container_jobs triggers.
-- New users are already queued by the users_enqueue_container_create trigger.
INSERT INTO public.container_jobs (user_id, action)
SELECT u.id, 'create'
  FROM public.users u
 WHERE u.deleted_at IS NULL
   AND NOT EXISTS (
        SELECT 1 FROM public.container_jobs j
         WHERE j.user_id = u.id AND j.action = 'create'
   )
ON CONFLICT DO NOTHING;

-- Wake the container worker so it picks up the backfilled jobs right away
SELECT pg_notify('container_jobs', 'backfill');

-- Chat personas the users can talk to, each played by the given Ollama model
<<<<<<< Updated upstream
INSERT INTO public.persona (name, description, job_title, biography, contact_info, timezone, model) VALUES
('Thomas Berger', 'IT-Security', 'IT-Security Lead', 'Experienced in cybersecurity and risk management.', 'thomas.berger@example.com', 'Europe/Vienna UTC+1', 'rb_qwen'),
('Sabine Gruber', 'Personal', 'HR-Manager', 'Dedicated to providing excellent customer service.', 'sabine.gruber@example.com', 'Europe/Vienna UTC+1', 'rb_qwen'),
('Maria Huber', 'PR', 'PR-Manager', 'Skilled in media relations and brand management.', 'maria.huber@example.com', 'Europe/Vienna UTC+1', 'rb_qwen');

||||||| Stash base
=======
INSERT INTO public.persona (name, description, model) VALUES
('Thomas Berger', 'IT-Security', 'rb_qwen'),
('Sabine Gruber', 'Personal', 'rb_qwen'),
('Maria Huber', 'PR', 'rb_qwen');
>>>>>>> Stashed changes
EOSQL
echo "--> Admin user and lobby code ensured."
