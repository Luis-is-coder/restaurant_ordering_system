// models/Product.js
const pool = require('../config/database');

class Product {
    static async findAll() {
        const result = await pool.query('SELECT * FROM get_all_products()');
        return result.rows;
    }

    static async findById(productId) {
        const result = await pool.query('SELECT * FROM get_product_by_id($1)', [productId]);
        return result.rows[0];
    }

    static async getCategories() {
        const result = await pool.query('SELECT * FROM get_product_categories()');
        return result.rows.map(row => row.category);
    }
}

module.exports = Product;