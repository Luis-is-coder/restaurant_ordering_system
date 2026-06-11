// routes/productsPage.js
const express = require('express');
const path = require('path');
const { ensureAuthenticated } = require('../middleware/auth');

const router = express.Router();

// GET /member/products - serve products page
router.get('/products', ensureAuthenticated, (req, res) => {
  res.sendFile(path.join(__dirname, '../views/products.html'));
});

// GET /member/product-detail - serve product detail page
router.get('/product-detail', ensureAuthenticated, (req, res) => {
  res.sendFile(path.join(__dirname, '../views/product-detail.html'));
});

// GET /member/my-orders - serve my orders page
router.get('/my-orders', ensureAuthenticated, (req, res) => {
  res.sendFile(path.join(__dirname, '../views/my-orders.html'));
});

// GET /member/my-feedback - serve my feedback page
router.get('/my-feedback', ensureAuthenticated, (req, res) => {
  res.sendFile(path.join(__dirname, '../views/my-feedback.html'));
});

// GET /member/me - return current session user info
router.get('/me', ensureAuthenticated, (req, res) => {
  res.json({
    success: true,
    user: {
      userId:   req.session.userId,
      userName: req.session.userName,
      userRole: req.session.userRole
    }
  });
});

module.exports = router;