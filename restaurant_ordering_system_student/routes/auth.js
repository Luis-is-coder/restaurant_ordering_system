const express = require('express');
const router = express.Router();
const path = require('path');
const Member = require('../models/Member');

// Serve login page
router.get('/login', (req, res) => {
    res.sendFile(path.join(__dirname, '../views/login.html'));
});

// Serve register page
router.get('/register', (req, res) => {
    res.sendFile(path.join(__dirname, '../views/register.html'));
});

// Handle login
router.post('/login', async (req, res) => {
    try {
        const { email, password } = req.body;

        if (!email || !password) {
            return res.json({ success: false, message: 'Email and password are required' });
        }

        const user = await Member.findByEmail(email);

        if (!user) {
            return res.json({ success: false, message: 'Invalid email or password' });
        }

        const isValidPassword = await Member.validatePassword(password, user.password_hash);
        if (!isValidPassword) {
            return res.json({ success: false, message: 'Invalid email or password' });
        }

        req.session.userId   = user.member_id;
        req.session.userRole = user.role;
        req.session.userName = user.username;
        req.session.email    = email;

        let redirectUrl;
        if (user.role === 'ADMIN') {
            redirectUrl = '/dashboard';
        } else if (user.role === 'USER') {
            redirectUrl = '/member/products';
        } else {
            redirectUrl = '/login';
        }

    // Save session before responding
    req.session.save((err) => {
        if (err) {
            console.error('Session save error:', err);
            return res.json({ success: false, message: 'Session error' });
        }

        res.json({
            success: true,
            message: 'Login successful',
            redirectUrl,
            user: {
                id:    user.member_id,
                name:  user.username,
                email: user.email,
                role:  user.role
            }
        });
    });

    } catch (error) {
        res.json({ success: false, message: 'An error occurred during login' });
    }
});

// Handle registration
router.post('/register', async (req, res) => {
    try {
        const { username, email, password, first_name, last_name } = req.body;

        if (!username || !email || !password || !first_name || !last_name) {
            return res.json({ success: false, message: 'All fields are required' });
        }

        const memberId = await Member.create({
            username,
            email,
            password,
            firstName: first_name,
            lastName:  last_name
        });

        req.session.userId   = memberId;
        req.session.userRole = 'USER';
        req.session.userName = username;
        req.session.email    = email;

        res.json({
            success:     true,
            message:     'Registration successful',
            redirectUrl: '/member/products'
        });

    } catch (error) {
        res.json({ success: false, message: error.message || 'An error occurred during registration' });
    }
});

// Handle logout
router.get('/logout', (req, res) => {
    req.session.destroy((err) => {
        if (err) return res.redirect('/dashboard');
        res.redirect('/login');
    });
});

module.exports = router;
