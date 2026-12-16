# Principal OMR web app

TypeScript + Vite static app, suitable for GitHub Pages. Python runs locally on the principal's computer; GitHub Pages serves only the frontend.

## API and web application

backend & frontend support local PDF processing, review, and approved imports into the existing Supabase quiz submission tables. Browser settings stay local. See the frontend guide for the one-time database migration, principal provisioning, and GitHub Pages deployment.

## Development

```bash
npm ci
npm run dev
# Production verification:
npm run build
npm run preview
```

## Supabase setup (administrator, once per quiz project)

The provided documents describe `student_results` plus `student_responses`, not a literal `STUDENT_QUIZ_SUBMISSION` table. This integration writes those existing regular-quiz tables, including response snapshots. It does not support choice-paper submissions.

1. Use the Supabase project containing the existing quizzes/question bank/submission schema, including `choice_set_count`, `admission_number`, and `response_snapshot`.
2. Resolve the roster model described in `STUDENT_QUIZ_SUBMISSION.md`: `public.students` must be a table or compatible view exposing unique `admission_number` and `name`. Printed student identifiers must match admission numbers exactly, including leading zeros. Unknown admissions are rejected.
3. Apply `supabase/001_omr_import.sql` once through an authorized migration process. It adds explicit OMR staff authorization, staff read policies, import receipts, and an atomic import RPC. Existing schema policies are not replaced. Review the existing broad public submission policies separately; this migration does not harden unrelated write paths.
4. Create/invite the principal's Supabase Auth email/password account in this quiz project. Email confirmation requirements still apply.
5. Provision that account through SQL Editor, using the real email:

```sql
insert into public.omr_staff_access(user_id, role, is_active)
select id, 'principal', true from auth.users
where lower(email) = lower('principal@example.com')
on conflict (user_id) do update set role=excluded.role, is_active=true;
```

Check this affects exactly the intended account. To revoke OMR access, set its `is_active` to false. Users cannot assign their own OMR role.

The referenced Ledger login uses Supabase Auth plus Ledger `app_access`. It does not automatically grant access in the quiz project. This app uses the same email/password login pattern and a dedicated `omr_staff_access` grant in the quiz project. If Ledger and quiz use different projects, provision the principal in the quiz project too. No connection PIN service or cross-project SSO was assumed.

The import RPC checks staff authorization, quiz membership, supported options, roster identities, and duplicate submissions. It calculates scores on the server and writes results/responses in one transaction. Retrying an identical batch ID and payload returns its prior receipt; a changed payload under that ID is rejected. Different OMR batches for the same quiz/admission conflict, and any error rolls back the whole batch. Existing regular results are also checked. The legacy public quiz submission path has no shared uniqueness constraint, so concurrent imports through that unrelated path remain a schema limitation.

## Principal workflow

1. Start the local API as described in `../backend_api/README.md`.
2. Enter the quiz project's HTTPS URL and public anon/publishable key, local API URL/token, template name, DPI, and admission field (default `Roll_no`). Save once per browser/origin. These values live only in `localStorage`, not Supabase. Use a trusted browser profile; the local API token is accessible to scripts running on this origin. Never enter a service-role/secret key.
3. Test the API, sign in, and select an existing regular MCQ quiz.
4. Map each question to its printed OMR field (`q1`, `q2`, ...). The source schema has no stable junction order, so the app never guesses this mapping. Check printed A–D option positions as well; randomized online option order cannot be inferred from a scan. This mapping is per batch, not saved to Supabase as settings.
5. Upload the scanned PDF and process locally. Select each sheet to inspect the marked image. Correct admissions/answers, exclude failed or unwanted pages, and mark every included page reviewed. Blank options are permitted; multiple marks must be corrected or excluded.
6. Check the final approval box and upload. Supabase receives student admission, quiz ID, question IDs, chosen options, server score, snapshots, and import receipts. It does not receive the PDF, images, API token, template path, or local settings.
7. Delete the local batch when finished. The browser does not persist scanned responses; keep the tab open through upload/retry.

## GitHub Pages

In [repository Settings → Pages](https://github.com/Pragament/web_omr/settings/pages), set **Source** to **GitHub Actions**. The **OMR web app Pages** workflow (`.github/workflows/omr-pages.yml`) deploys on pushes to `main` and can also be run manually from the Actions tab. It installs dependencies and builds from the repository root, then publishes `dist` with a relative asset base so repository subpaths work. No Supabase keys are embedded in the build.

After a successful deployment, the app is available at https://pragament.github.io/web_omr/.

The browser may request local-network access when the HTTPS Pages app connects to loopback. See the API README for CORS and HTTPS alternatives. Running a public website does not start Python automatically.

References: [Vite static deployment](https://vite.dev/guide/static-deploy.html), [Supabase password login](https://supabase.com/docs/reference/javascript/auth-signinwithpassword), [FastAPI CORS](https://fastapi.tiangolo.com/tutorial/cors/).
