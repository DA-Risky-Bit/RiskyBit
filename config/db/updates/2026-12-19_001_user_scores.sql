CREATE TABLE IF NOT EXISTS public.user_scores (
    user_id         integer     NOT NULL,
    points          integer     NOT NULL DEFAULT 0,
    solved_phases   integer     NOT NULL DEFAULT 0,
    started_at      timestamptz NOT NULL DEFAULT now(),
    last_solved_at  timestamptz,
    CONSTRAINT pk_user_scores PRIMARY KEY (user_id),
    CONSTRAINT fk_user_scores_user FOREIGN KEY (user_id)
        REFERENCES public.users (id) ON DELETE CASCADE,
    CONSTRAINT ck_user_scores_points CHECK (points >= 0),
    CONSTRAINT ck_user_scores_solved_phases CHECK (solved_phases >= 0)
);
