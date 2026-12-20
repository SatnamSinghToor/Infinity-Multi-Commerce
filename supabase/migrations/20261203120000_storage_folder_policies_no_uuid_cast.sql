-- Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Database migration for storage folder policies no uuid cast.

drop policy if exists "avatars: own folder writes" on storage.objects;
create policy "avatars: own folder writes" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );

drop policy if exists "avatars: own folder updates" on storage.objects;
create policy "avatars: own folder updates" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  )
  with check (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );

drop policy if exists "avatars: own folder deletes" on storage.objects;
create policy "avatars: own folder deletes" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );



drop policy if exists "product images: own folder writes" on storage.objects;
create policy "product images: own folder writes" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'product-images'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );

drop policy if exists "product images: own folder updates" on storage.objects;
create policy "product images: own folder updates" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'product-images'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  )
  with check (
    bucket_id = 'product-images'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );



drop policy if exists "seller documents: own folder writes" on storage.objects;
create policy "seller documents: own folder writes" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'seller-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "seller documents: own folder updates" on storage.objects;
create policy "seller documents: own folder updates" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'seller-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'seller-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "seller documents: own folder deletes" on storage.objects;
create policy "seller documents: own folder deletes" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'seller-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "seller documents: own or admin reads" on storage.objects;
create policy "seller documents: own or admin reads" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'seller-documents'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );



drop policy if exists "delivery documents: own folder writes" on storage.objects;
create policy "delivery documents: own folder writes" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'delivery-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "delivery documents: own folder updates" on storage.objects;
create policy "delivery documents: own folder updates" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'delivery-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'delivery-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "delivery documents: own folder deletes" on storage.objects;
create policy "delivery documents: own folder deletes" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'delivery-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "delivery documents: own or admin reads" on storage.objects;
create policy "delivery documents: own or admin reads" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'delivery-documents'
    and ((storage.foldername(name))[1] = (select auth.uid())::text
         or public.is_admin())
  );
