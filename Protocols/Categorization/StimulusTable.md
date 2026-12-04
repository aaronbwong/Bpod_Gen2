# Categorization stimulus table

Categorization loads a CSV when creating session settings. The settings save a
copy of the table, so editing the CSV later does not change an already-created
session. Start with the [example CSV](../../Examples/CategorizationStimuli.csv).

Each row is a stimulus condition: its stimulus parameters, how often it occurs
in a block, which response is correct, its reward probability, and whether it
is classified as a catch trial. Rows are used as supplied; duplicate rows are
not merged.

## Required columns

| Column | Meaning |
| --- | --- |
| `Proportion` | Nonnegative whole-number count in each block. At least one row must have a positive count. |
| `RewardSide` | `left`, `right`, `both`, `none`, or `rand`. `rand` independently selects left or right, equally likely, on each occurrence. |
| `RewardProbability` | Probability from 0 to 1 that this trial is selected for reward after a correct response. |
| `IsCatchTrial` | `0` or `1`. This classification is independent of the stimulus and `RewardSide`. |
| `AudIntensity` | Sound level in dB SPL. Use `-Inf` to turn sound off. |
| `VibAmp` | Vibration amplitude from 0 to 1. Use `0` to turn vibration off. |
| `VibFreq` | Vibration frequency in Hz; must be nonnegative. |
| `SndTypeName` | Active sound type: `Noise Burst`, `AM Noise`, or `Pure Tone`. Use `None` when sound is off. |
| `VibTypeName` | Active vibration type: `Square`, `UniSine`, or `BiSine`. Use `None` when vibration is off. |

The numeric stimulus columns are required even when that modality is off; the
type-specific columns below are only needed for active modalities. Text values
are trimmed, and `RewardSide` is case-insensitive.

## Type-specific columns

All noise types require `AudFreqMin`, `AudFreqMax` (Hz), and `LogDensity`
(`0` or `1`). The minimum frequency must be positive and lower than the maximum;
the maximum must be below 96 kHz.

* `Noise Burst` uses those noise columns.
* `AM Noise` also requires `ModFreq` (nonnegative) and `ModDepth` (0 to 1).
* `Pure Tone` requires `AudFreq` (between 0 and 96 kHz), `RiseTime`, and
  `FallTime` (milliseconds; both nonnegative).

When `VibAmp` is greater than zero, `VibTypeName` must be `Square`, `UniSine`,
or `BiSine`. Sine vibration requires a positive `VibFreq`; square vibration
does not use frequency.

Duration and the common ramp are session settings in milliseconds. Both must
be positive, and two common ramps must fit within the duration. For active pure
tones, include `RiseTime` and `FallTime` in the CSV as described above.

## Trial order and response behavior

Each block contains the row counts specified by `Proportion` and is shuffled
independently. If the requested trial count ends partway through a block, the
sequence uses the first rows of a newly shuffled block, without replacement.
Complete blocks have exact proportions; the final partial block may not.
Because catch and boundary conditions are rows in the same table, they are
randomized as part of the same blocks—there is no separate catch-trial or
boundary-trial insertion step.

`RewardSide` determines the response behavior:

* `left` or `right`: only that side is correct.
* `both`: either side is correct.
* `none`: no response is correct; the trial waits for the response window to
  end.
* `rand`: resolves to either `left` or `right` independently on each
  occurrence.

`IsCatchTrial` does not change the response side or reward behavior. For
example, a row can be marked as a catch trial while still specifying `left`,
`both`, or another response side. The flag is recorded for catch-trial
classification in analysis.

For trials with a response side, `RewardProbability` is sampled per trial.
A correct response on a selected-to-reward trial enters the relevant reward
state; otherwise it is still recorded as correct but does not open a valve.
Manual reward remains available on `left` and `right` trials. `RewardSide =
none` is never selected for reward.

## Programmatic use

For table-based settings, set `StimParams.Stimuli` to a MATLAB table with these
columns, and provide:

* `StimParams.Behave.NumTrials`, `MinITI`, `MaxITI`, `MinQuietTime`,
  `MaxQuietTime`, `ResWin`, and `RewardAmount`.
* `StimParams.Duration` and `StimParams.Ramp`, in milliseconds.
* `StimParams.Session.TypeName = 'Mixed'` for the session summary.

Call `GenStimSeq(StimParams)` to generate a trial table. It adds `CorrectSide`
(`0` = none, `1` = left, `2` = right, `3` = both), `Rewarded`, `MMType`,
`Duration`, and `RampDur`. `Rewarded` records whether a trial was selected for
reward; actual water delivery still depends on a correct response.
