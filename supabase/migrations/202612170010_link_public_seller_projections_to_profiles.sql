ALTER TABLE public.seller_public_profiles
  ADD CONSTRAINT seller_public_profiles_id_fkey
  FOREIGN KEY (id) REFERENCES public.profiles(id) ON DELETE CASCADE;

ALTER TABLE public.seller_rating_summary
  ADD CONSTRAINT seller_rating_summary_seller_id_fkey
  FOREIGN KEY (seller_id) REFERENCES public.profiles(id) ON DELETE CASCADE;