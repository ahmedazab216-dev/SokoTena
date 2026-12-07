-- SokoTena used-item listing media fields
alter table public.products add column if not exists image_urls text[] not null default '{}';
alter table public.products add column if not exists video_url text;
alter table public.products add column if not exists condition text not null default 'Used - Good condition';
update public.products set image_urls=array[image_url]
where coalesce(array_length(image_urls,1),0)=0 and image_url is not null and image_url<>'';
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('sokotena-products','sokotena-products',true,52428800,array['image/jpeg','image/png','image/webp','image/heic','video/mp4','video/quicktime','video/webm'])
on conflict (id) do update set file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
