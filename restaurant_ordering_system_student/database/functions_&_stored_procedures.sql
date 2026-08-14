--
-- PostgreSQL database dump
--

\restrict JoOK8BRJVejwiC7zUMgI2JIJJ9g4lVuf4czgIkkoif1I1g1fdGFvgIPUtEUHRex

-- Dumped from database version 18.4
-- Dumped by pg_dump version 18.4

-- Started on 2026-08-14 18:18:17

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 245 (class 1255 OID 36440)
-- Name: cancel_order(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.cancel_order(p_order_id integer, p_member_id integer) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 246 (class 1255 OID 36441)
-- Name: check_member_order(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.check_member_order(p_member_id integer, p_product_id integer) RETURNS TABLE(has_order boolean)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 260 (class 1255 OID 36442)
-- Name: create_feedback(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_feedback(p_member_id integer, p_product_id integer, p_rating integer, p_comment text) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
BEGIN

    -- Check 1: Validate rating range 
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN QUERY SELECT FALSE, 'Rating must be between 1 and 5.';
        RETURN;
    END IF;

    -- Check 2: Validate comment is not empty
    IF p_comment IS NULL OR TRIM(p_comment) = '' THEN
        RETURN QUERY SELECT FALSE, 'Comment cannot be empty.';
        RETURN;
    END IF;

    -- Check 3: Ensure the member has completed an order for the product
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

    -- Check 4: Ensure the member has not already submitted feedback for the product
    IF EXISTS (
        SELECT 1 FROM public.feedback
        WHERE member_id = p_member_id AND product_id = p_product_id
    ) THEN
        RETURN QUERY SELECT FALSE, 'You have already submitted feedback for this product.';
        RETURN;
    END IF;

    -- All checks passed, insert the feedback
    INSERT INTO public.feedback (member_id, product_id, rating, comment)
    VALUES (p_member_id, p_product_id, p_rating, p_comment);

    RETURN QUERY SELECT TRUE, 'Feedback submitted successfully.';
END;
$$;


--
-- TOC entry 261 (class 1255 OID 36443)
-- Name: create_response(integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_response(p_feedback_id integer, p_member_id integer, p_response_text text) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 262 (class 1255 OID 36444)
-- Name: create_sale_order(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.create_sale_order(p_member_id integer, p_product_id integer, p_quantity integer, p_delivery_address text) RETURNS TABLE(success boolean, message text, order_id integer)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 263 (class 1255 OID 36445)
-- Name: delete_feedback(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_feedback(p_feedback_id integer, p_member_id integer) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN

    SELECT member_id INTO v_owner_id
    FROM public.feedback
    WHERE feedback_id = p_feedback_id;


    -- Check 1: Feedback exists
    IF v_owner_id IS NULL THEN
        RETURN QUERY SELECT FALSE, 'Feedback not found.';
        RETURN;
    END IF;

    -- Check 2: Ownership
    IF v_owner_id <> p_member_id THEN
        RETURN QUERY SELECT FALSE, 'You can only delete your own feedback.';
        RETURN;
    END IF;

    -- All checks passed, delete feedback
    DELETE FROM public.feedback WHERE feedback_id = p_feedback_id AND member_id = p_member_id;

    RETURN QUERY SELECT TRUE, 'Feedback deleted successfully.';
END;
$$;


--
-- TOC entry 241 (class 1255 OID 36446)
-- Name: delete_response(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.delete_response(p_response_id integer, p_member_id integer) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 242 (class 1255 OID 36447)
-- Name: get_all_products(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_all_products() RETURNS TABLE(product_id integer, name character varying, description text, price numeric, category character varying, is_available boolean, created_at timestamp without time zone, review_count bigint, avg_rating numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 243 (class 1255 OID 36448)
-- Name: get_feedback(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_feedback(p_member_id integer) RETURNS TABLE(feedback_id integer, product_id integer, product_name character varying, rating integer, comment text, created_at timestamp without time zone, updated_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT f.feedback_id, f.product_id, p.name, f.rating, f.comment, f.created_at, f.updated_at
    FROM public.feedback f
    JOIN public.product p ON f.product_id = p.product_id
    WHERE f.member_id = p_member_id
    ORDER BY f.updated_at DESC;
END;
$$;


--
-- TOC entry 251 (class 1255 OID 36449)
-- Name: get_feedback_by_product(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_feedback_by_product(p_product_id integer) RETURNS TABLE(feedback_id integer, member_id integer, username character varying, product_id integer, rating integer, comment text, created_at timestamp without time zone, updated_at timestamp without time zone, total_count bigint, avg_rating numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT f.feedback_id, f.member_id, m.username, f.product_id,
        f.rating, f.comment, f.created_at, f.updated_at,
        (SELECT COUNT(*)::BIGINT FROM public.feedback fb2 WHERE fb2.product_id = p_product_id),
        (SELECT ROUND(AVG(fb3.rating), 1) FROM public.feedback fb3 WHERE fb3.product_id = p_product_id)
    FROM public.feedback f
    JOIN public.member m ON f.member_id = m.member_id
    WHERE f.product_id = p_product_id
    ORDER BY f.updated_at DESC;
END;
$$;


--
-- TOC entry 258 (class 1255 OID 36450)
-- Name: get_member_by_email(character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_member_by_email(p_email character varying) RETURNS TABLE(member_id integer, username character varying, password_hash character varying, role character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT m.member_id, m.username, m.password_hash, mr.role
    FROM public.member m
    JOIN public.member_role mr ON m.member_id = mr.member_id
    WHERE m.email = p_email;
END;
$$;


--
-- TOC entry 244 (class 1255 OID 36451)
-- Name: get_member_by_username(character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_member_by_username(p_username character varying) RETURNS TABLE(member_id integer, username character varying, email character varying, password_hash character varying, first_name character varying, last_name character varying, role character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT m.member_id, m.username, m.email, m.password_hash, m.first_name, m.last_name, mr.role
    FROM public.member m
    LEFT JOIN public.member_role mr ON m.member_id = mr.member_id
    WHERE m.username = p_username;
END;
$$;


--
-- TOC entry 264 (class 1255 OID 36452)
-- Name: get_member_order_for_product(integer, integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_member_order_for_product(p_member_id integer, p_product_id integer) RETURNS TABLE(packing_order_id integer, has_completed boolean)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 265 (class 1255 OID 36453)
-- Name: get_member_orders(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_member_orders(p_member_id integer) RETURNS TABLE(order_id integer, order_date timestamp without time zone, status character varying, total_amount numeric, delivery_address text, product_id integer, product_name character varying, quantity integer, unit_price numeric, subtotal numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT
        so.order_id,
        so.order_date,
        so.status,
        so.total_amount,
        so.delivery_address,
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
$$;


--
-- TOC entry 266 (class 1255 OID 36454)
-- Name: get_product_by_id(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_product_by_id(p_product_id integer) RETURNS TABLE(product_id integer, name character varying, description text, price numeric, category character varying, is_available boolean, created_at timestamp without time zone, review_count bigint, avg_rating numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 267 (class 1255 OID 36455)
-- Name: get_product_categories(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_product_categories() RETURNS TABLE(category character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT DISTINCT p.category
    FROM public.product p
    WHERE p.category IS NOT NULL
    ORDER BY p.category;
END;
$$;


--
-- TOC entry 268 (class 1255 OID 36456)
-- Name: get_response(integer); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_response(p_feedback_id integer) RETURNS TABLE(response_id integer, feedback_id integer, member_id integer, username character varying, response_text text, created_at timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT fr.response_id, fr.feedback_id, fr.member_id, m.username, fr.response_text, fr.created_at
    FROM public.feedback_response fr
    JOIN public.member m ON fr.member_id = m.member_id
    WHERE fr.feedback_id = p_feedback_id
    ORDER BY fr.created_at ASC;
END;
$$;


--
-- TOC entry 269 (class 1255 OID 36457)
-- Name: get_sale_order_summary(date, date, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_sale_order_summary(p_start_date date DEFAULT NULL::date, p_end_date date DEFAULT NULL::date, p_category character varying DEFAULT NULL::character varying, p_sort_by character varying DEFAULT 'order_date'::character varying, p_sort_order character varying DEFAULT 'DESC'::character varying) RETURNS TABLE(order_id integer, customer_name character varying, order_date timestamp without time zone, total_amount numeric, status character varying, product_count bigint, products_ordered text)
    LANGUAGE plpgsql
    AS $$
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
        GROUP BY so.order_id, m.username, so.order_date, so.total_amount, so.status
        ORDER BY ' || safe_sort_by || ' ' || safe_sort_order;

    RETURN QUERY EXECUTE sql;
END;
$$;


--
-- TOC entry 270 (class 1255 OID 36458)
-- Name: get_unavailable_products(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.get_unavailable_products() RETURNS TABLE(product_id integer, name character varying, category character varying, price numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT p.product_id, p.name, p.category, p.price
    FROM public.product p
    WHERE p.is_available = FALSE
    ORDER BY p.name;
END;
$$;


--
-- TOC entry 275 (class 1255 OID 48071)
-- Name: place_orders(integer, text); Type: PROCEDURE; Schema: public; Owner: -
--

CREATE PROCEDURE public.place_orders(IN p_member_id integer, IN p_delivery_address text, OUT p_order_id integer, OUT p_ordered_count integer, OUT p_unavailable_count integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_cart_id  INTEGER;
    v_item     RECORD;
    v_subtotal NUMERIC(10,2);
BEGIN
    p_order_id          := NULL;
    p_ordered_count     := 0;
    p_unavailable_count := 0;

    SELECT cart_id INTO v_cart_id FROM cart WHERE member_id = p_member_id;

    IF v_cart_id IS NULL THEN
        RETURN;
    END IF;

    FOR v_item IN
        SELECT ci.cart_item_id, ci.product_id, ci.quantity, p.price, p.is_available
        FROM cart_item ci
        JOIN product p ON p.product_id = ci.product_id
        WHERE ci.cart_id = v_cart_id
        ORDER BY ci.cart_item_id
    LOOP
        BEGIN
            IF v_item.is_available THEN
                IF p_order_id IS NULL THEN
                    INSERT INTO sale_order (member_id, total_amount, status, delivery_address)
                    VALUES (p_member_id, 0, 'PACKING', p_delivery_address)
                    RETURNING order_id INTO p_order_id;
                END IF;

                v_subtotal := v_item.price * v_item.quantity;

                INSERT INTO sale_order_item (order_id, product_id, quantity, unit_price, subtotal)
                VALUES (p_order_id, v_item.product_id, v_item.quantity, v_item.price, v_subtotal);

                UPDATE sale_order
                SET total_amount = total_amount + v_subtotal
                WHERE order_id = p_order_id;

                DELETE FROM cart_item WHERE cart_item_id = v_item.cart_item_id;

                p_ordered_count := p_ordered_count + 1;
            ELSE
                p_unavailable_count := p_unavailable_count + 1;
            END IF;
        EXCEPTION WHEN OTHERS THEN
            RAISE NOTICE 'place_orders: skipped cart_item_id % due to error: %', v_item.cart_item_id, SQLERRM;
        END;
    END LOOP;
END;
$$;


--
-- TOC entry 271 (class 1255 OID 36459)
-- Name: register_member(character varying, character varying, character varying, character varying, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.register_member(p_username character varying, p_email character varying, p_password_hash character varying, p_first_name character varying, p_last_name character varying) RETURNS TABLE(success boolean, message text, member_id integer)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 272 (class 1255 OID 36460)
-- Name: update_feedback(integer, integer, integer, text); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_feedback(p_feedback_id integer, p_member_id integer, p_rating integer, p_comment text) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_owner_id INTEGER;
BEGIN
    -- Check 1: Validate rating range
    IF p_rating < 1 OR p_rating > 5 THEN
        RETURN QUERY SELECT FALSE, 'Rating must be between 1 and 5.';
        RETURN;
    END IF;

    -- Check 2: Validate comment
    IF p_comment IS NULL OR TRIM(p_comment) = '' THEN
        RETURN QUERY SELECT FALSE, 'Comment cannot be empty.';
        RETURN;
    END IF;

    -- Single query to fetch feedback owner
    SELECT member_id INTO v_owner_id
    FROM public.feedback
    WHERE feedback_id = p_feedback_id;

    -- Check 3: Feedback exists
    IF v_owner_id IS NULL THEN
        RETURN QUERY SELECT FALSE, 'Feedback not found.';
        RETURN;
    END IF;

    -- Check 4: Ownership check
    IF v_owner_id <> p_member_id THEN
        RETURN QUERY SELECT FALSE, 'You can only update your own feedback.';
        RETURN;
    END IF;

    -- All checks passed, update feedback
    UPDATE public.feedback
    SET rating = p_rating, comment = p_comment, updated_at = CURRENT_TIMESTAMP
    WHERE feedback_id = p_feedback_id AND member_id = p_member_id;

    RETURN QUERY SELECT TRUE, 'Feedback updated successfully.';
END;
$$;


--
-- TOC entry 273 (class 1255 OID 36461)
-- Name: update_order_status(integer, character varying); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_order_status(p_order_id integer, p_status character varying) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF p_status NOT IN ('PACKING', 'COMPLETED', 'CANCELLED') THEN
        RETURN QUERY SELECT FALSE, 'Invalid status. Must be PACKING, COMPLETED, or CANCELLED.';
        RETURN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM public.sale_order WHERE order_id = p_order_id) THEN
        RETURN QUERY SELECT FALSE, 'Order not found.';
        RETURN;
    END IF;

    UPDATE public.sale_order
    SET status = p_status
    WHERE order_id = p_order_id;

    RETURN QUERY SELECT TRUE, 'Order status updated to ' || p_status || '.';
END;
$$;


--
-- TOC entry 274 (class 1255 OID 36462)
-- Name: update_product_availability(integer, boolean); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.update_product_availability(p_product_id integer, p_is_available boolean) RETURNS TABLE(success boolean, message text)
    LANGUAGE plpgsql
    AS $$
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
$$;


--
-- TOC entry 232 (class 1259 OID 36629)
-- Name: _prisma_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public._prisma_migrations (
    id character varying(36) NOT NULL,
    checksum character varying(64) NOT NULL,
    finished_at timestamp with time zone,
    migration_name character varying(255) NOT NULL,
    logs text,
    rolled_back_at timestamp with time zone,
    started_at timestamp with time zone DEFAULT now() NOT NULL,
    applied_steps_count integer DEFAULT 0 NOT NULL
);


--
-- TOC entry 234 (class 1259 OID 45809)
-- Name: cart; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cart (
    cart_id integer NOT NULL,
    member_id integer NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- TOC entry 233 (class 1259 OID 45808)
-- Name: cart_cart_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cart_cart_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5166 (class 0 OID 0)
-- Dependencies: 233
-- Name: cart_cart_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cart_cart_id_seq OWNED BY public.cart.cart_id;


--
-- TOC entry 236 (class 1259 OID 45819)
-- Name: cart_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.cart_item (
    cart_item_id integer NOT NULL,
    cart_id integer NOT NULL,
    product_id integer NOT NULL,
    quantity integer NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT cart_item_quantity_check CHECK ((quantity > 0))
);


--
-- TOC entry 235 (class 1259 OID 45818)
-- Name: cart_item_cart_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.cart_item_cart_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5167 (class 0 OID 0)
-- Dependencies: 235
-- Name: cart_item_cart_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.cart_item_cart_item_id_seq OWNED BY public.cart_item.cart_item_id;


--
-- TOC entry 240 (class 1259 OID 46778)
-- Name: delivery_fee_rule; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.delivery_fee_rule (
    rule_id integer NOT NULL,
    min_cart_value numeric(10,2) NOT NULL,
    max_cart_value numeric(10,2),
    delivery_fee numeric(10,2) NOT NULL,
    description character varying(150),
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT delivery_fee_rule_fee_check CHECK ((delivery_fee >= (0)::numeric)),
    CONSTRAINT delivery_fee_rule_max_check CHECK (((max_cart_value IS NULL) OR (max_cart_value > min_cart_value))),
    CONSTRAINT delivery_fee_rule_min_check CHECK ((min_cart_value >= (0)::numeric))
);


--
-- TOC entry 239 (class 1259 OID 46777)
-- Name: delivery_fee_rule_rule_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.delivery_fee_rule_rule_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5168 (class 0 OID 0)
-- Dependencies: 239
-- Name: delivery_fee_rule_rule_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.delivery_fee_rule_rule_id_seq OWNED BY public.delivery_fee_rule.rule_id;


--
-- TOC entry 219 (class 1259 OID 36463)
-- Name: feedback; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.feedback (
    feedback_id integer NOT NULL,
    member_id integer NOT NULL,
    product_id integer NOT NULL,
    rating integer NOT NULL,
    comment text,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT feedback_rating_check CHECK (((rating >= 1) AND (rating <= 5)))
);


--
-- TOC entry 220 (class 1259 OID 36475)
-- Name: feedback_feedback_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.feedback_feedback_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5169 (class 0 OID 0)
-- Dependencies: 220
-- Name: feedback_feedback_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.feedback_feedback_id_seq OWNED BY public.feedback.feedback_id;


--
-- TOC entry 221 (class 1259 OID 36476)
-- Name: feedback_response; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.feedback_response (
    response_id integer NOT NULL,
    feedback_id integer NOT NULL,
    member_id integer NOT NULL,
    response_text text NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- TOC entry 222 (class 1259 OID 36486)
-- Name: feedback_response_response_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.feedback_response_response_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5170 (class 0 OID 0)
-- Dependencies: 222
-- Name: feedback_response_response_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.feedback_response_response_id_seq OWNED BY public.feedback_response.response_id;


--
-- TOC entry 223 (class 1259 OID 36487)
-- Name: member; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member (
    member_id integer NOT NULL,
    username character varying(50) NOT NULL,
    email character varying(100) NOT NULL,
    password_hash character varying(255) NOT NULL,
    first_name character varying(50) NOT NULL,
    last_name character varying(50) NOT NULL,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- TOC entry 224 (class 1259 OID 36499)
-- Name: member_member_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.member_member_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5171 (class 0 OID 0)
-- Dependencies: 224
-- Name: member_member_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.member_member_id_seq OWNED BY public.member.member_id;


--
-- TOC entry 225 (class 1259 OID 36500)
-- Name: member_role; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.member_role (
    member_id integer NOT NULL,
    role character varying(20) NOT NULL,
    CONSTRAINT member_role_role_check CHECK (((role)::text = ANY (ARRAY[('ADMIN'::character varying)::text, ('USER'::character varying)::text])))
);


--
-- TOC entry 226 (class 1259 OID 36506)
-- Name: product; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product (
    product_id integer NOT NULL,
    name character varying(100) NOT NULL,
    description text,
    price numeric(10,2) NOT NULL,
    category character varying(50),
    is_available boolean DEFAULT true,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


--
-- TOC entry 238 (class 1259 OID 46762)
-- Name: product_discount_rule; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.product_discount_rule (
    discount_id integer NOT NULL,
    discount_type character varying(20) NOT NULL,
    product_id integer,
    min_quantity integer,
    min_cart_value numeric(10,2),
    discount_percent numeric(5,2) NOT NULL,
    description character varying(150),
    is_active boolean DEFAULT true NOT NULL,
    created_at timestamp(6) without time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT product_discount_rule_percent_check CHECK (((discount_percent > (0)::numeric) AND (discount_percent <= (100)::numeric))),
    CONSTRAINT product_discount_rule_shape_check CHECK (((((discount_type)::text = 'QUANTITY'::text) AND (product_id IS NOT NULL) AND (min_quantity IS NOT NULL) AND (min_cart_value IS NULL)) OR (((discount_type)::text = 'CART_VALUE'::text) AND (product_id IS NULL) AND (min_quantity IS NULL) AND (min_cart_value IS NOT NULL)))),
    CONSTRAINT product_discount_rule_type_check CHECK (((discount_type)::text = ANY ((ARRAY['QUANTITY'::character varying, 'CART_VALUE'::character varying])::text[])))
);


--
-- TOC entry 237 (class 1259 OID 46761)
-- Name: product_discount_rule_discount_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_discount_rule_discount_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5172 (class 0 OID 0)
-- Dependencies: 237
-- Name: product_discount_rule_discount_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_discount_rule_discount_id_seq OWNED BY public.product_discount_rule.discount_id;


--
-- TOC entry 227 (class 1259 OID 36516)
-- Name: product_product_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.product_product_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5173 (class 0 OID 0)
-- Dependencies: 227
-- Name: product_product_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.product_product_id_seq OWNED BY public.product.product_id;


--
-- TOC entry 228 (class 1259 OID 36517)
-- Name: sale_order; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order (
    order_id integer NOT NULL,
    member_id integer,
    order_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    total_amount numeric(10,2) NOT NULL,
    status character varying(20) NOT NULL,
    delivery_address text,
    CONSTRAINT sale_order_status_check CHECK (((status)::text = ANY (ARRAY[('COMPLETED'::character varying)::text, ('CANCELLED'::character varying)::text, ('PACKING'::character varying)::text])))
);


--
-- TOC entry 229 (class 1259 OID 36527)
-- Name: sale_order_item; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.sale_order_item (
    order_item_id integer NOT NULL,
    order_id integer,
    product_id integer,
    quantity integer NOT NULL,
    unit_price numeric(10,2) NOT NULL,
    subtotal numeric(10,2) NOT NULL,
    CONSTRAINT sale_order_item_quantity_check CHECK ((quantity > 0))
);


--
-- TOC entry 230 (class 1259 OID 36535)
-- Name: sale_order_item_order_item_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_item_order_item_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5174 (class 0 OID 0)
-- Dependencies: 230
-- Name: sale_order_item_order_item_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_item_order_item_id_seq OWNED BY public.sale_order_item.order_item_id;


--
-- TOC entry 231 (class 1259 OID 36536)
-- Name: sale_order_order_id_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.sale_order_order_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- TOC entry 5175 (class 0 OID 0)
-- Dependencies: 231
-- Name: sale_order_order_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: -
--

ALTER SEQUENCE public.sale_order_order_id_seq OWNED BY public.sale_order.order_id;


--
-- TOC entry 4948 (class 2604 OID 45812)
-- Name: cart cart_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart ALTER COLUMN cart_id SET DEFAULT nextval('public.cart_cart_id_seq'::regclass);


--
-- TOC entry 4950 (class 2604 OID 45822)
-- Name: cart_item cart_item_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_item ALTER COLUMN cart_item_id SET DEFAULT nextval('public.cart_item_cart_item_id_seq'::regclass);


--
-- TOC entry 4956 (class 2604 OID 46781)
-- Name: delivery_fee_rule rule_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.delivery_fee_rule ALTER COLUMN rule_id SET DEFAULT nextval('public.delivery_fee_rule_rule_id_seq'::regclass);


--
-- TOC entry 4933 (class 2604 OID 36537)
-- Name: feedback feedback_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback ALTER COLUMN feedback_id SET DEFAULT nextval('public.feedback_feedback_id_seq'::regclass);


--
-- TOC entry 4936 (class 2604 OID 36538)
-- Name: feedback_response response_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback_response ALTER COLUMN response_id SET DEFAULT nextval('public.feedback_response_response_id_seq'::regclass);


--
-- TOC entry 4938 (class 2604 OID 36625)
-- Name: member member_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member ALTER COLUMN member_id SET DEFAULT nextval('public.member_member_id_seq'::regclass);


--
-- TOC entry 4940 (class 2604 OID 36626)
-- Name: product product_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product ALTER COLUMN product_id SET DEFAULT nextval('public.product_product_id_seq'::regclass);


--
-- TOC entry 4953 (class 2604 OID 46765)
-- Name: product_discount_rule discount_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_discount_rule ALTER COLUMN discount_id SET DEFAULT nextval('public.product_discount_rule_discount_id_seq'::regclass);


--
-- TOC entry 4943 (class 2604 OID 36627)
-- Name: sale_order order_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order ALTER COLUMN order_id SET DEFAULT nextval('public.sale_order_order_id_seq'::regclass);


--
-- TOC entry 4945 (class 2604 OID 36628)
-- Name: sale_order_item order_item_id; Type: DEFAULT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item ALTER COLUMN order_item_id SET DEFAULT nextval('public.sale_order_item_order_item_id_seq'::regclass);


--
-- TOC entry 4991 (class 2606 OID 36642)
-- Name: _prisma_migrations _prisma_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public._prisma_migrations
    ADD CONSTRAINT _prisma_migrations_pkey PRIMARY KEY (id);


--
-- TOC entry 4997 (class 2606 OID 45831)
-- Name: cart_item cart_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_item
    ADD CONSTRAINT cart_item_pkey PRIMARY KEY (cart_item_id);


--
-- TOC entry 4994 (class 2606 OID 45817)
-- Name: cart cart_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart
    ADD CONSTRAINT cart_pkey PRIMARY KEY (cart_id);


--
-- TOC entry 5001 (class 2606 OID 46792)
-- Name: delivery_fee_rule delivery_fee_rule_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.delivery_fee_rule
    ADD CONSTRAINT delivery_fee_rule_pkey PRIMARY KEY (rule_id);


--
-- TOC entry 4971 (class 2606 OID 36544)
-- Name: feedback feedback_member_product_unique; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback
    ADD CONSTRAINT feedback_member_product_unique UNIQUE (member_id, product_id);


--
-- TOC entry 4973 (class 2606 OID 36546)
-- Name: feedback feedback_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback
    ADD CONSTRAINT feedback_pkey PRIMARY KEY (feedback_id);


--
-- TOC entry 4975 (class 2606 OID 36548)
-- Name: feedback_response feedback_response_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback_response
    ADD CONSTRAINT feedback_response_pkey PRIMARY KEY (response_id);


--
-- TOC entry 4977 (class 2606 OID 36550)
-- Name: member member_email_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_email_key UNIQUE (email);


--
-- TOC entry 4979 (class 2606 OID 36552)
-- Name: member member_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_pkey PRIMARY KEY (member_id);


--
-- TOC entry 4983 (class 2606 OID 36554)
-- Name: member_role member_role_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_pkey PRIMARY KEY (member_id, role);


--
-- TOC entry 4981 (class 2606 OID 36556)
-- Name: member member_username_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member
    ADD CONSTRAINT member_username_key UNIQUE (username);


--
-- TOC entry 4999 (class 2606 OID 46776)
-- Name: product_discount_rule product_discount_rule_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_discount_rule
    ADD CONSTRAINT product_discount_rule_pkey PRIMARY KEY (discount_id);


--
-- TOC entry 4985 (class 2606 OID 36558)
-- Name: product product_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product
    ADD CONSTRAINT product_pkey PRIMARY KEY (product_id);


--
-- TOC entry 4989 (class 2606 OID 36560)
-- Name: sale_order_item sale_order_item_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_pkey PRIMARY KEY (order_item_id);


--
-- TOC entry 4987 (class 2606 OID 36562)
-- Name: sale_order sale_order_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_pkey PRIMARY KEY (order_id);


--
-- TOC entry 4995 (class 1259 OID 45833)
-- Name: cart_item_cart_product_unique; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX cart_item_cart_product_unique ON public.cart_item USING btree (cart_id, product_id);


--
-- TOC entry 4992 (class 1259 OID 45832)
-- Name: cart_member_id_key; Type: INDEX; Schema: public; Owner: -
--

CREATE UNIQUE INDEX cart_member_id_key ON public.cart USING btree (member_id);


--
-- TOC entry 5011 (class 2606 OID 45839)
-- Name: cart_item cart_item_cart_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_item
    ADD CONSTRAINT cart_item_cart_id_fkey FOREIGN KEY (cart_id) REFERENCES public.cart(cart_id) ON DELETE CASCADE;


--
-- TOC entry 5012 (class 2606 OID 45844)
-- Name: cart_item cart_item_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart_item
    ADD CONSTRAINT cart_item_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(product_id);


--
-- TOC entry 5010 (class 2606 OID 45834)
-- Name: cart cart_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.cart
    ADD CONSTRAINT cart_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(member_id) ON DELETE CASCADE;


--
-- TOC entry 5002 (class 2606 OID 36563)
-- Name: feedback feedback_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback
    ADD CONSTRAINT feedback_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(member_id) ON DELETE CASCADE;


--
-- TOC entry 5003 (class 2606 OID 36568)
-- Name: feedback feedback_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback
    ADD CONSTRAINT feedback_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(product_id) ON DELETE CASCADE;


--
-- TOC entry 5004 (class 2606 OID 36573)
-- Name: feedback_response feedback_response_feedback_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback_response
    ADD CONSTRAINT feedback_response_feedback_id_fkey FOREIGN KEY (feedback_id) REFERENCES public.feedback(feedback_id) ON DELETE CASCADE;


--
-- TOC entry 5005 (class 2606 OID 36578)
-- Name: feedback_response feedback_response_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.feedback_response
    ADD CONSTRAINT feedback_response_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(member_id) ON DELETE CASCADE;


--
-- TOC entry 5006 (class 2606 OID 36583)
-- Name: member_role member_role_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.member_role
    ADD CONSTRAINT member_role_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(member_id);


--
-- TOC entry 5013 (class 2606 OID 46793)
-- Name: product_discount_rule product_discount_rule_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.product_discount_rule
    ADD CONSTRAINT product_discount_rule_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(product_id) ON DELETE CASCADE;


--
-- TOC entry 5008 (class 2606 OID 36588)
-- Name: sale_order_item sale_order_item_order_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_order_id_fkey FOREIGN KEY (order_id) REFERENCES public.sale_order(order_id);


--
-- TOC entry 5009 (class 2606 OID 36593)
-- Name: sale_order_item sale_order_item_product_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order_item
    ADD CONSTRAINT sale_order_item_product_id_fkey FOREIGN KEY (product_id) REFERENCES public.product(product_id);


--
-- TOC entry 5007 (class 2606 OID 36598)
-- Name: sale_order sale_order_member_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.sale_order
    ADD CONSTRAINT sale_order_member_id_fkey FOREIGN KEY (member_id) REFERENCES public.member(member_id);


-- Completed on 2026-08-14 18:18:17

--
-- PostgreSQL database dump complete
--

\unrestrict JoOK8BRJVejwiC7zUMgI2JIJJ9g4lVuf4czgIkkoif1I1g1fdGFvgIPUtEUHRex

