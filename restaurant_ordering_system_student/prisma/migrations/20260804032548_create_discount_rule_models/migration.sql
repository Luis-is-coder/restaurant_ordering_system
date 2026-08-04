-- CreateTable
CREATE TABLE "product_discount_rule" (
    "discount_id" SERIAL NOT NULL,
    "discount_type" VARCHAR(20) NOT NULL,
    "product_id" INTEGER,
    "min_quantity" INTEGER,
    "min_cart_value" DECIMAL(10,2),
    "discount_percent" DECIMAL(5,2) NOT NULL,
    "description" VARCHAR(150),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(6) DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "product_discount_rule_pkey" PRIMARY KEY ("discount_id"),
    CONSTRAINT "product_discount_rule_type_check" CHECK ("discount_type" IN ('QUANTITY', 'CART_VALUE')),
    CONSTRAINT "product_discount_rule_percent_check" CHECK ("discount_percent" > 0 AND "discount_percent" <= 100),
    CONSTRAINT "product_discount_rule_shape_check" CHECK (
        ("discount_type" = 'QUANTITY' AND "product_id" IS NOT NULL AND "min_quantity" IS NOT NULL AND "min_cart_value" IS NULL)
        OR
        ("discount_type" = 'CART_VALUE' AND "product_id" IS NULL AND "min_quantity" IS NULL AND "min_cart_value" IS NOT NULL)
    )
);

-- CreateTable
CREATE TABLE "delivery_fee_rule" (
    "rule_id" SERIAL NOT NULL,
    "min_cart_value" DECIMAL(10,2) NOT NULL,
    "max_cart_value" DECIMAL(10,2),
    "delivery_fee" DECIMAL(10,2) NOT NULL,
    "description" VARCHAR(150),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(6) DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "delivery_fee_rule_pkey" PRIMARY KEY ("rule_id"),
    CONSTRAINT "delivery_fee_rule_min_check" CHECK ("min_cart_value" >= 0),
    CONSTRAINT "delivery_fee_rule_max_check" CHECK ("max_cart_value" IS NULL OR "max_cart_value" > "min_cart_value"),
    CONSTRAINT "delivery_fee_rule_fee_check" CHECK ("delivery_fee" >= 0)
);

-- AddForeignKey
ALTER TABLE "product_discount_rule" ADD CONSTRAINT "product_discount_rule_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "product"("product_id") ON DELETE CASCADE ON UPDATE NO ACTION;
