-- Lets a signed-in doctor permanently delete their own account (Settings → Delete account).
-- Run once in the Supabase SQL editor. The app calls it with `rpc('delete_account')`.
--
-- The foreign keys to profiles / auth.users have no ON DELETE CASCADE, so rows are removed
-- child-first. `security definer` is needed to delete from auth.users; it only ever touches
-- rows of auth.uid(), and anon cannot call it.
-- If you add tables that reference profiles(id), delete their rows here too.

create or replace function public.delete_account()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'Not signed in' using errcode = '28000';
  end if;

  delete from public.patients         where doctor_id  = uid;
  delete from public.contact_messages where user_id    = uid;
  delete from public.subscriptions    where profile_id = uid;
  delete from public.profiles         where id         = uid;
  delete from auth.users              where id         = uid;
end;
$$;

revoke all on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
