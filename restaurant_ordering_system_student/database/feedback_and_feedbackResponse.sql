CREATE TABLE public.feedback (
    feedback_id  SERIAL PRIMARY KEY,
    member_id    INTEGER NOT NULL
                     REFERENCES public.member(member_id) ON DELETE CASCADE,
    product_id   INTEGER NOT NULL
                     REFERENCES public.product(product_id) ON DELETE CASCADE,
    rating       INTEGER NOT NULL
                     CONSTRAINT feedback_rating_check CHECK (rating BETWEEN 1 AND 5),
    comment      TEXT,
    created_at   TIMESTAMP WITHOUT TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at   TIMESTAMP WITHOUT TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT feedback_member_product_unique UNIQUE (member_id, product_id)
);

CREATE TABLE public.feedback_response (
    response_id   SERIAL PRIMARY KEY,
    feedback_id   INTEGER NOT NULL
                      REFERENCES public.feedback(feedback_id) ON DELETE CASCADE,
    member_id     INTEGER NOT NULL
                      REFERENCES public.member(member_id) ON DELETE CASCADE,
    response_text TEXT NOT NULL,
    created_at    TIMESTAMP WITHOUT TIME ZONE DEFAULT CURRENT_TIMESTAMP
);