const pool = require('../config/database');

class Feedback {
    static async create(memberId, productId, rating, comment) {
        const result = await pool.query(
            'SELECT * FROM create_feedback($1, $2, $3, $4)',
            [memberId, productId, rating, comment]
        );
        return result.rows[0];
    }

    static async update(feedbackId, memberId, rating, comment) {
        const result = await pool.query(
            'SELECT * FROM update_feedback($1, $2, $3, $4)',
            [feedbackId, memberId, rating, comment]
        );
        return result.rows[0];
    }

    static async delete(feedbackId, memberId) {
        const result = await pool.query(
            'SELECT * FROM delete_feedback($1, $2)',
            [feedbackId, memberId]
        );
        return result.rows[0];
    }

    static async getByMember(memberId) {
        const result = await pool.query(
            'SELECT * FROM get_feedback($1)',
            [memberId]
        );
        return result.rows;
    }

    static async getByProduct(productId) {
        const result = await pool.query(
            `SELECT f.feedback_id, f.member_id, m.username, f.product_id,
                    f.rating, f.comment, f.created_at, f.updated_at
             FROM public.feedback f
             JOIN public.member m ON f.member_id = m.member_id
             WHERE f.product_id = $1
             ORDER BY f.updated_at DESC`,
            [productId]
        );
        return result.rows;
    }
}

class FeedbackResponse {
    static async create(feedbackId, memberId, responseText) {
        const result = await pool.query(
            'SELECT * FROM create_response($1, $2, $3)',
            [feedbackId, memberId, responseText]
        );
        return result.rows[0];
    }

    static async getByFeedback(feedbackId) {
        const result = await pool.query(
            'SELECT * FROM get_response($1)',
            [feedbackId]
        );
        return result.rows;
    }

    static async delete(responseId, memberId) {
        const result = await pool.query(
            'SELECT * FROM delete_response($1, $2)',
            [responseId, memberId]
        );
        return result.rows[0];
    }
}

module.exports = { Feedback, FeedbackResponse };