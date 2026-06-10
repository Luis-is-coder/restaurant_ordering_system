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
}

module.exports = SaleOrder;
