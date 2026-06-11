const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const { ensureAuthenticated, ensureAdmin } = require('../middleware/auth');

// GET /orders/check/:productId - get order state for this product
router.get('/check/:productId', ensureAuthenticated, async (req, res) => {
    try {
        const result = await pool.query(
            'SELECT * FROM get_member_order_for_product($1, $2)',
            [req.session.userId, req.params.productId]
        );
        const row = result.rows[0];
        res.json({
            success:         true,
            packingOrderId:  row.packing_order_id,
            hasCompleted:    row.has_completed
        });
    } catch (err) {
        console.error('Error checking order:', err);
        res.status(500).json({ success: false, packingOrderId: null, hasCompleted: false });
    }
});

// PUT /orders/:orderId/status - admin updates order status
router.put('/:orderId/status', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const { status, reason } = req.body;
        const result = await pool.query(
            'SELECT * FROM update_order_status($1, $2, $3)',
            [req.params.orderId, status, reason || null]
        );
        res.json(result.rows[0]);
    } catch (err) {
        console.error('Error updating order status:', err);
        res.status(500).json({ success: false, message: 'Failed to update order status.' });
    }
});

// PUT /orders/:orderId/cancel - customer cancels own PACKING order
router.put('/:orderId/cancel', ensureAuthenticated, async (req, res) => {
    try {
        const result = await pool.query(
            'SELECT * FROM cancel_order($1, $2)',
            [req.params.orderId, req.session.userId]
        );
        res.json(result.rows[0]);
    } catch (err) {
        console.error('Error cancelling order:', err);
        res.status(500).json({ success: false, message: 'Failed to cancel order.' });
    }
});

// GET /orders/my - get all orders for the logged-in member
router.get('/my', ensureAuthenticated, async (req, res) => {
    try {
        const result = await pool.query(
            'SELECT * FROM get_member_orders($1)',
            [req.session.userId]
        );
        res.json({ success: true, orders: result.rows });
    } catch (err) {
        console.error('Error fetching member orders:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch orders.' });
    }
});

// POST /orders - place an order for a single product
router.post('/', ensureAuthenticated, async (req, res) => {
    try {
        const { product_id, quantity, delivery_address } = req.body;
        const memberId = req.session.userId;

        const result = await pool.query(
            'SELECT * FROM create_sale_order($1, $2, $3, $4)',
            [memberId, product_id, quantity || 1, delivery_address || '']
        );

        res.json(result.rows[0]);
    } catch (err) {
        console.error('Error creating order:', err);
        res.status(500).json({ success: false, message: err.message || 'Failed to place order.' });
    }
});

module.exports = router;
