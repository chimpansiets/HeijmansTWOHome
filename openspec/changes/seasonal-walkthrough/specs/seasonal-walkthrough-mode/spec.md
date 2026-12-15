# Spec Delta

## Purpose

Provides a focused, guided step-by-step weekend check-in experience for completing spring and autumn seasonal maintenance bundles with prominent safety warnings, quick note and cost capture, and resumable progress.

## ADDED Requirements

### Requirement: Guided step-by-step seasonal walkthrough flow
The application SHALL present a full-screen step-by-step walkthrough for either `Voorjaarsronde` or `Najaarsronde` containing all currently active tasks assigned to that season, ordered with DIY and urgent tasks first, and displaying a step counter, linear progress bar, task description, performer role, and any active dynamic interval explanation.

#### Scenario: Starting a spring walkthrough loads active spring tasks
- **GIVEN** the home profile has sedum roof and solar panels enabled and Quooker disabled
- **WHEN** the user starts `Voorjaarsronde`
- **THEN** the walkthrough displays `Stap 1 van N` for active spring tasks including sedum roof and solar panels, excludes Quooker tasks, and renders a linear progress indicator

#### Scenario: Warning tip is prominently highlighted before completion
- **GIVEN** the current walkthrough task has a safety or maintenance `warningTip` (such as not using a pressure washer on the heat pump outdoor unit or avoiding vinegar on terrace tiles)
- **WHEN** the step card renders
- **THEN** the `Let op` warning banner is prominently displayed above the quick-input and completion controls

### Requirement: One-tap completion with optional quick notes, cost, and dossier save
The application SHALL allow the homeowner to complete the current walkthrough task with one tap (`Afvinken & volgende`), optionally entering a brief note, cost in euros, performer override, and toggling `Vastleggen in Woningdossier` (defaulting to enabled when the task is warranty-required), immediately recording a standard maintenance log entry and advancing to the next step.

#### Scenario: Completing a walkthrough task logs history and advances
- **GIVEN** the user is on step 1 of a seasonal walkthrough
- **WHEN** the user enters cost `24,50`, note `Nieuwe WTW-filters geplaatst`, and taps `Afvinken & volgende`
- **THEN** a maintenance log entry with cost `24.50` and the note is persisted on that task, its next due date advances, and the walkthrough transitions to step 2

#### Scenario: Skipping a task defers it without recording completion
- **GIVEN** the user cannot complete the current task right now (for example, a specialist or weather-dependent exterior task)
- **WHEN** the user taps `Overslaan`
- **THEN** no maintenance log entry is recorded for that task, the task is marked as skipped in the session, and the walkthrough advances to the next task

### Requirement: Resumable walkthrough session and completion summary
The application SHALL persist in-progress walkthrough progress locally when the user exits mid-round so they can resume where they left off, and SHALL display a completion summary after the final step showing completed task count, skipped tasks (with an option to revisit them), total recorded cost, and the updated home condition score.

#### Scenario: Exiting mid-round preserves progress for later resume
- **GIVEN** the user has completed 3 of 7 tasks in `Najaarsronde`
- **WHEN** the user closes the walkthrough screen and reopens the application later
- **THEN** the `Najaarsronde` entry point shows `Hervat ronde (3/7)` and tapping it resumes directly at step 4

#### Scenario: Completing the final step displays the round summary
- **GIVEN** the user finishes or skips the last task in the walkthrough
- **WHEN** the walkthrough reaches completion
- **THEN** the application displays the summary screen with completed count, skipped task list (offering `Overgeslagen taken bekijken`), total euros logged during the round, updated condition score, and a `Klaar` action that clears the active session
