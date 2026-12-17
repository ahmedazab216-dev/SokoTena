# My Shop, Shelf Gallery and AI Shelf-to-Listings Workflow

This is a required SokoLink Business workflow for the Tanzania-only marketplace. It must be implemented in the app UI and backend; a database table or standalone assistant page alone is not completion.

## Seller entry point: My Shop
- Add a visible, persistent **My Shop** entry in the signed-in seller navigation/account area.
- Open an owner-only shop dashboard, distinct from the public read-only storefront.
- Create/edit shop name, business category, description, logo/avatar, wide shop sign/banner, and multiple shop/gallery photos.
- Show a public preview and an explicit publish/unpublish control.
- Keep public contact visibility opt-in and keep precise private location data private.
- Shop business category controls suggested shop departments, but sellers can add/rename their own departments.

## Shop departments and inventory
- Allow a seller to create shop departments/sections (e.g. Phones, Tablets, Phone Accessories, Chargers, Cases).
- Assign existing listings to a department and manage stock/listing state.
- A department can contain individual product listings and shelf/gallery displays.
- A shelf display is a single image showing a full shelf/group of products, with seller-provided shelf title, optional caption, and price labels/notes. It is not falsely represented as independently searchable product inventory.
- A shelf can be edited, replaced, reordered, hidden, or deleted by its owner.

## Shelf photo upload and optional AI assistance
Immediately after uploading a shelf photo, show a clear choice:
1. **Publish shelf photo as-is** (manual shelf display); or
2. **Let AI identify individual products** (optional, never automatic).

For the AI path:
- Analyze the uploaded shelf image and return a reviewable list of candidate products with a proposed crop/region for each clearly separable item, suggested title, department/category, visible brand/model only when legible, and a price suggestion only when supported by approved pricing data. Never invent exact shelf-tag prices or claim an inferred price is verified.
- If a price is not readable or trustworthy, ask the seller to enter it; show “price needed” rather than guessing. Any market estimate must be clearly labelled as an estimate and explain that the seller chooses the final price.
- Show each candidate as its own card with crop preview, editable title, category/department, price (or “add price”), and include/exclude toggle.
- Let seller crop/replace image manually, merge duplicates, remove false detections, and add missed products.
- The seller must review and confirm every candidate before individual product drafts are created. Never publish automatically.
- Create separate unpublished drafts, one per accepted product, preserving the original shelf photo as source/reference. Seller then completes required fields, validates category attributes, location, price and photos, and explicitly publishes.
- If product separation/cropping is unreliable, retain the shelf as a gallery photo and offer manual single-product photo capture instead.

## Privacy, safety and quality
- AI output is advisory and may be wrong. No fabricated product identity, condition, warranty, authenticity, stock count, or price.
- Shelf photos may include people, receipts, phone numbers or private information; warn sellers to avoid uploading sensitive material and provide a preview/delete option.
- Enforce seller ownership for shop assets, shelves and drafts with RLS and storage object policies.
- Keep public storefront fields separate from private seller profile/contact/location fields.
- Support English, Kiswahili, French and Arabic, including RTL.

## Acceptance tests before Android release
- Seller can find My Shop from the app without a deep link.
- New seller can create shop profile, add logo/banner and multiple gallery photos, save, reopen and edit.
- Public buyer can open the storefront and view the shop identity, departments, shelf gallery and individual products.
- Seller can add/edit/delete a shelf photo without creating individual listings.
- AI offer appears after shelf upload and can be declined.
- AI result produces multiple independently editable candidate cards when multiple products are distinguishable.
- Seller can correct/remove candidates and enter prices; no guessed price is silently saved.
- Accepting candidates creates drafts only; no product is public until seller explicitly publishes it.
- RLS blocks another seller from reading or changing private shop drafts/assets.
- Test phones, accessories and mixed-product shelf photos, low-quality photos, duplicate objects, unreadable tags, and AI/provider outage.
