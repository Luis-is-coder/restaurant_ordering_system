const express = require('express');
const router = express.Router();
const SaleOrder = require('../models/SaleOrder');
const { ensureAuthenticated, ensureAdmin } = require('../middleware/auth');

// GET /orders/check/:productId - get order state for this product
router.get('/check/:productId', ensureAuthenticated, async (req, res) => {
    try {
        const row = await SaleOrder.checkForProduct(req.session.userId, req.params.productId);
        res.json({
            success:        true,
            packingOrderId: row.packing_order_id,
            hasCompleted:   row.has_completed
        });
    } catch (err) {
        console.error('Error checking order:', err);
        res.status(500).json({ success: false, packingOrderId: null, hasCompleted: false });
    }
});

// PUT /orders/:orderId/status - admin updates order status
router.put('/:orderId/status', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const { status } = req.body;
        const result = await SaleOrder.updateStatus(req.params.orderId, status);
        res.json(result);
    } catch (err) {
        console.error('Error updating order status:', err);
        res.status(500).json({ success: false, message: 'Failed to update order status.' });
    }
});

// PUT /orders/:orderId/cancel - customer cancels own PACKING order
router.put('/:orderId/cancel', ensureAuthenticated, async (req, res) => {
    try {
        const result = await SaleOrder.cancel(req.params.orderId, req.session.userId);
        res.json(result);
    } catch (err) {
        console.error('Error cancelling order:', err);
        res.status(500).json({ success: false, message: 'Failed to cancel order.' });
    }
});

// GET /orders/my - get all orders for the logged-in member
router.get('/my', ensureAuthenticated, async (req, res) => {
    try {
        const orders = await SaleOrder.getByMember(req.session.userId);
        res.json({ success: true, orders });
    } catch (err) {
        console.error('Error fetching member orders:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch orders.' });
    }
});

// POST /orders - place an order for a single product
router.post('/', ensureAuthenticated, async (req, res) => {
    try {
        const { product_id, quantity, delivery_address } = req.body;
        const result = await SaleOrder.create(req.session.userId, product_id, quantity, delivery_address);
        res.json(result);
    } catch (err) {
        console.error('Error creating order:', err);
        res.status(500).json({ success: false, message: err.message || 'Failed to place order.' });
    }
});

module.exports = router;
