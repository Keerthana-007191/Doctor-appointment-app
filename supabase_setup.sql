-- Run this in Supabase -> SQL Editor.
-- If you already created your tables, you can skip the CREATE TABLE parts
-- and just make sure the column names match what the app uses.

create table if not exists doctors (
  id bigint generated always as identity primary key,
  name text not null,
  specialization text not null,
  experience int not null default 0,
  fee int not null default 0
);

create table if not exists appointments (
  id bigint generated always as identity primary key,
  doctor_id bigint not null references doctors(id) on delete cascade,
  patient_name text not null,
  phone text not null,
  appointment_date date not null,
  time_slot text not null,
  created_at timestamptz default now(),
  unique (doctor_id, appointment_date, time_slot)  -- prevents double booking
);

-- Sample doctors (skip if you already inserted yours)
insert into doctors (name, specialization, experience, fee) values
  ('Dr. Anil Kumar', 'Cardiologist', 15, 800),
  ('Dr. Sneha Reddy', 'Dermatologist', 8, 600),
  ('Dr. Ravi Teja', 'Orthopedic', 12, 700),
  ('Dr. Priya Sharma', 'Pediatrician', 10, 500),
  ('Dr. Imran Khan', 'General Physician', 6, 300);

-- Row Level Security: allow the app (anon key) to read/write
alter table doctors enable row level security;
alter table appointments enable row level security;

create policy "read doctors" on doctors for select using (true);
create policy "read appointments" on appointments for select using (true);
create policy "book appointments" on appointments for insert with check (true);
create policy "cancel appointments" on appointments for delete using (true);
