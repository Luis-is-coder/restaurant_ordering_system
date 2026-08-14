// routes/checkout.js
const express = require('express');
const router = express.Router();
const CheckoutController = require('../controllers/checkoutController');
const { ensureAuthenticated } = require('../middleware/auth');

router.get('/', ensureAuthenticated, CheckoutController.showCheckoutPage);
router.get('/summary', ensureAuthenticated, CheckoutController.getCheckoutSummary);
router.get('/promotions', ensureAuthenticated, CheckoutController.getPromotions);
router.post('/place-order', ensureAuthenticated, CheckoutController.placeOrder);

module.exports = router;
