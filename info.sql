
drop table if exists notifications cascade;
drop table if exists grades cascade;
drop table if exists enrollments cascade;
drop table if exists courses cascade;
drop table if exists students cascade;

create table students (
  id serial primary key,
  name varchar(100),
  birth_date date
);

create table courses (
  id serial primary key,
  name varchar(100)
);

create table enrollments (
  id serial primary key,
  student_id int references students(id),
  course_id int references courses(id)
);

create table grades (
  id serial primary key,
  student_id int references students(id),
  course_id int references courses(id),
  grade numeric
);

create table notifications (
  id serial primary key,
  student_id int,
  message text,
  created_at timestamp default now()
);

insert into students(name, birth_date) values
  ('Ali Karimov', '2000-05-15'),
  ('Vali Rahimov', '2001-03-20'),
  ('Doniyor Solayev', '2009-11-29');

insert into courses(name) values
  ('Matematika'),
  ('English');

create or replace function get_student_age(p_student_id int)
returns table(name varchar, age int) as $$
begin
  return query
  select s.name, date_part('year', age(s.birth_date))::int
  from students s
  where s.id = p_student_id;
end;
$$ language plpgsql;

select * from get_student_age(1);

create or replace procedure enroll_students(
  p_course_id int,
  p_student_ids int[]
)
language plpgsql as $$
declare
  v_student_id int;
begin
  foreach v_student_id in array p_student_ids
  loop
    insert into enrollments(student_id, course_id)
    values (v_student_id, p_course_id);
  end loop;
end;
$$;

call enroll_students(1, array[1, 2, 3]);

create or replace function notify_grade_decrease()
returns trigger as $$
begin
  if new.grade < old.grade then
    insert into notifications(student_id, message)
    values (new.student_id, 'Sizning baho pastlashdi');
  end if;
  return new;
end;
$$ language plpgsql;

drop trigger if exists grade_decrease_trigger on grades;

create trigger grade_decrease_trigger
after update on grades
for each row
execute function notify_grade_decrease();

create or replace function get_avg_grade(p_student_id int)
returns table(course_name varchar, avg_grade numeric) as $$
begin
  return query
  select c.name, round(avg(g.grade), 2)
  from grades g
  join courses c on c.id = g.course_id
  where g.student_id = p_student_id
  group by c.name;
end;
$$ language plpgsql;

insert into grades(student_id, course_id, grade) values
  (1, 1, 85),
  (2, 1, 92),
  (3, 1, 78);

select * from get_avg_grade(1);

create or replace function check_duplicate_enrollment()
returns trigger as $$
begin
  if exists (
    select 1 from enrollments
    where student_id = new.student_id
      and course_id = new.course_id
  ) then
    raise exception 'Talaba bu kursga allaqachon royxatdan otgan!';
  end if;
  return new;
end;
$$ language plpgsql;

drop trigger if exists prevent_duplicate_enrollment on enrollments;

create trigger prevent_duplicate_enrollment
before insert on enrollments
for each row
execute function check_duplicate_enrollment();


-- 2-vazifa
alter table enrollments add column if not exists enrolled_at timestamp default now();

create or replace function get_best_student(p_course_id int)
returns table(student_name varchar, grade numeric, enrolled_at timestamp) as $$
begin
  return query
  select
    s.name::varchar,
    g.grade,
    e.enrolled_at
  from grades g
  join students s on s.id = g.student_id
  join enrollments e on e.student_id = g.student_id
                    and e.course_id = g.course_id
  where g.course_id = p_course_id
  order by g.grade desc
  limit 1;
end;
$$ language plpgsql;

select * from get_best_student(1);

create or replace procedure count_enrolled_students(p_course_id int)
language plpgsql as $$
declare
  v_count int;
begin
  select count(*) into v_count
  from enrollments
  where course_id = p_course_id;

  raise notice 'Kursga royxatdan otgan talabalar soni: %', v_count;
end;
$$;

call count_enrolled_students(1);

create or replace function notify_new_enrollment()
returns trigger as $$
begin
  insert into notifications(student_id, message)
  values (
    new.student_id,
    'Sizning royxatdan otishingiz muvaffaqiyatli amalga oshdi'
  );
  return new;
end;
$$ language plpgsql;

drop trigger if exists enrollment_notification_trigger on enrollments;

create trigger enrollment_notification_trigger
after insert on enrollments
for each row
execute function notify_new_enrollment();

insert into enrollments(student_id, course_id) values (1, 2);

select * from notifications;