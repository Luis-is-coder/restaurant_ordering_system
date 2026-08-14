// models/Checkout.js
const prisma = require('../config/prisma');
const Cart = require('./Cart');
const { ValidationError } = require('../utils/errors');

class Checkout {
    static _roundToCents(value) {
        return Math.round(value * 100) / 100;
    }

    // Among a set of qualifying rules, the one with the highest discount percent wins -
    // this is what lets a new tier (eg. "buy 5 get 15%") coexist with an existing one
    // ("buy 3 get 10%") without them stacking on top of each other.
    static _bestRule(rules) {
        return rules.reduce((best, rule) => {
            const percent = Number(rule.discountPercent);
            return !best || percent > best.percent ? { percent, description: rule.description } : best;
        }, null);
    }

    static async calculateCheckout(memberId) {
        const items = await Cart.getCartItems(memberId);
        if (items.length === 0) {
            throw new ValidationError('Your cart is empty.');
        }

        const originalSubtotal = Checkout._roundToCents(
            items.reduce((sum, item) => sum + item.subtotalPrice, 0)
        );

        // Product (quantity-based) discounts - evaluated per cart line, against that
        // product's own quantity in the cart.
        const productIds = [...new Set(items.map((item) => item.productId))];
        const quantityRules = await prisma.productDiscountRule.findMany({
            where: { discountType: 'QUANTITY', productId: { in: productIds }, isActive: true },
        });

        let productDiscountTotal = 0;
        const itemsWithDiscount = items.map((item) => {
            const qualifyingRules = quantityRules.filter(
                (rule) => rule.productId === item.productId && item.quantity >= rule.minQuantity
            );
            const bestRule = Checkout._bestRule(qualifyingRules);
            const discountAmount = bestRule
                ? Checkout._roundToCents(item.subtotalPrice * (bestRule.percent / 100))
                : 0;
            productDiscountTotal += discountAmount;

            return {
                ...item,
                discountAmount,
                discountedSubtotal: Checkout._roundToCents(item.subtotalPrice - discountAmount),
                appliedDiscount: bestRule,
            };
        });
        productDiscountTotal = Checkout._roundToCents(productDiscountTotal);

        // Cart-value discount - evaluated once against the original (pre-discount) cart
        // subtotal, and stacks additively on top of the product discounts above.
        const cartValueRules = await prisma.productDiscountRule.findMany({
            where: { discountType: 'CART_VALUE', isActive: true, minCartValue: { lte: originalSubtotal } },
        });
        const cartValueDiscount = Checkout._bestRule(cartValueRules);
        const cartValueDiscountAmount = cartValueDiscount
            ? Checkout._roundToCents(originalSubtotal * (cartValueDiscount.percent / 100))
            : 0;

        const discountedSubtotal = Math.max(
            0,
            Checkout._roundToCents(originalSubtotal - productDiscountTotal - cartValueDiscountAmount)
        );

        // Delivery fee tier is chosen based on the discounted subtotal (what the member
        // is actually about to pay for products), not the original pre-discount amount.
        const deliveryTiers = await prisma.deliveryFeeRule.findMany({ where: { isActive: true } });
        const matchingTier = deliveryTiers.find((tier) => {
            const min = Number(tier.minCartValue);
            const max = tier.maxCartValue === null ? null : Number(tier.maxCartValue);
            return discountedSubtotal >= min && (max === null || discountedSubtotal < max);
        });
        const deliveryFee = matchingTier ? Number(matchingTier.deliveryFee) : 0;

        const grandTotal = Checkout._roundToCents(discountedSubtotal + deliveryFee);

        return {
            items: itemsWithDiscount,
            originalSubtotal,
            productDiscountTotal,
            cartValueDiscount: cartValueDiscount
                ? { ...cartValueDiscount, amount: cartValueDiscountAmount }
                : null,
            discountedSubtotal,
            deliveryFee,
            deliveryTierDescription: matchingTier ? matchingTier.description : null,
            grandTotal,
        };
    }

    // Active promotion rules, independent of any particular cart - used to advertise
    // available discounts/delivery tiers (eg. on the cart page) before checkout.
    static async getActivePromotions() {
        const [discountRules, deliveryTiers] = await Promise.all([
            prisma.productDiscountRule.findMany({
                where: { isActive: true },
                include: { product: true },
                orderBy: { discountId: 'asc' },
            }),
            prisma.deliveryFeeRule.findMany({
                where: { isActive: true },
                orderBy: { minCartValue: 'asc' },
            }),
        ]);

        return {
            discounts: discountRules.map((rule) => ({
                discountId: rule.discountId,
                discountType: rule.discountType,
                productName: rule.product ? rule.product.name : null,
                discountPercent: Number(rule.discountPercent),
                description: rule.description,
            })),
            deliveryTiers: deliveryTiers.map((tier) => ({
                ruleId: tier.ruleId,
                deliveryFee: Number(tier.deliveryFee),
                description: tier.description,
            })),
        };
    }
}

module.exports = Checkout;
