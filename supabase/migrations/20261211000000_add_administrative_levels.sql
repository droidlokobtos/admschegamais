-- Add explicit administrative levels, independent from the Master role.
alter table public.profiles
  add column if not exists admin_level smallint not null default 1;

alter table public.profiles
  drop constraint if exists profiles_admin_level_check;

alter table public.profiles
  add constraint profiles_admin_level_check
  check (admin_level in (1, 2, 3));

-- Paçoca remains ADM Master and ADM Nível 3.
update public.profiles
set admin_level = 3
where id = '550e96d4-a39d-43d9-b35a-0c4774d4f1b3'
  and admin_level is distinct from 3;

-- Preserve the history of level changes in the existing audit table.
alter table public.admin_role_audit
  add column if not exists old_admin_level smallint;

alter table public.admin_role_audit
  add column if not exists new_admin_level smallint;

create or replace function public.audit_admin_role_changes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role is distinct from old.role
     or new.is_active is distinct from old.is_active
     or new.admin_level is distinct from old.admin_level then
    insert into public.admin_role_audit
      (actor_id, target_id, old_role, new_role, old_is_active, new_is_active,
       old_admin_level, new_admin_level)
    values
      (auth.uid(), old.id, old.role, new.role, old.is_active, new.is_active,
       old.admin_level, new.admin_level);
  end if;
  return new;
end;
$$;

drop trigger if exists audit_admin_role_changes on public.profiles;
create trigger audit_admin_role_changes
after update of role, is_active, admin_level on public.profiles
for each row
execute function public.audit_admin_role_changes();
