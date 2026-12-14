-- =============================================================================
-- HTH 2027 - content rules update for an EXISTING database
-- =============================================================================
-- Run this once against the live Supabase database (SQL editor or psql) when
-- the deployed content still has the old rules:
--
--   1. Section 1 answers are auto-checked instead of waiting for an organizer.
--   2. Every question has unlimited attempts.
--   3. Seeded titles/prompts/stories no longer contain their own answers.
--
-- Safe to re-run:
--   * rule updates are idempotent;
--   * text updates only apply while the row still holds the old seed text, so
--     puzzles rewritten in the admin editor are never overwritten.
--
-- Section 1 flips to auto only where an accepted answer already exists: an
-- auto-checked question without aliases can never be solved. The DO block at
-- the end lists any question left behind so the operator can add aliases in
-- the content editor and re-run.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1. Section 1: update the intro and auto-check answers
-- -----------------------------------------------------------------------------
update public.sections
set intro_md = 'Three riddles point to a time, a place and an object. Submit each answer - correct answers are checked instantly.'
where slug = 'time-place-object'
  and intro_md ilike '%organizer%';

update public.questions q
set check_mode = 'auto'
from public.sections s
where q.section_id = s.id
  and s.slug = 'time-place-object'
  and q.is_active
  and q.check_mode = 'admin'
  and (
    not q.requires_answer
    or exists (select 1 from public.accepted_answers a where a.question_id = q.id)
  );

-- -----------------------------------------------------------------------------
-- 2. Attempt limits: unlimited for every question
--    (set a finite max_attempts on a specific question in the editor if wanted)
-- -----------------------------------------------------------------------------
update public.questions
set max_attempts = null
where max_attempts is not null;

-- -----------------------------------------------------------------------------
-- 3. Remove literal answer spoilers from the seeded content
-- -----------------------------------------------------------------------------
-- Question titles (old seed text -> neutral title).
update public.questions q
set title = v.new_title
from (values
  ('b2000000-0000-4000-8000-000000000002'::uuid, 'Hop 2: The Spectrum', 'Hop 2: Splitting the Light'),
  ('b2000000-0000-4000-8000-000000000004'::uuid, 'Hop 4: The Zenith', 'Hop 4: Overhead'),
  ('b3000000-0000-4000-8000-000000000001'::uuid, 'The Hunter', 'Constellation 1'),
  ('b3000000-0000-4000-8000-000000000002'::uuid, 'The Queen', 'Constellation 2'),
  ('b3000000-0000-4000-8000-000000000003'::uuid, 'The Swan', 'Constellation 3'),
  ('b3010000-0000-4000-8000-000000000001'::uuid, 'Stop 1: Betelgeuse', 'Stop 1'),
  ('b3010000-0000-4000-8000-000000000002'::uuid, 'Stop 2: Rigel', 'Stop 2'),
  ('b3010000-0000-4000-8000-000000000003'::uuid, 'Stop 3: Bellatrix', 'Stop 3'),
  ('b3010000-0000-4000-8000-000000000004'::uuid, 'Stop 4: Saiph', 'Stop 4'),
  ('b3010000-0000-4000-8000-000000000005'::uuid, 'Stop 5: Alnilam', 'Stop 5'),
  ('b3020000-0000-4000-8000-000000000001'::uuid, 'Stop 1: Schedar', 'Stop 1'),
  ('b3020000-0000-4000-8000-000000000002'::uuid, 'Stop 2: Caph', 'Stop 2'),
  ('b3020000-0000-4000-8000-000000000003'::uuid, 'Stop 3: Ruchbah', 'Stop 3'),
  ('b3020000-0000-4000-8000-000000000004'::uuid, 'Stop 4: Segin', 'Stop 4'),
  ('b3020000-0000-4000-8000-000000000005'::uuid, 'Stop 5: Navi', 'Stop 5'),
  ('b3030000-0000-4000-8000-000000000001'::uuid, 'Stop 1: Deneb', 'Stop 1'),
  ('b3030000-0000-4000-8000-000000000002'::uuid, 'Stop 2: Sadr', 'Stop 2'),
  ('b3030000-0000-4000-8000-000000000003'::uuid, 'Stop 3: Gienah', 'Stop 3'),
  ('b3030000-0000-4000-8000-000000000004'::uuid, 'Stop 4: Albireo', 'Stop 4'),
  ('b3030000-0000-4000-8000-000000000005'::uuid, 'Stop 5: Delta Cygni', 'Stop 5')
) as v(id, old_title, new_title)
where q.id = v.id and q.title = v.old_title;

-- Question prompts.
update public.questions q
set prompt_md = v.new_prompt
from (values
  ('b3000000-0000-4000-8000-000000000003'::uuid,
   'Five stops trace a swan flying down the Milky Way. Name it.',
   'Five stops trace a bird flying down the Milky Way. Name it.'),
  ('b3030000-0000-4000-8000-000000000001'::uuid,
   'The tail of the swan, above the Dorms.',
   'The tail star, above the Dorms.'),
  ('b3030000-0000-4000-8000-000000000002'::uuid,
   'The breast of the swan, by the Dining Hall.',
   'The breast star, by the Dining Hall.')
) as v(id, old_prompt, new_prompt)
where q.id = v.id and q.prompt_md = v.old_prompt;

-- Story page titles.
update public.story_pages p
set title = v.new_title
from (values
  ('c3000000-0000-4000-8000-000000000001'::uuid, 'A Hunter in the Sky', 'The First Shape'),
  ('c3000000-0000-4000-8000-000000000002'::uuid, 'A Queen in the Sky', 'The Second Shape'),
  ('c3000000-0000-4000-8000-000000000003'::uuid, 'A Swan in the Sky', 'The Third Shape')
) as v(id, old_title, new_title)
where p.id = v.id and p.title = v.old_title;

-- Story page bodies.
update public.story_pages
set body_md = 'A long neck, wide wings, and a tail star that is really two stars. Trace the stops and name the shape.'
where id = 'c3000000-0000-4000-8000-000000000003'
  and body_md = 'A long neck, wide wings, and a tail star that is really two stars. Trace the stops to find the swan.';

-- -----------------------------------------------------------------------------
-- 4. Report leftovers (read-only; does not block the commit)
-- -----------------------------------------------------------------------------
do $$
declare
  v_missing integer;
begin
  select count(*) into v_missing
  from public.questions q
  join public.sections s on s.id = q.section_id
  where s.slug = 'time-place-object'
    and q.is_active
    and q.requires_answer
    and q.check_mode = 'admin';

  if v_missing > 0 then
    raise notice 'Section 1: % active question(s) are still admin-checked (no accepted answer yet). Add aliases in the content editor, then re-run this file.', v_missing;
  end if;
end $$;

-- Any remaining literal spoiler: a title or prompt containing one of its own
-- accepted answers. Fix these in the content editor.
select q.id, q.title, a.answer, 'title' as leaked_in
from public.questions q
join public.accepted_answers a on a.question_id = q.id
where length(btrim(a.answer)) >= 4
  and position(lower(btrim(a.answer)) in lower(q.title)) > 0
union all
select q.id, q.title, a.answer, 'prompt'
from public.questions q
join public.accepted_answers a on a.question_id = q.id
where length(btrim(a.answer)) >= 4
  and position(lower(btrim(a.answer)) in lower(q.prompt_md)) > 0
union all
select p.question_id, p.title, a.answer, 'story'
from public.story_pages p
join public.accepted_answers a on a.question_id = p.question_id
where length(btrim(a.answer)) >= 4
  and (
    position(lower(btrim(a.answer)) in lower(p.title)) > 0
    or position(lower(btrim(a.answer)) in lower(p.body_md)) > 0
  )
order by 4, 2;

commit;
