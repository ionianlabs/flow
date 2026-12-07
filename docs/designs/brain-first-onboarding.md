# Brain-first onboarding

Status: approved 2026-12-07
Slug: brain-first-onboarding
Date: 2026-12-07

## Problem
Ionian Flow is a macOS menu bar app for dictation and meeting transcripts. It runs fully on the Mac. Ionian Brain is a sibling product: a folder of markdown notes (one file per project, logs, knowledge, an inbox) that AI agents and the owner share.

Flow uses a brain in two ways. Vocabulary in: Flow scans the notes for names and terms so it spells them right. Aware out: Flow reads finished meeting transcripts and writes proposed to-dos, decisions and facts as a file in the brain's inbox. Aware works only with an Ionian Brain.

The first-run guide has no brain default and never says that Aware needs a brain. Step 4 of 6, "Your words" (`VaultStep` in `app/Sources/IonianFlow/UI/OnboardingWindow.swift`), says "Connect an Obsidian vault". It lists vaults from Obsidian's `obsidian.json` (`VaultSweeper.knownVaults()`) and offers "Choose a folder". A brain that Obsidian does not know is not listed, even at the default path `~/Ionian/brain`, which the app can already find (`BrainLocator.find`). A user with a brain browses to it by hand. A user who connects a plain vault never learns that Aware has nothing to read. The requirement is: connect your Ionian Brain by default, other folders as the exception.

## Existing system
- The guide is a fixed-size window with 6 steps. It opens on first launch and again from the main window.
- Its footer holds "<step> / <count> · <name>", a "Back" link and one primary button. The code builds the text from the private array `steps` in `OnboardingView`.
- A step shows a headline, a lead sentence, and a list of rows separated by hairlines.
- The selected row has a bold name and a 2 pt rule at its left. A text link sits under the rows. One status line sits below.
- `connectVault` stores the folder as `Settings.vault`, cancels a running scan and starts a new one in the background.
- The scan reads the markdown files for names and terms and takes up to a few minutes. It never writes to the folder.
- The scan skips hidden folders, symlinks and the folder names in `SweepRules.skipDirs`: templates, _templates, _archive, attachments, node_modules.
- A brain is for agents: they read it at the start of work and write results back at the end.
- `BrainLocator` finds the brain for Aware in this order: the Aware folder, the connected folder, `$BRAIN_DIR`, `$IONIAN_HOME/brain`, `~/Ionian/brain`.
- The Aware page is a settings page. The user switches Aware on there and can choose a brain folder, stored as `Settings.awareBrainFolder`. It shows the link `AwareApp.getBrainTitle` ("Get Ionian Brain ↗") to `AwareApp.getBrainURL` (https://github.com/ionianlabs/brain), both in `app/Sources/IonianFlow/Aware/AwareApp.swift`.
- Obsidian is a third-party markdown notes app. Its folders are called vaults.
- The Shortcut step shows a mono "Recommended" label beside the recommended key.
- `--render <surface> <file>` is a developer option. It draws a surface to an image without showing a window.

## Out of scope
- Creating or installing a brain. Flow never creates one.
- Changes to Aware, to the scan itself, or to `BrainLines.isBrain`.
- Several brains. Flow offers one.
- Moving the transcripts folder into the brain.
- Telemetry.
- The other five guide steps.
- Migrating existing vault users to a found brain. No migration or startup code is added.
- An Aware switch inside the guide.
- The Vocabulary page and its folder picker. The guide is where the default is set.

## Terms
- **brain**: a folder for which `BrainLines.isBrain` is true: it holds `AGENTS.md` and the folders `inbox/` and `projects/`.
- **found brain**: the first folder in `BrainLocator.candidates` order that is a brain, computed with no Aware folder and no connected folder. The order is `$BRAIN_DIR`, `$IONIAN_HOME/brain`, `~/Ionian/brain`.
- **connected folder**: the folder in `Settings.vault`. Flow scans it for vocabulary.
- **Aware folder**: the brain folder chosen on the Aware page, stored as `Settings.awareBrainFolder`.
- **step**: the fourth guide step, named "Your brain" (was "Your words").
- **row**: one selectable line in the step's list. Clicking or picking a row only selects it. A row cannot be deselected. Its title is the folder's name (last path component). Its detail is the path with the home folder shortened to `~`.
- **effective selection**: the user's selection, else the connected folder, else the found brain, else none.
- **next step**: the step change that the primary button makes today in `OnboardingWindow.swift`. It skips the Models step when all models are installed.

## Features

### F1. Brain first, other folders second (P1)
Why: A user with a brain browses to it today, and an Obsidian-only user needs the old path. One preselected row removes the first work and keeps the second.

Story: As a user, I want the guide to offer my Ionian Brain first and other folders on request, so that one press connects the right folder.

Scenarios:
- F1.1 Given a brain at `~/Ionian/brain` and nothing connected, when the step opens, then one row reads "brain", shows `~/Ionian/brain`, carries "Recommended", and is selected.
- F1.2 Given F1.1, when the step opens, then the lead is the found brain lead, the primary button reads "Connect", a "Skip" link and "Use another folder ›" show, and `Settings.vault` is unchanged.
- F1.3 Given F1.1, when the user presses "Connect", then `connectVault` runs once with `~/Ionian/brain`, the scan starts, and the guide goes to the next step.
- F1.4 Given F1.1, when the user presses the "Skip" link, then nothing is connected, no scan starts, and the guide goes to the next step.
- F1.5 Given F1.1, when the user closes the window at the step, then nothing is connected and `Settings.onboarded` is true, as today.
- F1.6 Given F1.1, when the step opens and before any press, then the step has read 0 notes. It only checks that the folder, `AGENTS.md`, `inbox/` and `projects/` exist.
- F1.7 Given F1.1, when the step opens, then the line "Aware can propose to-dos from your meetings. You switch it on later, on its own page." shows. Connecting does not change the Aware setting.
- F1.8 Given the Aware folder is `~/Work/team-brain` and the user connects `~/Ionian/brain` here, when Aware looks for its brain, then `BrainLocator.find` still returns `~/Work/team-brain`.
- F1.9 Given Obsidian also lists `~/Ionian/brain` and "Notes", when the step expands, then `~/Ionian/brain` appears once, as the brain row. Flow compares paths after `resolvingSymlinksInPath`.
- F1.10 Given F1.1 and Obsidian vaults "Notes" and "Journal", when the user presses "Use another folder ›", then rows "Notes" and "Journal" and "Choose a folder ›" show under the brain row, and "Use another folder ›" is hidden.
- F1.11 Given F1.10, when the user selects "Notes" and presses "Connect", then `connectVault` runs once with `Notes` and the guide goes to the next step.
- F1.12 Given F2 is not shipped, no brain is found, and vaults "Notes" and "Journal", when the step opens, then the list is expanded, nothing is selected, the lead is the general lead, the primary button reads "Skip", and no "Skip" link shows. F2.1 replaces this scenario once F2 ships.
- F1.13 Given F1.10, when the user presses "Choose a folder ›" and picks `~/Notes/work`, a brain, then a row "work" appears selected without "Recommended" and `connectVault` has not run.
- F1.14 Given F1.10, when the user picks `~/Notes/ideas`, not a brain, then a row "ideas" appears selected, the line "Words are learned from this folder. Aware needs an Ionian Brain." shows, and the primary button reads "Connect".
- F1.15 Given F1.10, when the user cancels the picker, then nothing changes.
- F1.16 Given the selected folder is unreadable, when the user presses "Connect", then nothing is connected, `connectVault` has not run, the guide stays, and the step reads "Ionian Flow cannot read this folder." The selection is kept.
- F1.17 Given `Settings.vault` is `~/Notes/Journal` (not a brain) and a found brain, when the guide reopens at the step, then "Journal" is selected, the brain row is first and not selected, the list is expanded, the primary button reads "Continue", and no "Skip" link shows.
- F1.18 Given F1.17, when the step opens, then the general lead, the line "Connected to Journal. The first scan runs in the background and can take a few minutes." and the line from F1.14 show.
- F1.19 Given F1.17, when the user presses "Continue", then `connectVault` is not called and `Settings.vault` is unchanged.
- F1.20 Given F1.17, when the user selects the brain row, then the primary button reads "Connect" and a "Skip" link shows. Pressing "Connect" replaces the connected folder with the brain and starts a scan. Old words stay in the vocabulary until the user removes them, as today.
- F1.21 Given F1.20 before "Connect", when the user presses "Skip", then `Settings.vault` stays `~/Notes/Journal` and the guide goes to the next step.
- F1.22 Given `Settings.vault` is the found brain, when the guide reopens, then the brain row is selected, the lines show "Connected to brain. The first scan runs in the background and can take a few minutes." and the F1.7 line, and the button reads "Continue".
- F1.23 Given `Settings.vault` is `~/Notes/old`, which is no vault and no brain, and no brain is found, when the step opens, then a row "old" shows selected with the Obsidian rows, and the primary button reads "Continue".
- F1.24 Given the guide is at the step, when the footer shows, then it reads "4 / 6 · Your brain".

Testability: unit. Tested on its own in `swift test --package-path app` by building the model with stub inputs and counting calls to the note-reading seam; shows rows, lines, titles and a read count of 0 (F1.6). F1.3, F1.4, F1.11, F1.16, F1.19 to F1.21 call the action function with fake closures and an unreadable stub; they show its calls and the notice. F1.8 calls `BrainLocator.find`. F1.5 is manual: close the window and read `Settings.onboarded`.

### F2. No brain: explanation and links (P2)
Why: Most new users have no brain yet. The step must say what a brain is and where to get one.

Story: As a user without a brain, I want a short explanation and a way to get one, so that I know what I can connect.

Scenarios:
- F2.1 Given no brain is found and nothing is connected, when the step opens, then the lead is the no-brain lead, the list is collapsed with no rows, and the links "Choose your brain ›", "Get Ionian Brain ↗" and "Use another folder ›" show in that order.
- F2.2 Given F2.1, when the step opens, then the primary button reads "Skip" and no "Skip" link shows.
- F2.3 Given F2.1, when the link "Get Ionian Brain ↗" is built, then its title is `AwareApp.getBrainTitle` and its URL is `AwareApp.getBrainURL`.
- F2.4 Given F2.1, when the user presses "Choose your brain ›" and picks `~/Notes/work`, a brain, then a row "work" appears selected without "Recommended", the primary button reads "Connect", and `connectVault` has not run.
- F2.5 Given F2.4, when the user presses "Connect", then `connectVault` runs once with `~/Notes/work` and the guide goes to the next step.
- F2.6 Given F2.1, when the user presses "Choose your brain ›" and cancels the picker, then nothing changes.
- F2.7 Given F2.1 and an Obsidian vault "Work" that is a brain, when the user presses "Use another folder ›", then the row "Work" shows and "Choose your brain ›" and "Get Ionian Brain ↗" are hidden.

Testability: unit. Tested on its own in `swift test --package-path app` by building the model with no found brain and calling the action function with fake closures; shows the lead, links, rows, titles and the `AwareApp` link constants. Opening the link in the browser is the only manual part. Render `onboarding-3-nobrain` shows the state.

### F3. Notice for a pick that is not a brain (P3)
Why: A pick that is not a brain must not pass for one, or Aware silently has nothing to read.

Story: As a user, I want a clear notice when my pick is not a brain, so that I do not expect Aware to work from it.

Scenarios:
- F3.1 Given F2.1, when the user presses "Choose your brain ›" and picks `~/Notes/ideas`, not a brain, then the selection from before the pick is kept. The step reads "This folder does not look like an Ionian Brain." with the buttons "Use as notes folder" and "Pick again".
- F3.2 Given F3.1, when the user presses "Use as notes folder", then a row "ideas" appears selected, the F1.14 line shows, the primary button reads "Connect", and `connectVault` has not run.
- F3.3 Given F3.1, when the user presses "Pick again", then the picker opens and the earlier pick is dropped.
- F3.4 Given F3.2, when the user presses "Connect", then `connectVault` runs once with `~/Notes/ideas` and the guide goes to the next step.

The not-a-brain notice exists only for "Choose your brain ›". "Choose a folder ›" accepts a non-brain at once (F1.14).

Testability: unit. Tested on its own in `swift test --package-path app` by feeding the model a pending pick; shows the notice, its buttons and the primary title. F3.4 calls the action function with fake closures.

## Success criteria
- SC1 With a brain at the default path, at most 1 press on the step connects it.
- SC2 The step reads 0 notes before the user presses "Connect".
- SC3 Leaving the step without connecting takes 1 press in every state.
- SC4 Every render surface has an offscreen image in light and dark: 9 surfaces, 18 images.
- SC5 All existing tests stay green.
- SC6 Manual step: open the 18 images of SC4. No text is clipped or overlaps.
- SC7 After the user connects a brain here, Aware stays off until the user turns it on.

## Interfaces and data
- `BrainStepModel` (new), a pure value type in `app/Sources/IonianFlow/UI/`. `BrainStepModel.make(_ input: BrainStepInput) -> BrainStepModel`.
- `BrainStepInput` (new): `home: URL`, `foundBrain: URL?`, `knownVaults: [VaultSweeper.Vault]`, `connected: URL?`, `selected: URL?` (the user's selection), `picked: URL?` (an accepted pick, shown as a row), `pendingPick: URL?` (a non-brain from "Choose your brain ›" that awaits the user's choice), `unreadable: Bool` (the last "Connect" check failed), `expanded: Bool` (the user pressed "Use another folder ›"), `isBrain: (URL) -> Bool`. The model reads no file itself.
- Output: `rows: [Row]` (`url`, `title`, `detail`, `badge: String?`, `selected`), `lead`, `lines: [String]`, `links: [String]`, `primaryTitle`, `primaryAction: PrimaryAction` (new: `.connect(URL)` or `.next`), `showsSkip`, `notice: Notice?`.
- `BrainStepModel.perform(_ action: PrimaryAction, isReadable: (URL) -> Bool, connectVault: (URL) -> Void, goNext: () -> Void) -> Bool` (new). `.connect(url)` checks once that `url` is readable. If so, it calls `connectVault(url)`, then `goNext()`, and returns true. If not, it calls neither and returns false, and the caller sets `unreadable`. `.next` calls `goNext()` and returns true. The footer button in `OnboardingView` calls it. The "Skip" link calls `goNext()` only.
- Rows: the found brain first, then any connected or picked folder that no other row shows, then the Obsidian vaults. A connected folder always has a row. Vault rows show only when the list is expanded. Paths compare after `resolvingSymlinksInPath`.
- The list counts as expanded when `expanded` is true, or when the effective selection is neither the found brain nor none, or no brain is found. With F2 shipped, the no-brain state is collapsed and shows the three links of F2.1, so the third clause is dropped. F1 alone shows the expanded list.
- When the list is expanded, "Use another folder ›" is hidden and "Choose a folder ›" shows. Otherwise "Use another folder ›" shows.
- With F2, "Choose your brain ›" and "Get Ionian Brain ↗" show exactly when no row is a brain.
- Primary title: "Connect" when the effective selection exists and differs from the connected folder, with `primaryAction` `.connect`. "Continue" when it equals the connected folder. "Skip" when it is none. `Continue` and `Skip` give `.next`. `showsSkip` is true only when the title is "Connect".
- Only `perform` calls `connectVault`. Picking, clicking and "Use as notes folder" never call it.
- Notices (the not-a-brain and unreadable notices): a notice takes the place of the status line. It clears on the next selection, pick or "Back".
- Leads (three):
  - The found brain lead, when nothing is connected and a brain is found: "Your Ionian Brain was found. Ionian Flow learns the names and terms in your notes. The notes are only read. Nothing leaves your Mac."
  - The no-brain lead, when nothing is connected and nothing is selected, with F2: "Optional. An Ionian Brain is a folder of notes that you and your AI agents share. Connect yours and Ionian Flow learns your words. The notes are only read. Nothing leaves your Mac."
  - The general lead, in every other state, and in F1 alone with no brain: "Optional. Ionian Flow learns the names and terms in your notes. The notes are only read. Nothing leaves your Mac."
- Lines: the connected line "Connected to <name>. The first scan runs in the background and can take a few minutes." when the effective selection is the connected folder, with `<name>` the folder name. The Aware line (F1.7) when the effective selection is a brain. The plain line (F1.14) when it is a folder that is not a brain. After "Connect" the guide moves on, so the user sees the connected line after "Back" or on reopen.
- Headline, all states: "Teach it your words." A picked brain row has the brain row mark without "Recommended". The "Recommended" label reuses the mono label style of the Shortcut step.
- Rename "Your words" to "Your brain" in `steps` only. The Welcome step's summary line "Your words" / "Teach it names and terms once." describes the product and stays.
- Render surfaces for `--render`, each selecting its state by its id alone: `onboarding-3` (found brain), `onboarding-3-nobrain`, `onboarding-3-expanded`, `onboarding-3-picked`, `onboarding-3-notbrain`, `onboarding-3-plain`, `onboarding-3-connected-plain`, `onboarding-3-connected-brain`, `onboarding-3-unreadable`.
- Tests: `swift test --package-path app`, in `app/Tests/IonianFlowTests/BrainStepModelTests.swift` (new).
- Existing and unchanged: `Settings.vault`, `Settings.awareBrainFolder`, `Settings.onboarded`, `BrainLines.isBrain`, `VaultSweeper.knownVaults()`, `connectVault`, `pickVaultFolder`, `SweepRules.skipDirs`, `BrainLocator.find(chosen:vault:environment:home:testDir:)` (called with no chosen folder and no vault), `AwareApp.getBrainTitle`, `AwareApp.getBrainURL`.

## Decisions
- The step becomes "Your brain" at the same position, with 6 steps. Rejected: an extra step, because it lengthens the guide for one choice.
- The brain row is first, marked "Recommended", and preselected only when nothing is connected. Rejected: connecting at first launch, because it reads notes without consent.
- Picking or clicking only selects a folder, and `connectVault` runs only through the primary button "Connect". Rejected: connect on pick, as today, because one step then has two behaviours.
- Other folders sit behind one "Use another folder ›" link that expands in place. Rejected: one flat list, because the brain is then one among equals; removing other folders, because Obsidian-only users lose vocabulary.
- With no brain, F2 explains a brain in one sentence and reuses `AwareApp.getBrainTitle` and `AwareApp.getBrainURL`, replacing the earlier ionian.dev/brain URL. Reason: one link for the same purpose in the whole app. Flow never creates a brain, because its template belongs to the Brain product.
- Connecting a brain does not turn on Aware. Rejected: an Aware switch in the guide, because meeting content is sensitive and the models may not be downloaded yet.
- The readability check runs once, when the user presses "Connect". A scan that fails later is reported by the scan, as today.
- The Aware folder keeps winning over the connected folder, as `BrainLocator` orders it. The step gives no warning when the two differ, because the user set the Aware folder explicitly and the Aware page shows it.
- Existing users keep their connected folder. Rejected: migrating them, because it replaces a choice they made.
- The headline stays "Teach it your words." because it still describes the result.
- The links use the existing `monoLink` button style.
- The Vocabulary page keeps its "Connect a vault" panel. It uses the system folder picker (`NSOpenPanel`), which cannot show a recommended row.

## Assumptions
- Most new Flow users have no brain, so the no-brain state stays as short as today's step. If wrong: nothing breaks.
- With several candidate brains, the first in `BrainLocator` order is offered and the others are reachable through the picker. If wrong: a later spec adds a list.
- The app is not sandboxed, so a check of `~/Ionian/brain` raises no macOS permission dialog. If wrong: the existence check moves behind a click.
- The longest state (expanded list with a notice) fits the fixed window. If wrong: the lead texts shorten.

## Dependencies
none.

## Review
- Round 1 (2026-12-07): paraphrase context missing, 0 divergences, 13 guesses; critic B0 M7 N3; readiness B0 M10 N3. After merging 34: fixed 31, dropped nits 2, escalated 1. Not run: none.
- Round 2 (2026-12-07): paraphrase context missing in minor points, 0 divergences, 11 guesses, all the intended reading; critic B0 M0 N0; readiness B0 M0 N0. Fixed 5 wording points after the round, not reviewed again. Not run: none.
- Dropped nits: C1-8, type shapes stay in Interfaces because readiness needs them; C1-9, "a few minutes" matches the copy the app shows today.
- Closed by approval of the text as written: C1-5, whether the step should warn when the Aware folder differs from the connected folder. The spec says no warning, and the approved text keeps that.
- Change with the user's consent (2026-12-07, "yes to both, merge the onboarding and add the line"): the no-brain lead gains "The notes are only read. Nothing leaves your Mac." so it now reads "Optional. An Ionian Brain is a folder of notes that you and your AI agents share. Connect yours and Ionian Flow learns your words. The notes are only read. Nothing leaves your Mac." Reason: new users need the privacy statement most.
- Approval (2026-12-07): the user said "approve the onboarding spec". Status set to approved 2026-12-07.
