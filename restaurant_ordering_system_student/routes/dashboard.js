const express = require('express');
const path = require('path');
const { ensureAuthenticated, ensureAdmin } = require('../middleware/auth');
const SaleOrder = require('../models/SaleOrder');
const Product = require('../models/Product');

const router = express.Router();

// Dashboard page
router.get('/', ensureAuthenticated, ensureAdmin, (req, res) => {
    res.sendFile(path.join(__dirname, '../views/dashboard.html'));
});

// Dashboard data API
router.get('/data', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const filters = {
            startDate:       req.query.start_date   || null,
            endDate:         req.query.end_date     || null,
            productCategory: req.query.category     || null,
            sortBy:          req.query.sort_by      || 'order_date',
            sortOrder:       req.query.sort_order   || 'DESC'
        };

        const orders     = await SaleOrder.getSummary(filters);
        const categories = await Product.getCategories();

        res.json({
            success: true,
            orders,
            categories,
            filters,
            user: { name: req.session.userName }
        });
    } catch (err) {
        console.error('Error loading dashboard data:', err);
        res.status(500).json({ success: false, message: 'Failed to load dashboard data.' });
    }
});

module.exports = router;