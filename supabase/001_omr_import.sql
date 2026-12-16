-- Apply to the QUIZ project after its regular/choice quiz schema.
-- This stores authorization and import receipts only. Local settings never enter SQL.
begin;
create table if not exists public.omr_staff_access (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('principal','admin','super_admin')),
  is_active boolean not null default true
);
alter table public.omr_staff_access enable row level security;
revoke all on public.omr_staff_access from anon, authenticated;

create or replace function public.omr_can_import() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists(select 1 from public.omr_staff_access where user_id=auth.uid() and is_active
    and role in ('principal','admin','super_admin'));
$$;
revoke all on function public.omr_can_import() from public;
grant execute on function public.omr_can_import() to authenticated;

-- Read permissions do not grant ordinary users staff access.
create policy "OMR staff quiz read" on public.quizzes for select to authenticated using (public.omr_can_import());
create policy "OMR staff link read" on public.quiz_questions for select to authenticated using (public.omr_can_import());
create policy "OMR staff bank read" on public.question_bank for select to authenticated using (public.omr_can_import());

create table public.omr_import_batches (
  id uuid primary key,
  user_id uuid not null references auth.users(id),
  quiz_id uuid not null references public.quizzes(id),
  payload jsonb not null,
  imported integer not null default 0,
  created_at timestamptz not null default now()
);
alter table public.omr_import_batches enable row level security;
revoke all on public.omr_import_batches from anon, authenticated;
create table public.omr_import_students (
  quiz_id uuid not null references public.quizzes(id),
  admission_number text not null,
  result_id uuid not null references public.student_results(id),
  primary key (quiz_id, admission_number)
);
alter table public.omr_import_students enable row level security;
revoke all on public.omr_import_students from anon, authenticated;

create or replace function public.import_omr_batch(p_batch uuid, p_quiz uuid, p_students jsonb)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  receipt public.omr_import_batches%rowtype;
  student jsonb; answer jsonb; question record;
  admission text; student_label text; result_uuid uuid;
  snapshot jsonb; score_value integer; n integer := 0; expected integer;
begin
  if not public.omr_can_import() then raise exception 'OMR staff permission required'; end if;
  -- Serialize retries, including requests arriving concurrently.
  perform pg_advisory_xact_lock(hashtextextended(p_batch::text, 0));
  select * into receipt from public.omr_import_batches where id=p_batch;
  if found then
    if receipt.user_id<>auth.uid() or receipt.quiz_id<>p_quiz or receipt.payload<>p_students then
      raise exception 'Batch ID already used with different content';
    end if;
    return jsonb_build_object('imported',receipt.imported,'replayed',true);
  end if;
  if not exists(select 1 from public.quizzes where id=p_quiz and choice_set_count is null) then
    raise exception 'Only existing regular quizzes are supported';
  end if;
  select count(*) into expected from public.quiz_questions where quiz_id=p_quiz;
  if expected=0 or exists(select 1 from public.quiz_questions l join public.question_bank q on q.id=l.question_bank_id
      where l.quiz_id=p_quiz and (upper(q.type)<>'MCQ' or upper(trim(q.correct_option)) not in ('A','B','C','D')))
    or expected<>(select count(distinct question_bank_id) from public.quiz_questions where quiz_id=p_quiz) then
    raise exception 'Quiz must contain unique MCQ questions with valid answer keys';
  end if;
  if jsonb_typeof(p_students) is distinct from 'array' then raise exception 'Students must be an array'; end if;
  if jsonb_array_length(p_students) not between 1 and 200 then raise exception 'Batch must contain 1–200 students'; end if;
  insert into public.omr_import_batches(id,user_id,quiz_id,payload) values(p_batch,auth.uid(),p_quiz,p_students);
  for student in select value from jsonb_array_elements(p_students) loop
    admission := trim(student->>'admission_number');
    if admission is null or admission='' then raise exception 'Missing student admission'; end if;
    -- Resolve against the project's chosen public.students table or compatible view.
    select name into student_label from public.students where admission_number=admission;
    if student_label is null then raise exception 'Unknown admission number: %',admission; end if;
    if exists(select 1 from public.student_results where quiz_id=p_quiz and admission_number=admission) then
      raise exception 'Student % already has a result for this quiz',admission;
    end if;
    if jsonb_typeof(student->'answers') is distinct from 'array' then raise exception 'Missing answers'; end if;
    if jsonb_array_length(student->'answers')<>expected or
       (select count(distinct a->>'question_bank_id') from jsonb_array_elements(student->'answers') a)<>expected then
      raise exception 'Answers must cover every linked question exactly once';
    end if;
    snapshot := '[]'::jsonb; score_value := 0;
    for answer in select value from jsonb_array_elements(student->'answers') loop
      if answer->>'student_answer' is null or answer->>'student_answer' not in ('','A','B','C','D') then
        raise exception 'Invalid MCQ option';
      end if;
      select q.* into question from public.question_bank q join public.quiz_questions l on l.question_bank_id=q.id
        where l.quiz_id=p_quiz and q.id=(answer->>'question_bank_id')::uuid;
      if not found then raise exception 'Question does not belong to selected quiz'; end if;
      if answer->>'student_answer'=upper(trim(question.correct_option)) then score_value:=score_value+1; end if;
      snapshot:=snapshot||jsonb_build_array(jsonb_build_object('quiz_id',p_quiz,'question_bank_id',question.id,
        'question_text',question.question_text,'student_answer',answer->>'student_answer',
        'question_type','MCQ','question_order',jsonb_array_length(snapshot)+1,'attachments','[]'::jsonb));
    end loop;
    insert into public.student_results(quiz_id,student_name,admission_number,score,total_questions,response_snapshot)
      values(p_quiz,student_label,admission,score_value,expected,snapshot) returning id into result_uuid;
    -- Unique receipt also prevents concurrent OMR batches importing the same student.
    insert into public.omr_import_students values(p_quiz,admission,result_uuid);
    insert into public.student_responses(quiz_id,student_result_id,student_name,question_text,question_bank_id,student_answer,question_type)
      select p_quiz,result_uuid,student_label,a->>'question_text',(a->>'question_bank_id')::uuid,a->>'student_answer','MCQ'
      from jsonb_array_elements(snapshot) a;
    n:=n+1;
  end loop;
  update public.omr_import_batches set imported=n where id=p_batch;
  return jsonb_build_object('imported',n,'replayed',false);
end;
$$;
revoke all on function public.import_omr_batch(uuid,uuid,jsonb) from public;
grant execute on function public.import_omr_batch(uuid,uuid,jsonb) to authenticated;
commit;
