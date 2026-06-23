const pool = require('../config/database');
const Product = require('./Product');

class SaleOrder {
    static async getSummary(filters = {}) {
        const { startDate, endDate, productCategory, sortBy, sortOrder } = filters;
        const result = await pool.query(
            'SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5)',
            [
                startDate    || null,
                endDate      || null,
                productCategory || null,
                sortBy       || 'order_date',
                sortOrder    || 'DESC'
            ]
        );
        return result.rows;
    }

    static async create(memberId, productId, quantity, deliveryAddress) {
        const result = await pool.query(
            'SELECT * FROM create_sale_order($1, $2, $3, $4)',
            [memberId, productId, quantity || 1, deliveryAddress || '']
        );
        return result.rows[0];
    }

    static async getByMember(memberId) {
        const result = await pool.query(
            'SELECT * FROM get_member_orders($1)',
            [memberId]
        );
        return result.rows;
    }

    static async checkForProduct(memberId, productId) {
        const result = await pool.query(
            'SELECT * FROM get_member_order_for_product($1, $2)',
            [memberId, productId]
        );
        return result.rows[0];
    }

    static async updateStatus(orderId, status) {
        const result = await pool.query(
            'SELECT * FROM update_order_status($1, $2)',
            [orderId, status]
        );
        return result.rows[0];
    }

    static async cancel(orderId, memberId) {
        const result = await pool.query(
            'SELECT * FROM cancel_order($1, $2)',
            [orderId, memberId]
        );
        return result.rows[0];
    }
}

module.exports = SaleOrder;
