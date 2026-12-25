# Tanzania Product Taxonomy Release

This release expands SokoLink's Tanzania marketplace listing taxonomy.

- Home Appliances includes fans and appliance subcategories.
- Fans include standing, ceiling, portable, tower, wall, table, and rechargeable types.
- Kitchen Appliances includes blenders, popcorn makers, microwaves, kettles, food processors, and additional common appliance types.
- Category-aware brand suggestions are read from the public, RLS-protected marketplace brand catalog.
- Product-title routing for common items such as fan, blender, van, and popcorn machine works locally without consuming OpenAI API credits.

Database migration: `20261225000100_expand_tanzania_appliance_taxonomy.sql`.

No existing listings, orders, users, payment records, or roles were deleted or rewritten.
