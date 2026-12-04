# Restaurant Ordering System 

A full-stack web application for a restaurant ordering system with customer and admin interfaces, built using Node.js, Express, and PostgreSQL.

Built for ST0525 Database Systems CA1, extended for CA2 with a Prisma ORM-backed
cart/checkout flow, a transactional order-placement stored procedure, and an
indexing exercise on a separate `manufacturer` database.

---
## YouTube Link
https://youtu.be/4UV-wj3W3ow?si=uEYg8fmaUDW-zeYv


## CA2 Additions

- **Prisma ORM** integrated into the existing codebase (`prisma/schema.prisma`,
  `prisma/migrations/`) and used for the cart feature instead of raw SQL.
- **Cart management** — add / update / delete / retrieve cart items and a cart
  summary, all backed by Prisma (`models/Cart.js`, `controllers/cartController.js`,
  `routes/cart.js`). Pages at `/cart/create` and `/cart/retrieve/all`.
- **Checkout** — calculates product discounts (quantity-based and
  cart-value-based, driven by the `product_discount_rule` table) and a tiered
  delivery fee (`delivery_fee_rule` table), so new discount/fee tiers can be
  added as data rows without code changes (`models/Checkout.js`,
  `routes/checkout.js`, page at `/checkout`).
- **Order placement transaction** — the `place_orders` stored procedure
  (`database/place_orders.sql`) processes a member's cart into a `sale_order`.
  Each cart item runs in its own `BEGIN`/`EXCEPTION` block so an unavailable
  item is skipped (and left in the cart) without rolling back items already
  ordered earlier in the same call.
- **Indexing exercise** on a separate `manufacturer` database (not integrated
  into this app — see the CA2 report for the 6 proposed queries, the index
  applied for each, and before/after `EXPLAIN ANALYSE` evidence).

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
---

### Step 2 — Configure Environment Variables

The `.env` file is located at the project root. Update the values to match your PostgreSQL setup, including `DATABASE_URL` (used by Prisma).
---

### Step 3 — Install Dependencies

In your terminal, navigate to the project folder and run:

```bash
npm install
```

---

### Step 4 — Generate the Prisma Client

Needed once after `npm install`, and again after any `prisma/schema.prisma` change:

```bash
npx prisma generate
```

If setting up from scratch against an already-restored database, baseline
Prisma against it instead of migrating:

```bash
npx prisma migrate resolve --applied 0_init
```

---

### Step 5 — Start the Application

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
│   └── database.js                         # PostgreSQL connection pool (raw SQL side)
├── prisma/
│   ├── schema.prisma                       # Prisma models (cart, cartItem, discount/fee rules, ...)
│   └── migrations/                         # Migration history, incl. 0_init baseline
├── database/
│   ├── restaurant_db_restore.sql           # Base schema + seed data  ← run first
│   ├── feedback_and_feedbackResponse.sql   # Additional entity tables ← run second
│   ├── functions_&_stored_procedures.sql   # All stored procedures    ← run third
│   └── place_orders.sql                    # CA2: order-placement transaction procedure
├── middleware/
│   └── auth.js                             # Role-based access control
├── utils/
│   └── errors.js                           # ValidationError / NotFoundError (used by Cart/Checkout)
├── models/
│   ├── Member.js                           
│   ├── Product.js                          
│   ├── SaleOrder.js                        
│   ├── Feedback.js                         
│   ├── FeedbackResponse.js                 
│   ├── Cart.js                             # CA2: Prisma-backed cart CRUD
│   └── Checkout.js                         # CA2: discount + delivery-fee calculation
├── controllers/
│   ├── cartController.js                   # CA2
│   └── checkoutController.js               # CA2
├── routes/
│   ├── auth.js                              register, logout
│   ├── products.js                         
│   ├── productsPage.js                     
│   ├── orders.js                           
│   ├── feedback_and_responses.js           
│   ├── dashboard.js
│   ├── cart.js                             # CA2
│   └── checkout.js                         # CA2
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

**Cart/checkout uses Prisma, everything else uses raw SQL functions**
CA2 required the cart feature specifically to be implemented via Prisma ORM.
Rather than mixing both approaches within the same feature, the split is
kept clean along feature lines: `Cart.js`/`Checkout.js` use `prisma.*` calls
end to end, while everything carried over from CA1 keeps calling PostgreSQL
functions/procedures through the `pg` pool.

**Discount/delivery rules are data, not code**
`product_discount_rule` and `delivery_fee_rule` hold the actual discount
tiers (e.g. "buy 3 get 10% off", "spend $100 get 5% off", delivery-fee
brackets). `Checkout.calculateCheckout()` reads and applies whichever rules
are active rather than hardcoding thresholds, so a new tier is a new row,
not a code change.

**Cart uniqueness enforced at the database, not just in code**
`cart` has a `UNIQUE(member_id)` constraint (one cart per member) and
`cart_item` has `UNIQUE(cart_id, product_id)` (a product appears at most
once per cart, quantity increments instead of duplicating rows) — same
pattern as the `feedback` uniqueness constraint above.

**`place_orders` emulates per-item savepoints**
Cart items are processed in a loop where each iteration is wrapped in its
own `BEGIN`/`EXCEPTION` block. An unavailable item is counted and skipped;
an unexpected error on one item only rolls back that item, not the ones
already committed earlier in the same procedure call — matching the
"emulating savepoints" pattern taught for stored procedures, rather than
using explicit `SAVEPOINT`/`ROLLBACK TO`, which PL/pgSQL doesn't allow
directly inside a `BEGIN`/`EXCEPTION` block.

---

## Dependencies

| Package | Purpose |
|---|---|
| `express` | Web framework |
| `express-session` | Session-based authentication |
| `bcryptjs` | Password hashing |
| `pg` | PostgreSQL client (raw SQL / stored procedure calls) |
| `@prisma/client` | Generated Prisma Client (CA2: cart/checkout) |
| `prisma-case-format` *(dev)* | One-time snake_case ↔ camelCase schema conversion |
| `dotenv` | Environment variable loading |
| `multer` | Multipart form handling |
| `nodemon` *(dev)* | Auto-restart on file changes |
| `prisma` *(dev)* | Prisma CLI (`generate`, `migrate`) |

---

## Manufacturer Database (Indexing Exercise)

Separate from the app database. Create a `manufacturer` database and restore
it from `manufacturer_restore.sql` (see the CA2 Setup Guide). It is not
connected to this application — the 6 proposed queries, the index applied
for each, and the before/after performance evidence are documented in the
CA2 report only.



