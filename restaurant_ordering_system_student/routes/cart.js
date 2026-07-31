// routes/cart.js
const express = require('express');
const router = express.Router();
const CartController = require('../controllers/cartController');
const { ensureAuthenticated } = require('../middleware/auth');

// Pages
router.get('/create', ensureAuthenticated, CartController.showCreatePage);
router.get('/retrieve/all', ensureAuthenticated, CartController.showRetrieveAllPage);

// API
router.post('/items', ensureAuthenticated, CartController.createCartItems);
router.get('/items', ensureAuthenticated, CartController.getCartItems);
router.put('/items/:cartItemId', ensureAuthenticated, CartController.updateCartItems);
router.delete('/items/:cartItemId', ensureAuthenticated, CartController.deleteCartItems);
router.get('/summary', ensureAuthenticated, CartController.getCartSummary);

module.exports = router;
