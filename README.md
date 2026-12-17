# Web OMR for LevelUp

Review scanned paper quizzes and import their results into LevelUp.

## Setup

- Install Ledger migration `14_student_section_enrollments.sql` in the school's
  Supabase, then apply the SSO backend's LevelUp migrations 005 and 006. Use the
  authorized database migration process for that school. Migration 006 replaces
  legacy OMR import access with the quiz owner's teacher account.
- Run the scanner API from the OMR engine branch with the template catalog,
  per-field mark metadata, and blank-sheet endpoint. Configure its allowed
  origin, API URL and API token. Set `VITE_OMR_API_URL` if you need a different
  default scanner address.
- Run `npm ci` and `npm run dev` for local development. Run `npm run build`
  for the static web app, and `node --test test/paper.test.mjs` with Node 24 to
  check scoring previews.

See [the teacher workflow](FRONTEND_FUNCTIONALITY.md) for assignment, printing,
scan review and upload. OMR processing happens in this app. Results appear in
LevelUp's teacher reports and student history.
