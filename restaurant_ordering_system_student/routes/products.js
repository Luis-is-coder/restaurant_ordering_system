const express = require('express');
const router = express.Router();
const Product = require('../models/Product');

// GET /products - retrieve all products
router.get('/', async (req, res) => {
    try {
        const products = await Product.findAll();
        res.json({ success: true, products });
    } catch (error) {
        console.error('Error fetching products:', error);
        res.status(500).json({ success: false, message: 'Failed to retrieve products' });
    }
});

// GET /products/:id - retrieve a single product by ID
router.get('/:id', async (req, res) => {
    try {
        const product = await Product.findById(req.params.id);
        if (!product) {
            return res.status(404).json({ success: false, message: 'Product not found' });
        }
        res.json({ success: true, product });
    } catch (error) {
        console.error('Error fetching product:', error);
        res.status(500).json({ success: false, message: 'Failed to retrieve product' });
    }
});

module.exports = router;
