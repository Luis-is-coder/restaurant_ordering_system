const express = require('express');
const router = express.Router();
const Feedback = require('../models/Feedback');
const FeedbackResponse = require('../models/FeedbackResponse');
const { ensureAuthenticated } = require('../middleware/auth');

// POST /feedback - create feedback
router.post('/', ensureAuthenticated, async (req, res) => {
    try {
        const { product_id, rating, comment } = req.body;
        const memberId = req.session.userId;
        const result = await Feedback.create(memberId, product_id, rating, comment);
        res.json(result);
    } catch (err) {
        console.error('Error creating feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to create feedback.' });
    }
});

// PUT /feedback/:id - update feedback
router.put('/:id', ensureAuthenticated, async (req, res) => {
    try {
        const { rating, comment } = req.body;
        const memberId = req.session.userId;
        const result = await Feedback.update(req.params.id, memberId, rating, comment);
        res.json(result);
    } catch (err) {
        console.error('Error updating feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to update feedback.' });
    }
});

// DELETE /feedback/:id - delete feedback
router.delete('/:id', ensureAuthenticated, async (req, res) => {
    try {
        const memberId = req.session.userId;
        const result = await Feedback.delete(req.params.id, memberId);
        res.json(result);
    } catch (err) {
        console.error('Error deleting feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to delete feedback.' });
    }
});

// GET /feedback/my - get all feedback by the logged-in member
router.get('/my', ensureAuthenticated, async (req, res) => {
    try {
        const memberId = req.session.userId;
        const rows = await Feedback.getByMember(memberId);
        res.json({ success: true, feedback: rows });
    } catch (err) {
        console.error('Error fetching feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch feedback.' });
    }
});

// GET /feedback/product/:productId - get all feedback for a product
router.get('/product/:productId', ensureAuthenticated, async (req, res) => {
    try {
        const rows = await Feedback.getByProduct(req.params.productId);
        res.json({ success: true, feedback: rows });
    } catch (err) {
        console.error('Error fetching product feedback:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch feedback.' });
    }
});

// POST /feedback/:id/responses - create a response
router.post('/:id/responses',ensureAuthenticated, async (req, res) => {
    try {
        const responseText = req.body.responseText;
        const memberId = req.session.userId;
        const result = await FeedbackResponse.create(req.params.id, memberId, responseText);
        res.json(result);
    } catch (err) {
        console.error('Error creating response:', err);
        res.status(500).json({ success: false, message: 'Failed to create response.' });
    }
});


// GET /feedback/:id/responses - get all responses for a feedback
router.get('/:id/responses', ensureAuthenticated, async (req, res) => {
    try {
        const rows = await FeedbackResponse.getByFeedback(req.params.id);
        res.json({ success: true, responses: rows });
    } catch (err) {
        console.error('Error fetching responses:', err);
        res.status(500).json({ success: false, message: 'Failed to fetch responses.' });
    }
});

// DELETE /feedback/responses/:responseId - delete a response
router.delete('/responses/:responseId', ensureAuthenticated, async (req, res) => {
    try {
        const memberId = req.session.userId;
        const result = await FeedbackResponse.delete(req.params.responseId, memberId);
        res.json(result);
    } catch (err) {
        console.error('Error deleting response:', err);
        res.status(500).json({ success: false, message: 'Failed to delete response.' });
    }
});


module.exports = router;
