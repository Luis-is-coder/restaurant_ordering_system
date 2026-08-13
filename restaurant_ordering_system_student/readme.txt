RESTAURANT ORDERING SYSTEM - README
====================================

Node.js + Express + PostgreSQL restaurant ordering system, built for ST0525
Database Systems CA1 and extended for CA2.


CA2 ADDITIONS (this submission)
--------------------------------
- Prisma ORM integrated into the existing codebase (see prisma/schema.prisma
  and prisma/migrations/) and used for the cart feature instead of raw SQL.
- Cart management: add / update / delete / retrieve cart items and a cart
  summary, all backed by Prisma (models/Cart.js, controllers/cartController.js,
  routes/cart.js). Pages at /cart/create and /cart/retrieve/all.
- Checkout: calculates product discounts (quantity-based and cart-value-based,
  data-driven via the product_discount_rule table) and a tiered delivery fee
  (delivery_fee_rule table), so new discount/fee tiers can be added as data
  without code changes (models/Checkout.js, routes/checkout.js, /checkout).
- Order placement transaction: the place_orders stored procedure
  (database/place_orders.sql) processes the member's cart into a sale_order.
  Each cart item is handled in its own BEGIN/EXCEPTION block so an
  unavailable item is skipped (and left in the cart) without rolling back
  items that were already successfully ordered earlier in the same call.
- Indexing exercise on a separate "manufacturer" database (not integrated
  into the app - see the CA2 report for the 6 proposed queries, the index
  created for each, and before/after EXPLAIN ANALYSE evidence).


FEATURES (CA1 + CA2)
---------------------
- Authentication: session-based login/registration with role-based access
  (member / admin)
- Product catalog with feedback (ratings + comments) and admin responses
- Cart management (CA2): create, update, delete, retrieve cart items;
  cart summary
- Checkout (CA2): product/cart-value discounts, tiered delivery fee,
  place-order transaction
- Order history and admin order summary (filter/sort)
- Admin dashboard and product availability management


TECH STACK
----------
- Node.js / Express (MVC-style: routes -> controllers -> models)
- PostgreSQL
- Prisma ORM (cart/checkout feature) + raw SQL via the `pg` driver and
  PL/pgSQL functions/stored procedures (everything carried over from CA1,
  plus place_orders)
- express-session for auth, bcryptjs for password hashing
- Vanilla HTML/CSS/JS front-end (Bootstrap-based)


PROJECT STRUCTURE
------------------
controllers/   Express request handlers
models/        Data access - either Prisma Client calls (Cart, Checkout) or
               `pg` calls into PostgreSQL functions/procedures (Member,
               Product, Feedback, SaleOrder, ...)
routes/        Express routers, mounted in server.js
views/         Static HTML pages served by controllers
public/        Static assets (JS/CSS) served directly by Express
prisma/        schema.prisma + migration history
database/      Exported SQL: full schema restore, standalone stored
               procedures/functions (functions_&_stored_procedures.sql,
               place_orders.sql), and misc scripts
middleware/    Auth guard (ensureAuthenticated)
utils/         Shared error types (ValidationError, NotFoundError, ...)


SETUP
-----
1. Install dependencies
     npm install

2. Restore the "restaurant" database in PostgreSQL from
   database/restaurant_db_restore.sql (see the "Backup and Restore" guide
   on BrightSpace). This includes the schema, seed data, and all
   functions/stored procedures, including place_orders.

3. Configure environment variables in .env (see .env for the expected keys:
   DB_HOST, DB_USER, DB_PASSWORD, DB_NAME, DB_PORT, DATABASE_URL,
   SESSION_SECRET, PORT).

4. Generate the Prisma client (needed once, and again after any schema
   change):
     npx prisma generate

   If setting up from scratch against an already-restored database, baseline
   Prisma against it instead of migrating (see prisma/migrations/0_init):
     npx prisma migrate resolve --applied 0_init

5. Start the server:
     npm start      (production)
     npm run dev     (nodemon, auto-restart)

   App runs at http://localhost:3000 by default (see PORT in .env).


MANUFACTURER DATABASE (indexing exercise)
------------------------------------------
Separate from the app database. Create a "manufacturer" database and restore
it from manufacturer_restore.sql (see the CA2 Setup Guide). It is not
connected to this application - the 6 proposed queries, the index created
for each, and the before/after performance evidence are documented in the
CA2 report only.
