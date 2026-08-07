# Restaurant Ordering System 

A full-stack web application for a restaurant ordering system with customer and admin interfaces, built using Node.js, Express, and PostgreSQL.

---

## Prerequisites

Before running the application, ensure the following are installed:

| Requirement | Version |
|---|---|
| Node.js | 18 or above |
| PostgreSQL | 14 or above (tested on 17) |
| pgAdmin 4 | Any recent version (for running SQL scripts) |

---

## Setup Instructions

### Step 1 — Restore the Database

Open **pgAdmin 4**, connect to your PostgreSQL server, and run the following SQL files **in this exact order**:

1. `database/restaurant_db_restore.sql` — creates the database, base tables, and seed data
2. `database/feedback_and_feedbackResponse.sql` — creates the `feedback` and `feedback_response` tables
3. `database/functions_&_stored_procedures.sql` — creates all stored procedures and functions

> **CA2 addition:** if you ever restore the database from a backup taken before the checkout/order-placement feature was added, re-run `database/place_orders.sql` afterward to recreate the `place_orders` stored procedure (it handles turning a cart into a sale order at checkout).

---

### Step 2 — Configure Environment Variables

The `.env` file is located at the project root. Update the values to match your PostgreSQL setup.
---

### Step 3 — Install Dependencies

In your terminal, navigate to the project folder and run:

```bash
npm install
```

---

### Step 4 — Start the Application

```bash
# Standard start
npm start

# Development mode (auto-restarts on file changes)
npm run dev
```

The server starts at: **http://localhost:3000**

---

## Test Accounts

Use the following seeded accounts to test the application:

| Role | Email | Password |
|---|---|---|
| Admin | sally@example.com | Password123 |
| Customer | teddy@example.com | Password123 |

> If these accounts are not in your restored database, register a new account via `/register`. To create an admin account, manually insert a row into `public.member_role` with `role = 'ADMIN'` for the member's ID.

---

## Project Structure

```
restaurant_ordering_system_student/
├── config/
│   └── database.js                         # PostgreSQL connection pool
├── database/
│   ├── restaurant_db_restore.sql           # Base schema + seed data  ← run first
│   ├── feedback_and_feedbackResponse.sql   # Additional entity tables ← run second
│   └── functions_&_stored_procedures.sql   # All stored procedures    ← run third
├── middleware/
│   └── auth.js                             # Role-based access control
├── models/
│   ├── Member.js                           
│   ├── Product.js                          
│   ├── SaleOrder.js                        
│   ├── Feedback.js                         
│   └── FeedbackResponse.js                 
├── routes/
│   ├── auth.js                              register, logout
│   ├── products.js                         
│   ├── productsPage.js                     
│   ├── orders.js                           
│   ├── feedback_and_responses.js           
│   └── dashboard.js                       
├── views/                                  
├── public/
│   ├── css/style.css
│   └── js/dashboard.js
├── .env                                    
├── server.js                               
└── package.json
```

---

## Key Design Decisions

**All data logic at the database level**
Every database operation calls a stored procedure or function. No raw SQL is constructed in route handlers or model methods. This ensures business rules are enforced at the database level and the Node.js layer remains thin.

**MVC architecture**
- `routes/` — HTTP layer only (parse request → call model → send JSON response)
- `models/` — one class per entity; each static method wraps one stored procedure call
- `views/` — plain HTML files with embedded JavaScript using `fetch()` for all API calls

**Original tables not modified**
The five given tables (`member`, `member_role`, `product`, `sale_order`, `sale_order_item`) were not altered. 

The two additional entities — `feedback` and `feedback_response` — were added as new tables only.

**Role-based access control**
- `ensureAuthenticated` middleware checks `req.session.userId` on all protected routes
- `ensureAdmin` additionally checks `req.session.userRole === 'ADMIN'`
- Roles are stored in the `member_role` table and loaded at login

**One review per product per member**
Enforced by a `UNIQUE(member_id, product_id)` constraint on the `feedback` table, not just application logic.

**Cancelled orders excluded from Grand Total**
The My Orders page calculates the grand total only from non-cancelled orders, since cancelled orders are not charged.

**Average rating computed in SQL**
`ROUND(AVG(rating), 1)` is calculated inside `get_all_products()` and `get_feedback_by_product()` — not in JavaScript — ensuring consistent results across all views.

---

## Dependencies

| Package | Purpose |
|---|---|
| `express` | Web framework |
| `express-session` | Session-based authentication |
| `bcryptjs` | Password hashing |
| `pg` | PostgreSQL client |
| `dotenv` | Environment variable loading |
| `body-parser` | Request body parsing |
| `nodemon` *(dev)* | Auto-restart on file changes |
