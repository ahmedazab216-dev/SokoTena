-- Enforce that a shelf's optional department belongs to the same seller.
-- Preserve the existing ON DELETE SET NULL behavior for department_id only.
-- MATCH SIMPLE keeps unassigned shelves valid when department_id is NULL.

ALTER TABLE public.seller_shop_departments
  ADD CONSTRAINT seller_shop_departments_id_seller_id_key
  UNIQUE (id, seller_id);

ALTER TABLE public.seller_shop_shelves
  DROP CONSTRAINT seller_shop_shelves_department_id_fkey;

ALTER TABLE public.seller_shop_shelves
  ADD CONSTRAINT seller_shop_shelves_department_seller_fkey
  FOREIGN KEY (department_id, seller_id)
  REFERENCES public.seller_shop_departments (id, seller_id)
  ON DELETE SET NULL (department_id);

CREATE INDEX IF NOT EXISTS seller_shop_shelves_department_seller_idx
  ON public.seller_shop_shelves (department_id, seller_id)
  WHERE department_id IS NOT NULL;
