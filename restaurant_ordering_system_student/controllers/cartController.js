// controllers/cartController.js
const path = require('path');
const Cart = require('../models/Cart');

class CartController {
    static showCreatePage(req, res) {
        res.sendFile(path.join(__dirname, '../views/cart-create.html'));
    }

    static showRetrieveAllPage(req, res) {
        res.sendFile(path.join(__dirname, '../views/cart-retrieve-all.html'));
    }

    static async createCartItems(req, res) {
        try {
            const { product_id, quantity } = req.body;
            const item = await Cart.createCartItems(req.session.userId, product_id, quantity);
            res.json({ success: true, item });
        } catch (err) {
            CartController._handleError(res, err, 'Failed to add item to cart.');
        }
    }

    static async getCartItems(req, res) {
        try {
            const items = await Cart.getCartItems(req.session.userId);
            res.json({ success: true, items });
        } catch (err) {
            CartController._handleError(res, err, 'Failed to fetch cart items.');
        }
    }

    static async updateCartItems(req, res) {
        try {
            const { quantity } = req.body;
            const item = await Cart.updateCartItems(req.session.userId, req.params.cartItemId, quantity);
            res.json({ success: true, item });
        } catch (err) {
            CartController._handleError(res, err, 'Failed to update cart item.');
        }
    }

    static async deleteCartItems(req, res) {
        try {
            const item = await Cart.deleteCartItems(req.session.userId, req.params.cartItemId);
            res.json({ success: true, item });
        } catch (err) {
            CartController._handleError(res, err, 'Failed to delete cart item.');
        }
    }

    static async getCartSummary(req, res) {
        try {
            const summary = await Cart.getCartSummary(req.session.userId);
            res.json({ success: true, summary });
        } catch (err) {
            CartController._handleError(res, err, 'Failed to fetch cart summary.');
        }
    }

    // Maps ValidationError/NotFoundError/ConflictError to their statusCode; anything
    // unrecognized is treated as an unexpected server error and logged.
    static _handleError(res, err, fallbackMessage) {
        const statusCode = err.statusCode || 500;
        if (statusCode === 500) {
            console.error(fallbackMessage, err);
        }
        res.status(statusCode).json({ success: false, message: err.message || fallbackMessage });
    }
}

module.exports = CartController;
