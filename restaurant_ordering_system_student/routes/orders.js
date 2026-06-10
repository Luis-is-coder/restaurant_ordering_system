const express = require('express');
const router = express.Router();
const pool = require('../config/database');
const { ensureAuthenticated } = require('../middleware/auth');

// GET /orders/check/:productId - check if user has a completed order for this product
router.get('/check/:productId', ensureAuthenticated, async (req, res) => {
    try {
        const result = await pool.query(
            `SELECT EXISTS (
                SELECT 1 FROM public.sale_order so
                JOIN public.sale_order_item soi ON so.order_id = soi.order_id
                WHERE so.member_id = $1
                  AND soi.product_id = $2
                  AND so.status = 'COMPLETED'
            ) AS has_order`,
            [req.session.userId, req.params.productId]
        );
        res.json({ success: true, hasOrder: result.rows[0].has_order });
    } catch (err) {
        console.error('Error checking order:', err);
        res.status(500).json({ success: false, hasOrder: false });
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
