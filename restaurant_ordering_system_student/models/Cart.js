// models/Cart.js
const prisma = require('../config/prisma');
const { Prisma } = require('@prisma/client');
const { ValidationError, NotFoundError, ConflictError } = require('../utils/errors');

class Cart {
    static async _getOrCreateCart(memberId) {
        return prisma.cart.upsert({
            where: { memberId },
            create: { memberId },
            update: {},
        });
    }

    static _roundToCents(value) {
        return Math.round(value * 100) / 100;
    }

    static _validateQuantity(quantity) {
        const qty = Number(quantity);
        if (!Number.isInteger(qty) || qty <= 0) {
            throw new ValidationError('Quantity must be a positive whole number.');
        }
        return qty;
    }

    static async createCartItems(memberId, productId, quantity) {
        const qty = Cart._validateQuantity(quantity);
        const pid = Number(productId);
        if (!Number.isInteger(pid)) {
            throw new ValidationError('Product id must be a valid number.');
        }

        const product = await prisma.product.findUnique({ where: { productId: pid } });
        if (!product) {
            throw new NotFoundError(`Product with id ${pid} does not exist.`);
        }

        const cart = await Cart._getOrCreateCart(memberId);

        try {
            return await prisma.cartItem.create({
                data: { cartId: cart.cartId, productId: pid, quantity: qty },
            });
        } catch (error) {
            if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') {
                throw new ConflictError('This item is already in your cart. Please update its quantity instead.');
            }
            throw error;
        }
    }

    static async updateCartItems(memberId, cartItemId, quantity) {
        const qty = Cart._validateQuantity(quantity);
        const id = Number(cartItemId);

        const existingItem = await prisma.cartItem.findFirst({
            where: { cartItemId: id, cart: { memberId } },
        });
        if (!existingItem) {
            throw new NotFoundError('Cart item not found.');
        }

        return prisma.cartItem.update({
            where: { cartItemId: id },
            data: { quantity: qty },
        });
    }

    static async deleteCartItems(memberId, cartItemId) {
        const id = Number(cartItemId);

        const existingItem = await prisma.cartItem.findFirst({
            where: { cartItemId: id, cart: { memberId } },
        });
        if (!existingItem) {
            throw new NotFoundError('Cart item not found.');
        }

        return prisma.cartItem.delete({ where: { cartItemId: id } });
    }

    static async getCartItems(memberId) {
        const cart = await prisma.cart.findUnique({
            where: { memberId },
            include: {
                cartItem: {
                    include: { product: true },
                    orderBy: { cartItemId: 'asc' },
                },
            },
        });

        if (!cart) {
            return [];
        }

        return cart.cartItem.map((item) => {
            const unitPrice = Number(item.product.price);
            return {
                cartItemId: item.cartItemId,
                productId: item.productId,
                productName: item.product.name,
                unitPrice,
                quantity: item.quantity,
                subtotalPrice: Cart._roundToCents(unitPrice * item.quantity),
            };
        });
    }

    static async getCartSummary(memberId) {
        const items = await Cart.getCartItems(memberId);
        const summary = items.reduce(
            (acc, item) => ({
                totalQuantity: acc.totalQuantity + item.quantity,
                totalCheckoutPrice: acc.totalCheckoutPrice + item.subtotalPrice,
            }),
            { totalQuantity: 0, totalCheckoutPrice: 0 }
        );
        summary.totalCheckoutPrice = Cart._roundToCents(summary.totalCheckoutPrice);
        return summary;
    }
}

module.exports = Cart;
