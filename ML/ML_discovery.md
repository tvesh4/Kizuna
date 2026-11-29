# ML mood discovery

This document records how the on-device mood classifier was first used, what went wrong, how the design changed, and what the change achieved.

## 1. The model

- Built in Create ML with Transfer Learning (BERT embedding), English, 10 iterations.
- Six moods: Excited, Love, Calm, Sad, Angry, Anxious.
- Training data: GoEmotions (simplified) and dair-ai/emotion, mapped onto the six moods. Scripts are in `ML/prepare.py`.
- Accuracy on the held-out test set: 74.8% top-1, 88.8% top-2.
- The model is bundled as `Resources/MoodClassifier.mlmodel`. It returns a score for each mood, and the scores add up to 100%.

## 2. First implementation

The model scored the whole entry once, using at most the first 1,000 characters.

- Auto-set when the top mood scored at least 50% and led the second mood by at least 50%.
- Two chips when the top mood scored at least 50% but the lead was smaller.
- Calm chip when no mood reached 50% and Calm scored at least 20%.
- Entries under 5 words got no suggestion.

Code: `Services/MoodSuggester.swift` (the first version of `suggestion(for:)`).

## 3. Problems found

1. **No suggestions at all in the iOS Simulator.** The language embedding tried to write its cache to a macOS system folder and failed with a permission error. Every prediction came back empty, so the mood never changed. Fixed by pointing the cache at the app's own folder, under a simulator-only build condition.
2. **One mood per entry.** The model gives one dominant label, so mixed entries lose a mood. For example, "Happy happy happy, best day in my life, slightly worried for tomorrow exam though" scored Anxious 73%, Excited 10%. The happy part was almost ignored.
3. **Calm absorbed neutral text.** Factual notes, lists and timetables scored 62% to 100% for Calm. The first version auto-set Calm on them.
4. **Long entries were cut off.** Only the first 1,000 characters were scored.
5. **Slow typing feedback risk.** Scoring ran on the main thread.

Measured on 166 test cases: 129 with feelings, 37 neutral or factual. Six very short texts are excluded because they are under 5 words:

| Version | Coverage | Wrong auto-set | Neutral text given a suggestion |
|---|---|---|---|
| First implementation | 64.3% | 14.0% | 100% (37 of 37) |

Coverage is the share of cases with a feeling where a correct mood was auto-set or shown as a chip. Wrong auto-set is a feeling case where a mood that is not in the text was applied automatically.

## 4. Current design

The model is unchanged. A post-processing layer turns its six label
probabilities into suggestions.

1. **Split into clauses.** Split on punctuation and on "but" and "yet". Every
   piece is scored, however short. Entries under 5 words get no suggestion. Up
   to 2,000 characters are read.
2. **Score each clause** with the model.
3. **Model signal.** For each mood, keep the highest raw probability it reaches
   in any clause. Raw probability is used instead of a normalised score so that
   notes (tiny probabilities) stay below the threshold.
4. **Lexicon.** Sum the weights of a 54-entry mood lexicon (224 surface forms)
   found in the entry. A mood's final score is `P + 0.3 × L/max(L)`.
5. **Calm.** Calm scores only when a calm word is present (`peaceful`,
   `relieved`, `settled`, ...). The model's own Calm class is never used.
6. **Gates.** No suggestion when the top score is below 0.05, when the best
   `p(emotion)/p(Calm)` ratio is below 0.8 and the lexicon found nothing, or
   when the entry looks like a note: no first-person marker and a digit or
   fewer than 8 words.
7. **Chips.** Show the top mood; add the second only when its score is at least
   60% of the top one.
8. **Suggestion only.** The rule never changes the mood by itself. It returns
   the chips and the app applies them according to the Mood Suggestion settings
   (section 8). The rule still computes a "confident" single mood for a lone
   non-Calm chip with a lexicon hit, raw p ≥ 0.6 and p ≥ 6× the runner-up, but
   the app no longer uses it.
9. **Run in the background.** Scoring happens off the main thread and stale
   results are discarded.

Code: `Services/MoodRule.swift`, `Services/Lexicon.swift`,
`Services/MoodSuggester.swift`, and the call in `Views/AddEntryView.swift`.

## 5. How it helps

Measured through the app's own `MoodSuggester` on two independent blind sets
(written without seeing the rule), the tuning set, and 30 hand-written probes:

| Set | Entries labelled | Before | After |
|---|---|---|---|
| Blind set 1 | 110 | 31.8% | **60.9%** |
| Blind set 2 | 118 | ~27% | 40.7% |
| Tuning set | 88 | 28.4% | 40.9% |
| Probes | 27 | 18.5% | 33.3% |

Coverage is the share of labelled entries where a true mood appears in a chip.
Neutral noise is 1 of 30 and 2 of 32 on the blind sets. On blind set 1 the
narrow auto-set fired 10 times with 1 wrong (10%).

The gap between the two blind sets is the writing, not the rule. On blind set 2
the rule surfaces 75–93% of explicit-feeling and two-mood entries, but 8–21% of
implicit single-mood entries. The model sets that ceiling: the true mood is in
the top two labels of some clause for only 49% of that set, and 64% of the
remaining misses are unreachable by any post-processing.

What changes for the user:

- **Neutral and list text stays silent.**
- **Calm is reachable** when the entry actually says calm or relief, without
  bringing back the old Calm fallback on notes.
- **One mood when clear, two when comparable.**
- **The mood only changes itself if Auto Apply is on**, and never a mood the
  person chose.

## 6. Limits

- The test set is small and was labelled by one person. Some labels are judgement calls, for example which mood counts as primary.
- The settings were picked on the tuning split. Holdout coverage is lower (55.6% against 60.7%), so expect the real figure to be near the holdout number.
- Entries are scored by clause, so a sentence that reverses meaning ("I am not happy") can still be read wrongly. Negation is not handled.
- Implicit writing is the hard case. When an entry never names a feeling, the model often has no usable signal, and coverage drops to 8–21% even on otherwise easy sets. Retraining with a neutral class and more calm examples is the only fix for that, not threshold changes.
- The simulator test used a fixed sentence. The phone has not been checked for speed or memory with a 2,000-character entry.

## 7. Where the test data is

- Test cases and per-case results: `/Users/viitt/.opencode/plan/mood_test_results.md` (61 cases, two versions).
- Sweep of all settings: `/Users/viitt/.opencode/plan/mood_sweep_results.md`, with `mood_sweep_grid.csv` and `mood_clause_scores.csv`.
- Review of the threshold choice: `/Users/viitt/.opencode/plan/deepseek_threshold_review.md`.

## 8. Mood Suggestion settings

Settings has a **Mood Suggestion** section with two switches, stored as
`moodSuggestionEnabled` (default on) and `moodAutoApply` (default off). Auto
Apply is disabled while mood suggestions are off, and is switched off
automatically when they are turned off.

| Mode | Model runs | Mood changes itself | "Possible mood" block |
|---|---|---|---|
| Both off | no | no | never |
| Suggestions on | yes | no | up to two chips, minus moods already chosen |
| Both on | yes | yes, primary then secondary | never |

- A tapped chip counts as a hand-picked mood, exactly like choosing from the
  mood menu. Taps fill primary first, then secondary. When both slots are full
  the app asks which one to replace.
- Hand-picked moods are never overwritten or cleared. Only moods the app filled
  in itself are updated or cleared as the text changes, and a secondary mood is
  cleared when the primary goes away.
- Auto Apply applies whatever the rule returns, so it inherits the rule's
  accuracy: on blind set 4 the first chip matched a true mood for 40.2% of
  entries and either chip for 46.7%. The old narrow auto-set fired rarely but
  was wrong only 8% of the time; Auto Apply is the opt-in "hands off" mode and
  is less accurate by design.

Code: `Services/MoodSlotChoice.swift` (slot rules, unit-checked), the three
modes in `Views/AddEntryView.swift`, and the switches in
`Views/SettingsView.swift`.
