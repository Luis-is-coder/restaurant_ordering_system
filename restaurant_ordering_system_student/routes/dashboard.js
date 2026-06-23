const express = require('express');
const path = require('path');
const { ensureAuthenticated, ensureAdmin } = require('../middleware/auth');
const SaleOrder = require('../models/SaleOrder');
const Product = require('../models/Product');
const Feedback = require('../models/Feedback');

const router = express.Router();

// Dashboard page
router.get('/', ensureAuthenticated, ensureAdmin, (req, res) => {
    res.sendFile(path.join(__dirname, '../views/dashboard.html'));
});

// Dashboard data API
router.get('/data', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const filters = {
            startDate:       req.query.start_date || null,
            endDate:         req.query.end_date   || null,
            productCategory: req.query.category   || null,
            sortBy:          req.query.sort_by    || 'order_date',
            sortOrder:       req.query.sort_order || 'DESC'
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

// GET /dashboard/products/unavailable
router.get('/products/unavailable', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const products = await Product.getUnavailable();
        res.json({ success: true, products });
    } catch (err) {
        console.error('Error fetching unavailable products:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch unavailable products.' });
    }
});

// GET /dashboard/feedback — serve page
router.get('/feedback', ensureAuthenticated, ensureAdmin, (req, res) => {
    res.sendFile(path.join(__dirname, '../views/admin-feedback.html'));
});

// GET /dashboard/feedback/products — all products with rating stats
router.get('/feedback/products', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const products = await Product.findAll();
        res.json({ success: true, products, user: { name: req.session.userName } });
    } catch (err) {
        console.error('Error fetching feedback products:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch products.' });
    }
});

// GET /dashboard/feedback/:productId — reviews for one product
// NOTE: must be defined AFTER /feedback/products to avoid "products" matching :productId
router.get('/feedback/:productId', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const feedback = await Feedback.getByProduct(req.params.productId);
        res.json({ success: true, feedback });
    } catch (err) {
        console.error('Error fetching product feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch feedback.' });
    }
});

// PUT /dashboard/products/:productId/availability
router.put('/products/:productId/availability', ensureAuthenticated, ensureAdmin, async (req, res) => {
    try {
        const { is_available } = req.body;
        const result = await Product.updateAvailability(req.params.productId, is_available);
        res.json(result);
    } catch (err) {
        console.error('Error updating product availability:', err);
        res.status(500).json({ success: false, message: 'Failed to update product availability.' });
    }
});

module.exports = router;
