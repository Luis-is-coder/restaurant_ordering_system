// controllers/checkoutController.js
const path = require('path');
const Checkout = require('../models/Checkout');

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

    static _handleError(res, err, fallbackMessage) {
        const statusCode = err.statusCode || 500;
        if (statusCode === 500) {
            console.error(fallbackMessage, err);
        }
        res.status(statusCode).json({ success: false, message: err.message || fallbackMessage });
    }
}

module.exports = CheckoutController;
