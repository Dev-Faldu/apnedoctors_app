-- The network's card carries a doctor's own id (deep 20, NET5). People in the network are found and messaged by their
-- account (user) id, but a referral, its times and booking name the doctor (public.doctors.id), so refer() from a card
-- found in NET1 needs both. Only the card changes: 'doctor_id' is added for doctors, null for partners.

create or replace function private.net_card(p_user uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case private.net_kind(p_user)
    when 'doctor' then (
      select jsonb_build_object(
               'id', p_user, 'doctor_id', d.id, 'kind', 'doctor', 'name', d.full_name, 'title', d.speciality,
               'council', d.council, 'registration_number', d.registration_number,
               'place', pl.name, 'city', pl.city, 'referrals', dp.doctor_id is not null)
        from public.doctors d
        left join public.doctor_practices dp on dp.doctor_id = d.id
        left join public.places pl on pl.id = dp.place_id
       where d.user_id = p_user)
    else (
      select jsonb_build_object(
               'id', p_user, 'doctor_id', null, 'kind', a.kind, 'name', private.pro_title(a.kind, a.details),
               'title', null, 'council', null, 'registration_number', a.details ->> 'registration_number',
               'place', null, 'city', a.details ->> 'city', 'referrals', false)
        from public.pro_applications a
       where a.user_id = p_user and a.kind = private.net_kind(p_user) and a.status = 'approved'
       limit 1)
  end
$$;
revoke all on function private.net_card(uuid) from public, anon, authenticated;
