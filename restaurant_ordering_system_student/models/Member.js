// models/Member.js
const pool = require('../config/database');
const bcrypt = require('bcryptjs');

class Member {
    static async findByUsername(username) {
        const result = await pool.query('SELECT * FROM get_member_by_username($1)', [username]);
        return result.rows[0];
    }

    static async findByEmail(email) {
        const result = await pool.query('SELECT * FROM get_member_by_email($1)', [email]);
        return result.rows[0];
    }

    static async validatePassword(plainPassword, hashedPassword) {
        return await bcrypt.compare(plainPassword, hashedPassword);
    }

    static async create(userData) {
        const { username, email, password, firstName, lastName } = userData;
        const hashedPassword = await bcrypt.hash(password, 10);
        const result = await pool.query(
            'SELECT * FROM register_member($1, $2, $3, $4, $5)',
            [username, email, hashedPassword, firstName, lastName]
        );
        const row = result.rows[0];
        if (!row.success) throw new Error(row.message);
        return row.member_id;
    }
}

module.exports = Member;