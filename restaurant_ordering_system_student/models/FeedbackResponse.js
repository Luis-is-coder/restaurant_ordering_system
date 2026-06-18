const pool = require('../config/database');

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

module.exports = FeedbackResponse;
