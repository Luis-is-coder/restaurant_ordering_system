-- Stored procedure: place_orders
--
-- Processes a member's cart into a single sale_order with one sale_order_item per
-- successfully processed cart item. Availability is checked per item:
--   - available    -> create/reuse the sale_order (status 'PACKING'), insert the
--                     sale_order_item, remove the item from the cart.
--   - not available -> the item is left in the cart; processing continues with the
--                      next item; nothing already committed is rolled back.
--
-- The sale_order itself is only created lazily, on the first available item. If every
-- item in the cart is unavailable, no sale_order or sale_order_item is created at all.
--
-- Each item is processed inside its own BEGIN/EXCEPTION block so that an unexpected
-- error on one item cannot roll back items already committed earlier in the loop
-- (the "emulating savepoints" pattern).
--
-- No discount eligibility/calculation logic belongs here - this procedure only turns
-- cart items into sale orders and sale order items.

-- Changing the IN-parameter list creates a new procedure identity in Postgres rather
-- than replacing the old one, so the previous single-argument overload must be dropped
-- explicitly - otherwise both versions would exist side by side.
DROP PROCEDURE IF EXISTS place_orders(INTEGER);

CREATE OR REPLACE PROCEDURE place_orders(
    IN  p_member_id         INTEGER,
    IN  p_delivery_address  TEXT,
    OUT p_order_id          INTEGER,
    OUT p_ordered_count     INTEGER,
    OUT p_unavailable_count INTEGER
)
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
