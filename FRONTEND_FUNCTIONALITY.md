# OMR web app

The OMR app reads paper quizzes using a local scanner API and saves reviewed
results into the school's LevelUp project. The teacher signs in with the same
Supabase Auth account used in LevelUp.

## Teacher flow

1. Connect the school with its PIN. Then sign in and configure the local scanner.
2. Select an owned, fixed MCQ quiz. Assign it to a class section from the Ledger
   roster and select that assignment for the batch.
3. Pick a scanner template and save the question order and answer key for each
   booklet. For reordered options, enter the order in which the original options
   were printed. For example, `BACD` means printed option A represents the
   original option B.
4. Set how multi-answer questions are marked. The defaults are +3 for correct,
   −1 for wrong and 0 for skipped. For an optional section attempt limit, the
   first marked questions in printed order count and extras are flagged.
5. Print the question paper and use the official blank sheet for that scanner
   template. The app can open a bundled blank sheet when provided by the API,
   or a blank PDF you open locally.
6. Scan a PDF, JPEG or PNG. Select the answer-key page if the batch includes
   one. Review the assigned roster matches, booklet and marks. Review each
   included sheet. Then save the batch to LevelUp.

The app flags missing, out-of-section, short or duplicate roll numbers, an
unrecognized booklet code, sparse pages, and identifier or single-answer mark
conflicts. It compares roll numbers without leading zeroes. The selected
assignment supplies the academic year, class and section.

The scanner keeps image data on its own machine. The browser posts only
reviewed roll numbers, booklet codes and marked answers to LevelUp's
`import_omr_batch_v2` function. The database verifies the quiz owner, roster,
layout and grade. Replaying an identical batch returns its receipt. Existing
online or paper submissions for that quiz remain authoritative.
