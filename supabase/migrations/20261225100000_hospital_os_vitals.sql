-- ApneDoctors OS: the board carries each admission's latest vitals exactly as taken (HOS-13), so the nurse's round on
-- the phone shows the numbers beside their NEWS2, without opening (and so logging) every admission. Still only for
-- doctors, nurses, emergency and the admin.

create or replace function private.hos_admission_json(a public.hos_admissions, p_role text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', a.id, 'name', a.name, 'age', a.age, 'ward', a.ward_name, 'bed', a.bed_label, 'bed_id', a.bed_id,
    'doctor', a.doctor_name, 'dept', a.dept, 'payer', a.payer, 'expected_home', a.expected_home,
    'admitted_at', a.admitted_at, 'status', a.status, 'discharged_at', a.discharged_at,
    'reason', case when p_role in ('admin', 'doctor', 'nurse', 'er') then a.reason end,
    'blockers', (select coalesce(jsonb_agg(jsonb_build_object('blocker', b.blocker,
                   'owner', private.hos_blocker_owner(b.blocker), 'cleared_by', b.cleared_name,
                   'cleared_at', b.cleared_at) order by array_position(
                   array['summary', 'medicines', 'bill', 'insurance', 'transport'], b.blocker)), '[]'::jsonb)
                   from public.hos_blockers b where b.admission_id = a.id),
    'news2', case when p_role in ('admin', 'doctor', 'nurse', 'er') then
               (select jsonb_build_object('score', v.score, 'any_three', v.any_three,
                         'band', private.news2_band(v.score, v.any_three), 'at', v.taken_at, 'by', v.by_name,
                         'resp', v.resp, 'spo2', v.spo2, 'oxygen', v.oxygen, 'systolic', v.systolic,
                         'pulse', v.pulse, 'temp', v.temp, 'avpu', v.avpu)
                  from public.hos_vitals v where v.admission_id = a.id order by v.taken_at desc limit 1) end)
$$;
revoke all on function private.hos_admission_json(public.hos_admissions, text) from public, anon, authenticated;
