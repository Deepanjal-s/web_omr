# Minimal Frontend Functionality

## Purpose and status

Provide a local desktop interface for preparing an OMR batch, running the backend, reviewing results, and exporting CSV files without requiring terminal commands.

Use the existing Tkinter application in `index.py` as the starting point. This document defines the minimal target scope; the current application also contains additional features. The processing contract is defined in [Backend Functionality](BACKEND_FUNCTIONALITY.md).

## Main screen

| Area | Minimum functionality |
| --- | --- |
| Test list | Create and select a test with a name, date, and template. |
| Input selection | Choose a folder of sheet images or a scanned PDF. |
| Output selection | Choose where the selected test's results will be stored. |
| Actions | Prepare input, run processing, review results, and export CSV. |
| Run status | Show preparation, running, completion, and failure states with a readable log. |
| Results | Show source filename, identifiers, question responses, scores when available, and review status. |

## User workflow

1. **Create or select a test.** Save its name, date, and selected template locally. Keep each test's input and output directories separate.
2. **Choose input.** Select a readable image folder or PDF. For a PDF, show the page count and convert pages to images in the test's working directory while preserving the original PDF.
3. **Choose a template and scoring setup.** List folders containing `template.json`. Copy the selected template and referenced assets into the working directory. Use its answer key when available; allow response extraction without scoring. Do not silently treat the first page as an answer key.
4. **Run processing.** Validate required selections, invoke the backend with the selected input and output directories, and show its status and logs.
5. **Review results.** Load the completed run's response CSV, display a summary, and highlight sheets requiring review. Allow selection of a row to view its source or annotated sheet alongside detected responses.
6. **Export.** Save the selected run's response CSV to a user-chosen location. Preserve identifier formatting and export only student response records, excluding answer-key rows and helper reports.

## Interaction requirements

- Disable Run until input, template, and output selections are valid.
- Keep the interface responsive during PDF conversion and OMR processing by performing long operations outside the UI thread.
- Prevent concurrent runs for the same test and disable conflicting actions while processing.
- Show a busy indicator; show numerical progress only when the backend supplies reliable counts.
- Distinguish a successful run, a completed run with review items, and a fatal failure.
- Display actionable messages for missing templates, invalid keys, unreadable PDFs, inaccessible output folders, and backend failures.
- Clear or label previous results when a new run begins so stale results cannot appear to belong to the new run.
- Preserve the previous completed run if a later run fails.
- Allow opening the output folder after completion and exporting again without reprocessing.

## Integration and local data

Launch the desktop application with:

```bash
python3 index.py
```

The equivalent backend operation is:

```bash
python3 main.py --inputDir ./inputs/exam1 --outputDir ./outputs/exam1
```

When invoking a subprocess, pass arguments as a list so paths containing spaces work correctly. Capture stdout, stderr, and the exit status; use the current run's output paths to locate results. Tkinter widget updates must occur on the UI thread.

Store test metadata locally using the existing SQLite database and folder preferences using the existing application configuration. Keep generated sheet images and results in the selected test's working directories.

## Scope

The minimal frontend includes local test selection, image/PDF preparation, template selection, batch execution, result review, and CSV export. Existing PIN login, Firestore synchronization, parent notifications, bubble-darkening tools, advanced analytics, and installer packaging are additional features outside this minimal scope.

## Acceptance criteria

- A user can complete the workflow without entering a terminal command.
- Both an image folder and a multipage PDF can be prepared for processing.
- The interface stays responsive during preparation and grading.
- Results displayed and exported belong to the selected test and completed run.
- Blank responses, multiple marks, and failed sheets are visible for review.
- Paths containing spaces work, and roll numbers retain leading zeros.
- A failed run displays a useful error and allows the user to correct the input and retry.
