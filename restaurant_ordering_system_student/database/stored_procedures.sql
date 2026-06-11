-- ============================================================
-- MEMBER FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION get_member_by_email(
    p_email VARCHAR
) RETURNS TABLE(
    member_id     INTEGER,
    username      VARCHAR,
    password_hash VARCHAR,
    role          VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT m.member_id, m.username, m.password_hash, mr.role
    FROM public.member m
    JOIN public.member_role mr ON m.member_id = mr.member_id
    WHERE m.email = p_email;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_member_by_username(
    p_username VARCHAR
) RETURNS TABLE(
    member_id     INTEGER,
    username      VARCHAR,
    email         VARCHAR,
    password_hash VARCHAR,
    first_name    VARCHAR,
    last_name     VARCHAR,
    role          VARCHAR
) AS $$
BEGIN
    RETURN QUERY
    SELECT m.member_id, m.username, m.email, m.password_hash, m.first_name, m.last_name, mr.role
    FROM public.member m
    LEFT JOIN public.member_role mr ON m.member_id = mr.member_id
    WHERE m.username = p_username;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION register_member(
    p_username      VARCHAR,
    p_email         VARCHAR,
    p_password_hash VARCHAR,
    p_first_name    VARCHAR,
    p_last_name     VARCHAR
) RETURNS TABLE(success BOOLEAN, message TEXT, member_id INTEGER) AS $$
DECLARE
    v_member_id INTEGER;
BEGIN
    IF p_username IS NULL OR TRIM(p_username) = '' THEN
        RETURN QUERY SELECT FALSE, 'Username cannot be empty.', NULL::INTEGER;
        RETURN;
    END IF;

    IF EXISTS (SELECT 1 FROM public.member WHERE username = p_username) THEN
        RETURN QUERY SELECT FALSE, 'Username already taken.', NULL::INTEGER;
        RETURN;
    END IF;

    IF EXISTS (SELECT 1 FROM public.member WHERE email = p_email) THEN
        RETURN QUERY SELECT FALSE, 'Email already registered.', NULL::INTEGER;
        RETURN;
    END IF;

    INSERT INTO public.member (username, email, password_hash, first_name, last_name)
    VALUES (p_username, p_email, p_password_hash, p_first_name, p_last_name)
    RETURNING member.member_id INTO v_member_id;

    INSERT INTO public.member_role (member_id, role) VALUES (v_member_id, 'USER');

    RETURN QUERY SELECT TRUE, 'Registration successful.', v_member_id;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- PRODUCT FUNCTIONS
-- ============================================================

DROP FUNCTION IF EXISTS get_all_products();

CREATE OR REPLACE FUNCTION get_all_products()
RETURNS TABLE(
    product_id   INTEGER,
    name         VARCHAR,
    description  TEXT,
    price        NUMERIC,
    category     VARCHAR,
    is_available BOOLEAN,
    created_at   TIMESTAMP,
    review_count BIGINT,
    avg_rating   NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT p.product_id, p.name, p.description, p.price, p.category, p.is_available, p.created_at,
           COUNT(f.feedback_id)::BIGINT,
           ROUND(AVG(f.rating), 1)
    FROM public.product p
    LEFT JOIN public.feedback f ON f.product_id = p.product_id
    GROUP BY p.product_id, p.name, p.description, p.price, p.category, p.is_available, p.created_at
    ORDER BY p.created_at DESC;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

DROP FUNCTION IF EXISTS get_product_by_id(INTEGER);

CREATE OR REPLACE FUNCTION get_product_by_id(
    p_product_id INTEGER
) RETURNS TABLE(
    product_id   INTEGER,
    name         VARCHAR,
    description  TEXT,
    price        NUMERIC,
    category     VARCHAR,
    is_available BOOLEAN,
    created_at   TIMESTAMP,
    review_count BIGINT,
    avg_rating   NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT p.product_id, p.name, p.description, p.price, p.category, p.is_available, p.created_at,
           COUNT(f.feedback_id)              AS review_count,
           ROUND(AVG(f.rating)::NUMERIC, 1) AS avg_rating
    FROM public.product p
    LEFT JOIN public.feedback f ON f.product_id = p.product_id
    WHERE p.product_id = p_product_id
    GROUP BY p.product_id, p.name, p.description, p.price, p.category, p.is_available, p.created_at;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- ORDER CHECK FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION check_member_order(
    p_member_id  INTEGER,
    p_product_id INTEGER
) RETURNS TABLE(has_order BOOLEAN) AS $$
BEGIN
    RETURN QUERY
    SELECT EXISTS (
        SELECT 1 FROM public.sale_order so
        JOIN public.sale_order_item soi ON so.order_id = soi.order_id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) AS has_order;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- ORDER FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION create_sale_order(
    p_member_id        INTEGER,
    p_product_id       INTEGER,
    p_quantity         INTEGER,
    p_delivery_address TEXT
) RETURNS TABLE(success BOOLEAN, message TEXT, order_id INTEGER) AS $$
DECLARE
    v_order_id   INTEGER;
    v_unit_price NUMERIC(10,2);
    v_subtotal   NUMERIC(10,2);
BEGIN
    IF p_quantity <= 0 THEN
        RETURN QUERY SELECT FALSE, 'Quantity must be at least 1.', NULL::INTEGER;
        RETURN;
    END IF;

    IF p_delivery_address IS NULL OR TRIM(p_delivery_address) = '' THEN
        RETURN QUERY SELECT FALSE, 'Delivery address cannot be empty.', NULL::INTEGER;
        RETURN;
    END IF;

    SELECT price INTO v_unit_price
    FROM public.product
    WHERE product_id = p_product_id AND is_available = TRUE;

    IF v_unit_price IS NULL THEN
        RETURN QUERY SELECT FALSE, 'Product not found or unavailable.', NULL::INTEGER;
        RETURN;
    END IF;

    v_subtotal := v_unit_price * p_quantity;

    INSERT INTO public.sale_order (member_id, total_amount, status, delivery_address)
    VALUES (p_member_id, v_subtotal, 'PACKING', p_delivery_address)
    RETURNING sale_order.order_id INTO v_order_id;

    INSERT INTO public.sale_order_item (order_id, product_id, quantity, unit_price, subtotal)
    VALUES (v_order_id, p_product_id, p_quantity, v_unit_price, v_subtotal);

    RETURN QUERY SELECT TRUE, 'Order placed successfully.', v_order_id;
END;
$$ LANGUAGE plpgsql;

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

    IF p_comment IS NULL OR TRIM(p_comment) = '' THEN
        RETURN QUERY SELECT FALSE, 'Comment cannot be empty.';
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

    IF p_comment IS NULL OR TRIM(p_comment) = '' THEN
        RETURN QUERY SELECT FALSE, 'Comment cannot be empty.';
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


-- ============================================================
-- GET FEEDBACK BY PRODUCT FUNCTION
-- ============================================================

DROP FUNCTION IF EXISTS get_feedback_by_product(INTEGER);

CREATE OR REPLACE FUNCTION get_feedback_by_product(
    p_product_id INTEGER
) RETURNS TABLE(
    feedback_id  INTEGER,
    member_id    INTEGER,
    username     VARCHAR,
    product_id   INTEGER,
    rating       INTEGER,
    comment      TEXT,
    created_at   TIMESTAMP,
    updated_at   TIMESTAMP,
    total_count  BIGINT,
    avg_rating   NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT f.feedback_id, f.member_id, m.username, f.product_id,
           f.rating, f.comment, f.created_at, f.updated_at,
           COUNT(f.feedback_id) OVER ()::BIGINT,
           ROUND(AVG(f.rating::NUMERIC) OVER (), 1)
    FROM public.feedback f
    JOIN public.member m ON f.member_id = m.member_id
    WHERE f.product_id = p_product_id
    ORDER BY f.updated_at DESC;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- PRODUCT CATEGORIES FUNCTION
-- ============================================================

CREATE OR REPLACE FUNCTION get_product_categories()
RETURNS TABLE(category VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT p.category
    FROM public.product p
    WHERE p.category IS NOT NULL
    ORDER BY p.category;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- DASHBOARD FUNCTION
-- ============================================================

DROP FUNCTION IF EXISTS get_sale_order_summary(DATE, DATE, VARCHAR, VARCHAR, VARCHAR);

CREATE OR REPLACE FUNCTION get_sale_order_summary(
    p_start_date  DATE    DEFAULT NULL,
    p_end_date    DATE    DEFAULT NULL,
    p_category    VARCHAR DEFAULT NULL,
    p_sort_by     VARCHAR DEFAULT 'order_date',
    p_sort_order  VARCHAR DEFAULT 'DESC'
) RETURNS TABLE(
    order_id            INTEGER,
    customer_name       VARCHAR,
    order_date          TIMESTAMP,
    total_amount        NUMERIC,
    status              VARCHAR,
    cancellation_reason TEXT,
    product_count       BIGINT,
    products_ordered    TEXT
) AS $$
DECLARE
    sql             TEXT;
    safe_sort_by    VARCHAR;
    safe_sort_order VARCHAR;
BEGIN
    -- Whitelist sort_by to prevent SQL injection
    safe_sort_by := CASE p_sort_by
        WHEN 'total_amount'  THEN 'so.total_amount'
        WHEN 'customer_name' THEN 'm.username'
        WHEN 'status'        THEN 'so.status'
        ELSE 'so.order_date'
    END;

    safe_sort_order := CASE UPPER(p_sort_order)
        WHEN 'ASC' THEN 'ASC'
        ELSE 'DESC'
    END;

    sql := '
        SELECT
            so.order_id,
            m.username AS customer_name,
            so.order_date,
            so.total_amount,
            so.status,
            so.cancellation_reason,
            SUM(soi.quantity) AS product_count,
            STRING_AGG(DISTINCT p.name, '', '') AS products_ordered
        FROM public.sale_order so
        JOIN public.member m ON so.member_id = m.member_id
        JOIN public.sale_order_item soi ON so.order_id = soi.order_id
        JOIN public.product p ON soi.product_id = p.product_id
        WHERE 1=1
    ';

    IF p_start_date IS NOT NULL THEN
        sql := sql || ' AND so.order_date >= ' || quote_literal(p_start_date::TEXT);
    END IF;

    IF p_end_date IS NOT NULL THEN
        sql := sql || ' AND so.order_date < (' || quote_literal(p_end_date::TEXT) || '::DATE + INTERVAL ''1 day'')';
    END IF;

    IF p_category IS NOT NULL AND p_category <> '' THEN
        sql := sql || ' AND p.category = ' || quote_literal(p_category);
    END IF;

    sql := sql || '
        GROUP BY so.order_id, m.username, so.order_date, so.total_amount, so.status, so.cancellation_reason
        ORDER BY ' || safe_sort_by || ' ' || safe_sort_order;

    RETURN QUERY EXECUTE sql;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- SCHEMA CHANGE: add cancellation_reason column (safe to re-run)
-- ============================================================
ALTER TABLE public.sale_order ADD COLUMN IF NOT EXISTS cancellation_reason TEXT;


-- ============================================================
-- ORDER STATUS MANAGEMENT FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION get_member_order_for_product(
    p_member_id  INTEGER,
    p_product_id INTEGER
) RETURNS TABLE(
    packing_order_id INTEGER,
    has_completed    BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        (SELECT so.order_id
         FROM public.sale_order so
         JOIN public.sale_order_item soi ON so.order_id = soi.order_id
         WHERE so.member_id = p_member_id
           AND soi.product_id = p_product_id
           AND so.status = 'PACKING'
         ORDER BY so.order_date DESC
         LIMIT 1) AS packing_order_id,
        EXISTS (
            SELECT 1
            FROM public.sale_order so
            JOIN public.sale_order_item soi ON so.order_id = soi.order_id
            WHERE so.member_id = p_member_id
              AND soi.product_id = p_product_id
              AND so.status = 'COMPLETED'
        ) AS has_completed;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

DROP FUNCTION IF EXISTS update_order_status(INTEGER, VARCHAR);

CREATE OR REPLACE FUNCTION update_order_status(
    p_order_id INTEGER,
    p_status   VARCHAR,
    p_reason   TEXT DEFAULT NULL
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
DECLARE
    v_product_id INTEGER;
BEGIN
    IF p_status NOT IN ('PACKING', 'COMPLETED', 'CANCELLED') THEN
        RETURN QUERY SELECT FALSE, 'Invalid status. Must be PACKING, COMPLETED, or CANCELLED.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.sale_order WHERE order_id = p_order_id) THEN
        RETURN QUERY SELECT FALSE, 'Order not found.';
        RETURN;
    END IF;

    IF p_status = 'CANCELLED' AND (p_reason IS NULL OR TRIM(p_reason) = '') THEN
        RETURN QUERY SELECT FALSE, 'Cancellation reason is required.';
        RETURN;
    END IF;

    UPDATE public.sale_order
    SET status = p_status,
        cancellation_reason = CASE WHEN p_status = 'CANCELLED' THEN TRIM(p_reason) ELSE cancellation_reason END
    WHERE order_id = p_order_id;

    IF p_status = 'CANCELLED' AND TRIM(p_reason) = 'Out of Stock' THEN
        SELECT soi.product_id INTO v_product_id
        FROM public.sale_order_item soi
        WHERE soi.order_id = p_order_id
        LIMIT 1;

        IF v_product_id IS NOT NULL THEN
            UPDATE public.product SET is_available = FALSE WHERE product_id = v_product_id;
        END IF;
    END IF;

    RETURN QUERY SELECT TRUE, 'Order status updated to ' || p_status || '.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION cancel_order(
    p_order_id  INTEGER,
    p_member_id INTEGER
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.sale_order WHERE order_id = p_order_id) THEN
        RETURN QUERY SELECT FALSE, 'Order not found.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.sale_order WHERE order_id = p_order_id AND member_id = p_member_id) THEN
        RETURN QUERY SELECT FALSE, 'You can only cancel your own orders.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.sale_order WHERE order_id = p_order_id AND status = 'PACKING') THEN
        RETURN QUERY SELECT FALSE, 'Only orders with PACKING status can be cancelled.';
        RETURN;
    END IF;

    UPDATE public.sale_order SET status = 'CANCELLED' WHERE order_id = p_order_id;

    RETURN QUERY SELECT TRUE, 'Order cancelled successfully.';
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

DROP FUNCTION IF EXISTS get_member_orders(INTEGER);

CREATE OR REPLACE FUNCTION get_member_orders(
    p_member_id INTEGER
) RETURNS TABLE(
    order_id            INTEGER,
    order_date          TIMESTAMP,
    status              VARCHAR,
    total_amount        NUMERIC,
    delivery_address    TEXT,
    cancellation_reason TEXT,
    product_id          INTEGER,
    product_name        VARCHAR,
    quantity            INTEGER,
    unit_price          NUMERIC,
    subtotal            NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        so.order_id,
        so.order_date,
        so.status,
        so.total_amount,
        so.delivery_address,
        so.cancellation_reason,
        p.product_id,
        p.name         AS product_name,
        soi.quantity,
        soi.unit_price,
        soi.subtotal
    FROM public.sale_order so
    JOIN public.sale_order_item soi ON so.order_id  = soi.order_id
    JOIN public.product         p   ON soi.product_id = p.product_id
    WHERE so.member_id = p_member_id
    ORDER BY so.order_date DESC;
END;
$$ LANGUAGE plpgsql;


-- ============================================================
-- PRODUCT AVAILABILITY FUNCTIONS
-- ============================================================

CREATE OR REPLACE FUNCTION update_product_availability(
    p_product_id   INTEGER,
    p_is_available BOOLEAN
) RETURNS TABLE(success BOOLEAN, message TEXT) AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM public.product WHERE product_id = p_product_id) THEN
        RETURN QUERY SELECT FALSE, 'Product not found.';
        RETURN;
    END IF;

    UPDATE public.product SET is_available = p_is_available WHERE product_id = p_product_id;

    RETURN QUERY SELECT TRUE,
        CASE WHEN p_is_available THEN 'Product marked as available.'
             ELSE 'Product marked as unavailable.' END;
END;
$$ LANGUAGE plpgsql;

-- ------------------------------------------------------------

CREATE OR REPLACE FUNCTION get_unavailable_products()
RETURNS TABLE(
    product_id   INTEGER,
    name         VARCHAR,
    category     VARCHAR,
    price        NUMERIC
) AS $$
BEGIN
    RETURN QUERY
    SELECT p.product_id, p.name, p.category, p.price
    FROM public.product p
    WHERE p.is_available = FALSE
    ORDER BY p.name;
END;
$$ LANGUAGE plpgsql;
