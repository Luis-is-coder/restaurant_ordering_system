-- ============================================================
-- FEEDBACK FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION create_feedback(
    p_member_id  INTEGER,
    p_product_id INTEGER,
    p_rating     INTEGER,
    p_comment    TEXT
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN QUERY SELECT FALSE, 'Rating must be between 1 and 5.';
        RETURN;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.sale_order so
        JOIN public.sale_order_item soi ON so.order_id = soi.order_id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RETURN QUERY SELECT FALSE, 'You can only submit feedback for products from a completed order.';
        RETURN;
    END IF;

    IF EXISTS (
        SELECT 1 FROM public.feedback
        WHERE member_id = p_member_id AND product_id = p_product_id
    ) THEN
        RETURN QUERY SELECT FALSE, 'You have already submitted feedback for this product.';
        RETURN;
    END IF;

    INSERT INTO public.feedback (member_id, product_id, rating, comment)
    VALUES (p_member_id, p_product_id, p_rating, p_comment);

    RETURN QUERY SELECT TRUE, 'Feedback submitted successfully.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION update_feedback(
    p_feedback_id INTEGER,
    p_member_id   INTEGER,
    p_rating      INTEGER,
    p_comment     TEXT
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN QUERY SELECT FALSE, 'Rating must be between 1 and 5.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id) THEN
        RETURN QUERY SELECT FALSE, 'Feedback not found.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id AND member_id = p_member_id) THEN
        RETURN QUERY SELECT FALSE, 'You can only update your own feedback.';
        RETURN;
    END IF;

    UPDATE public.feedback
    SET rating = p_rating, comment = p_comment, updated_at = CURRENT_TIMESTAMP
    WHERE feedback_id = p_feedback_id AND member_id = p_member_id;

    RETURN QUERY SELECT TRUE, 'Feedback updated successfully.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION delete_feedback(
    p_feedback_id INTEGER,
    p_member_id   INTEGER
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id) THEN
        RETURN QUERY SELECT FALSE, 'Feedback not found.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id AND member_id = p_member_id) THEN
        RETURN QUERY SELECT FALSE, 'You can only delete your own feedback.';
        RETURN;
    END IF;

    DELETE FROM public.feedback WHERE feedback_id = p_feedback_id AND member_id = p_member_id;

    RETURN QUERY SELECT TRUE, 'Feedback deleted successfully.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_feedback(
    p_member_id INTEGER
) RETURNS TABLE(
    feedback_id  INTEGER,
    product_id   INTEGER,
    product_name VARCHAR,
    rating       INTEGER,
    comment      TEXT,
    created_at   TIMESTAMP,
    updated_at   TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT f.feedback_id, f.product_id, p.name, f.rating, f.comment, f.created_at, f.updated_at
    FROM public.feedback f
    JOIN public.product p ON f.product_id = p.product_id
    WHERE f.member_id = p_member_id
    ORDER BY f.updated_at DESC;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- RESPONSE FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION create_response(
    p_feedback_id   INTEGER,
    p_member_id     INTEGER,
    p_response_text TEXT
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF p_response_text IS NULL OR TRIM(p_response_text) = '' THEN
        RETURN QUERY SELECT FALSE, 'Response text cannot be empty.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id) THEN
        RETURN QUERY SELECT FALSE, 'Feedback not found.';
        RETURN;
    END IF;

    IF EXISTS (SELECT 1 FROM public.feedback WHERE feedback_id = p_feedback_id AND member_id = p_member_id) THEN
        RETURN QUERY SELECT FALSE, 'You cannot respond to your own feedback.';
        RETURN;
    END IF;

    INSERT INTO public.feedback_response (feedback_id, member_id, response_text)
    VALUES (p_feedback_id, p_member_id, TRIM(p_response_text));

    RETURN QUERY SELECT TRUE, 'Response submitted successfully.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_response(
    p_feedback_id INTEGER
) RETURNS TABLE(
    response_id   INTEGER,
    feedback_id   INTEGER,
    member_id     INTEGER,
    username      VARCHAR,
    response_text TEXT,
    created_at    TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT fr.response_id, fr.feedback_id, fr.member_id, m.username, fr.response_text, fr.created_at
    FROM public.feedback_response fr
    JOIN public.member m ON fr.member_id = m.member_id
    WHERE fr.feedback_id = p_feedback_id
    ORDER BY fr.created_at ASC;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION delete_response(
    p_response_id INTEGER,
    p_member_id   INTEGER
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.feedback_response WHERE response_id = p_response_id) THEN
        RETURN QUERY SELECT FALSE, 'Response not found.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.feedback_response WHERE response_id = p_response_id AND member_id = p_member_id) THEN
        RETURN QUERY SELECT FALSE, 'You can only delete your own responses.';
        RETURN;
    END IF;

    DELETE FROM public.feedback_response WHERE response_id = p_response_id AND member_id = p_member_id;

    RETURN QUERY SELECT TRUE, 'Response deleted successfully.';
END;
$$ LANGUAGE plpgsql;
