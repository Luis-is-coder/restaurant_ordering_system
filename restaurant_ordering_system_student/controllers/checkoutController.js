// controllers/checkoutController.js
const path = require('path');
const Checkout = require('../models/Checkout');
const SaleOrder = require('../models/SaleOrder');

class CheckoutController {
    static showCheckoutPage(req, res) {
        res.sendFile(path.join(__dirname, '../views/checkout.html'));
    }

    static async getCheckoutSummary(req, res) {
        try {
            const summary = await Checkout.calculateCheckout(req.session.userId);
            res.json({ success: true, summary });
        } catch (err) {
            CheckoutController._handleError(res, err, 'Failed to calculate checkout.');
        }
    }

    static async getPromotions(req, res) {
        try {
            const promotions = await Checkout.getActivePromotions();
            res.json({ success: true, promotions });
        } catch (err) {
            CheckoutController._handleError(res, err, 'Failed to fetch promotions.');
        }
    }

    static async placeOrder(req, res) {
        try {
            const deliveryAddress = (req.body.delivery_address || '').trim();
            if (!deliveryAddress) {
                return res.status(400).json({ success: false, message: 'Please enter a delivery address.' });
            }
            const result = await SaleOrder.placeOrders(req.session.userId, deliveryAddress);
            res.json({ success: true, result });
        } catch (err) {
            CheckoutController._handleError(res, err, 'Failed to place order.');
        }
    }

    static _handleError(res, err, fallbackMessage) {
        const statusCode = err.statusCode || 500;
        if (statusCode === 500) {
            console.error(fallbackMessage, err);
        }
        res.status(statusCode).json({ success: false, message: err.message || fallbackMessage });
    }
}

module.exports = CheckoutController;
