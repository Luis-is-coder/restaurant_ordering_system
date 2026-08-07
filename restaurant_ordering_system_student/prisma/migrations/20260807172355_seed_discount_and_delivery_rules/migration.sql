-- Seed data: reference discount and delivery fee rules used by the checkout feature.
-- Looked up by product name (not a hardcoded id) so this stays correct regardless of
-- what id the restored "restaurant" database happens to assign to each product.

INSERT INTO "product_discount_rule" ("discount_type", "product_id", "min_quantity", "discount_percent", "description")
SELECT 'QUANTITY', "product_id", 3, 10, 'Buy 3 Margherita Pizza get 10% off'
FROM "product" WHERE "name" = 'Margherita Pizza';

INSERT INTO "product_discount_rule" ("discount_type", "product_id", "min_quantity", "discount_percent", "description")
SELECT 'QUANTITY', "product_id", 5, 15, 'Buy 5 Margherita Pizza get 15% off'
FROM "product" WHERE "name" = 'Margherita Pizza';

INSERT INTO "product_discount_rule" ("discount_type", "min_cart_value", "discount_percent", "description")
VALUES ('CART_VALUE', 100, 5, 'Spend $100 get 5% off');

INSERT INTO "delivery_fee_rule" ("min_cart_value", "max_cart_value", "delivery_fee", "description")
VALUES
    (0, 50, 8, 'Under $50'),
    (50, 100, 5, '$50 to $99.99'),
    (100, NULL, 0, '$100 and above (free delivery)');
