// prisma/seed-discount-rules.js
// One-off seed script for the checkout discount demo data. Run with:
//   node prisma/seed-discount-rules.js
const prisma = require('../config/prisma');

async function main() {
    const margheritaPizza = await prisma.product.findFirst({ where: { name: 'Margherita Pizza' } });
    if (!margheritaPizza) {
        throw new Error('Margherita Pizza product not found - cannot seed quantity discount rules.');
    }

    await prisma.productDiscountRule.createMany({
        data: [
            {
                discountType: 'QUANTITY',
                productId: margheritaPizza.productId,
                minQuantity: 3,
                discountPercent: 10,
                description: 'Buy 3 Margherita Pizza get 10% off',
            },
            {
                discountType: 'QUANTITY',
                productId: margheritaPizza.productId,
                minQuantity: 5,
                discountPercent: 15,
                description: 'Buy 5 Margherita Pizza get 15% off',
            },
            {
                discountType: 'CART_VALUE',
                minCartValue: 100,
                discountPercent: 5,
                description: 'Spend $100 get 5% off',
            },
        ],
    });

    await prisma.deliveryFeeRule.createMany({
        data: [
            { minCartValue: 0, maxCartValue: 50, deliveryFee: 8, description: 'Under $50' },
            { minCartValue: 50, maxCartValue: 100, deliveryFee: 5, description: '$50 to $99.99' },
            { minCartValue: 100, maxCartValue: null, deliveryFee: 0, description: '$100 and above (free delivery)' },
        ],
    });

    console.log('Seeded product discount rules and delivery fee rules.');
}

main()
    .catch((e) => {
        console.error(e);
        process.exit(1);
    })
    .finally(() => prisma.$disconnect());
