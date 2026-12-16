# Project Progress Log

**Digital Twin Enabled Secure Communication and Network Intelligence for Future 6G Networks**
Group 4, Government College of Engineering Kannur
Last updated: 16 December 2026

This document records everything done on the project so far: the plan, every step, every result, every problem and its fix, the decisions and the reasons for them, and what is still to do. Where something has not been confirmed, it is marked **(to verify)**.

---

## 1. Summary

**Goal.** Detect cyber attacks on an IoT device and on its wireless link, and turn the evidence into a risk level: **Normal**, **Suspicious** or **High risk**, using AI.

**Where we are.**

| Part | Status |
|---|---|
| Sensor side: ESP32 + MPU6050 data capture, attack simulation, features, Random Forest model, testing | **Done** (model frozen) |
| Live test of the model on the real ESP32 (`live_detect.py`) | Script written and tested on simulated data only; **not yet run on the real device** |
| Wireless side: MATLAB OFDM channel simulation (BER, SNR, packet loss) | **Not started** |
| Channel model, risk rule, digital twin program, simulated response, dashboard | **Designed, not built** |
| Demo, end-to-end evaluation, final report | Not started |

**Best current result.** On fresh recordings from a separate session (never used in training), normal windows were called normal 97.2% (flat), 98.1% (tilt) and 92.0% (shake) of the time, and simulated attacks were detected about 99% of the time. The attacks are simulated by our own code, so this shows the pipeline works; it is not a test against a real attacker.

---

## 2. Project definition

### 2.1 What the system does

An ESP32 with an MPU6050 sensor sends readings to a computer. The system checks two things:

1. **Is the sensor data believable?** A model looks for four kinds of tampering: drift, noise, replay (stuck sensor) and spike.
2. **Is the wireless signal healthy?** A MATLAB OFDM simulation (QPSK/QAM) with noise and jamming gives signal-quality measures (BER, SNR, packet loss).

A **digital twin** (a software copy of the device, in Python) combines both checks, decides the risk level, and shows a simulated security response (alert, isolate the device, rotate keys, re-authenticate).

One line: *check the data, check the signal, then decide how dangerous it is.*

### 2.2 The three parts

| Part | What it does | Tools |
|---|---|---|
| 1. Sensor side | Detects tampering with the sensor readings | ESP32, MPU6050, MATLAB, Python |
| 2. Wireless side | Simulates the radio link under attack, measures signal damage | MATLAB |
| 3. Decision | Combines both checks into one risk level, shows a simulated response | Python, simple dashboard |

### 2.3 Final architecture (two branches joining at the decision)

```
SENSOR BRANCH                              WIRELESS BRANCH
ESP32 + MPU6050                            bit stream
   |                                          |
MATLAB / Python recording                  MATLAB OFDM simulation (QPSK/QAM)
   |                                          |  + noise / jamming / fading
windows + features                         BER, SNR, packet loss
   |                                          |
Random Forest (sensor model)               second model (channel model)
        \                                    /
         ----> risk rule (digital twin) <----
                      |
        Normal / Suspicious / High risk
                      |
          simulated response + dashboard
```

For training, the two branches are independent: each has its own data and its own attacks. In the final demo they can be chained into one line, with an "attack dial" that selects: no attack, sensor attack, channel attack, or both.

---

## 3. Timeline: what was done, in order

### Phase 0: Review of the original design

The original flowchart had: Physical IoT device (ESP32 + sensors), sensor-level attack simulation, MATLAB "6G" OFDM (QPSK/QAM), PlutoSDR TX, RF channel, channel-level anomaly injection (noise, jamming, interference, packet drops), PlutoSDR RX, MATLAB signal processing, a features block (BER, SNR, CSI, latency, packet loss, throughput, sensor behaviour), a Digital Twin (Raspberry Pi + Python), AI analysis, attack-risk prediction, a "Risk level?" decision, and three branches (Normal, Suspicious, High risk) with actions (security alert, device isolation, key rotation, re-authentication, device verification, secure communication restored), plus a feedback loop.

**Assessment.** The idea was good, not a blunder, but it combined four hard areas (IoT hardware, RF simulation, a digital twin, AI classification) and the integration time was the risk. Specific concerns:

- Two separate attack-injection stages doubled the work.
- "6G OFDM" needs a clear answer, because no 6G standard is finalised.
- PlutoSDR needs two real radios and lab access.
- A closed loop back to real hardware is the hardest part.
- The AI model was not specified.

### Phase 1: Simplified architecture

The design was simplified into one pipeline:

- **One configurable attack module** (the "attack dial") instead of two attack stages. One setting chooses none, sensor spoof, noise or jamming.
- The OFDM channel stays a **MATLAB simulation**. PlutoSDR is an optional extra, not a dependency.
- The AI is a **simple, well-known classifier** (Random Forest), not a deep network.
- The security response is **simulated and logged**, not applied to real hardware.
- The Raspberry Pi is **future work**; the digital twin runs on a laptop in Python.

A flowchart with specific labels (matching the detail level of the original) was drawn, and two PDFs were produced (see section 9).

### Phase 2: Implementation plan

An 8-phase build plan was written: set up tools, generate sensor data, build the attack dial, simulate the channel in MATLAB, extract features, train the classifier, trigger the response, build a dashboard. It included a software list, a suggested team split, and example code. The attack-dial idea was explained with a "room with a dial" analogy and a demo table (no attack, fake sensor reading, jamming).

### Phase 3: First data and the first problem

**What was done.**
- ESP32 + MPU6050 programmed with PlatformIO, streaming data over USB serial.
- MATLAB read the serial data and saved it as CSV.
- 50 readings were recorded, and an "attack" was added by adding or subtracting 15 from the values.

**Why this was not enough.**
- 50 readings is far too few to train a model.
- A fixed +/-15 offset teaches only a threshold, not a real classifier, and would fail against any other attack. The model would not learn real attack patterns.

**Decision.** Replace the plan with a proper dataset, varied attacks, windowed features and honest evaluation.

### Phase 4: New data plan

| Data | Used for | Why |
|---|---|---|
| Kaggle accelerometer dataset (`accdata.csv`, columns `accel_x, accel_y, accel_z`, 27,937 readings) | Training: what normal motion looks like | Thousands of real readings with variety |
| Attacks generated by our Python code | Training and testing | No public dataset has our attack labels |
| Our own ESP32 recordings (flat, tilt, shake) | Training the "normal" class on our hardware, and testing on it | A model can score well on Kaggle and still fail on our device |

It was explained that a Kaggle dataset cannot replace attack injection (public datasets are for activity recognition, not security), and cannot replace the real-hardware demo. Checks were listed: matching units, matching sample rate, no labelled "fall" or "attack" data, and keeping our own data in.

### Phase 5: Two attack surfaces, and how the parts fit

It was clarified that the sensor model is only the **first half** of the project. The project always had two attack surfaces:

- **Sensor level:** tampering with the readings (drift, noise, replay, spike).
- **Channel level:** damage to the radio signal (noise, jamming), measured by BER, SNR, CSI.

Because two people can build the two halves separately, the recommended combination is **two models plus a combining rule**, not one merged model. The two halves must first agree on an **interface**: a CSV with fixed column names, label names and units (for example BER, SNR_dB, packet_loss, throughput, label), with hundreds of rows per attack mode.

### Phase 6: The training script

`train_sensor_model.py` was written and tested on made-up demo data (`--demo` mode). What it does is described in section 4. A line-by-line explanation was also written. A notebook-versus-script discussion concluded: use a notebook while learning, keep `.py` files for the final version, and both Colab and a local PC are fine for training because the model is small.

### Phase 7: First results and the "identical matrix" problem

The first confusion matrix looked near-perfect (about 0.99 on every class) and did not change after new data was added. Investigation of the printed output showed:

```
own: 50 samples -> train part 35, test part 15
```

A window needs 50 readings, so the script made **zero windows** from our own data. The model had been trained and tested on Kaggle data only. Lessons: an unchanged result after new data usually means the new data was not loaded, and the script should stop with an error if a file is too short (a safety check was provided).

### Phase 8: Recording our own data properly

The three 50-row files (flat, shake, tilt) showed the right pattern (flat has tiny spread, shake the largest) but were too short. Problems found:

- Units were **m/s²** (flat z about 9.5), so `to_g` is 9.81, not 1.0 or 16384.
- Column names differed (`X, Y, Z` in one file, `ax, ay, az` in others).
- The MATLAB recorder used `for i = 1:N` with `i = i - 1` inside it. That does nothing in MATLAB, so a bad reading would leave a zero in the data.

**`record_mpu6050.m`** was rewritten and shortened:

- records for a fixed **time** (not a fixed number of samples),
- skips bad serial lines,
- names the columns `ax, ay, az`,
- prints the real **sample rate**,
- saves one CSV per condition (`own_<condition>.csv`).

The team's own version added a connection check, `configureTerminator(esp32, "CR/LF")` and faster `sscanf` parsing. Warning given: reusing the same `condition` overwrites the earlier file.

A decision was discussed to use own recordings **test-only** (with a `"use": "test"` option), but the team put them into training with extra weight (`"passes": 20`) instead, keeping the last 30% of each recording for testing.

### Phase 9: Improving the results on our own sensor

Giving each own file its own `source` name (`own_flat`, `own_shake`, `own_tilt`) made the script print an accuracy for each. See the results history in section 5. In short:

1. Flat was the weakest (0.782). A mistakes table showed most errors were **attacks called "normal"**, because attacks on a still sensor are tiny in absolute terms and the model had seen little flat data.
2. Re-using our own recordings 20 times (`passes`) raised flat to 0.850.
3. Recording more flat data (1,778 readings) raised flat to 0.993.

### Phase 10: Test tools

- **`live_detect.py`**: reads the live ESP32 over serial (pyserial), calibrates the normal spread for 10 seconds, takes the last 1 second of data every 0.5 s, optionally fakes an attack (keys `n d o r s`, `q` to quit), asks the model, and prints a per-attack accuracy summary. It also prints the measured sample rate. Tested in `--fake` mode only. Must run in a terminal (not IDLE or MATLAB), and MATLAB must release the COM port first (`clear esp32`).
- **`Sensor_Model_Test_Colab.ipynb`**: replays one recorded CSV and attacks it. Judged not needed (it re-tests data the training already tested).
- **`Fresh_Recordings_Test.ipynb`** (and `fresh_recordings_test.py`, the same code in one file): gives every one-second window of brand-new recordings to the saved model, with and without attacks. This is the fair test. Note: Colab cannot reach the ESP32, because it runs on Google's computers.

### Phase 11: The sample-rate discovery and the fix

Fresh-recording tests showed false alarms on shaking (only 35% of normal shake windows called normal). The recordings had about 1,195 readings each for 120 seconds, and MATLAB's printed rate was **10 Hz**, not 50. The cause was `delay(100)` in the ESP32 `loop()` (about 10 readings per second). The training script had been told `"hz": 50`, so it stretched 10 Hz data into artificial 50 Hz data, and fast shaking looked like random noise.

**Fix.** Changed `delay(100)` to `delay(20)` in `firmware/src/main.cpp`, re-uploaded, checked with a 10-second test recording, and **re-recorded everything** (about 5,350 readings each). The old 10 Hz own-device files and the results from them are not to be quoted. (A fallback, declaring `hz: 10`, was described but not used.)

### Phase 12: Retraining at the correct rate, then fixing tilt

After re-recording, the per-source table showed:

| Recording | False alarms (normal called attack) | Attacks missed |
|---|---|---|
| own_flat | 8.6% (21 of 244) | 0.6% |
| own_shake | 8.0% (18 of 225, all called drift) | 0% |
| own_tilt | **38.6%** (96 of 249; 83 called noise) | 0.4% |

Tilt was the weak case: the later part of the tilt session probably contained tilting the model had not seen, and it looked like random noise. **Fix:** record more tilt at several speeds (slow, medium, fast), add them to `FILES`, and retrain. After this the combined matrix improved (normal row from 0.87 to 0.95). A patch adding two smoothness features was provided (see section 4.5); it was to be applied only if tilt stayed bad. **(to verify whether the smoothness features were added.)**

### Phase 13: Fresh test on a new session

New files `test_flat.csv`, `test_tilt.csv`, `test_shake.csv` (about 5,350 readings each, 212 windows each) were recorded in a separate session, kept out of training, and tested. Results are in section 5.3. The model was then **frozen**.

---

## 4. Technical details

### 4.1 Hardware and data path

| Item | Detail |
|---|---|
| Board | ESP32 development board |
| Sensor | MPU6050 (3-axis accelerometer and gyroscope). **Only the accelerometer (ax, ay, az) is used.** |
| Firmware | PlatformIO (VS Code), prints `ax,ay,az` per line, with `delay(20)` for about 50 readings per second |
| Link | USB serial, 115200 baud, port COM5 |
| Recording | `record_mpu6050.m` in MATLAB, saves `own_<condition>.csv` with columns `ax, ay, az` |
| Units | m/s² (so `to_g = 9.81`) |
| Computer | Windows PC; Python 3.11.7 (IDLE installed); Colab used for training and testing (scikit-learn 1.6.1) |

### 4.2 Datasets and recordings

| File | What it is |
|---|---|
| `accdata.csv` | Kaggle accelerometer dataset, 27,937 readings. **Its units and sample rate were assumed (`to_g 9.81`, `hz 50`) and never confirmed (to verify).** |
| First `MPU6050_Normal_Data ...csv` | 50 readings each (flat, shake, tilt); too short, retired |
| `own_flat/shake/tilt.csv` (first set) | About 1,195 readings each, recorded at about 10 Hz; retired |
| Extra flat recording | 1,778 readings (10 Hz era); retired |
| `own_modflat/modshake/modtilt.csv` | Modified recordings used in one training run. **What was modified was not recorded here (to verify).** |
| `own_flat/shake/tilt.csv` (re-recorded) | 5,349 / 5,349 / 5,350 readings at `delay(20)`; current training data |
| Extra tilt recordings | More tilt at different speeds (slow, medium, fast), added to training |
| `test_flat/tilt/shake.csv` | Fresh test session, about 5,350 readings each; **never used for training** |

### 4.3 Attacks (simulated in Python)

Each attack is injected into a one-second window with a random strength measured against the sensor's normal spread (`sd`, per axis, in g). `sd` is measured on the training part of each recording and never goes below 0.01 g. Each attack hits a random subset of axes (each axis has a 70% chance, and at least one is always hit).

| Attack | What it does | Strength |
|---|---|---|
| Drift | Slowly growing offset across the window, random direction | total change 2 to 6 x `sd` |
| Noise | Random Gaussian jitter added | noise level 1.5 to 4 x `sd` |
| Replay | Sensor frozen on the first value (a stuck sensor) | none |
| Spike | 2 to 5 sudden jumps at random positions, random direction | 5 to 12 x `sd` each |

These strengths only control how strong the training attacks are. The model has no fixed detection threshold; it learns patterns from examples.

### 4.4 Windows and training setup

| Setting | Value |
|---|---|
| Target sample rate | 50 Hz (every file resampled to this) |
| Window | 50 points (1 second), step 25 (50% overlap) |
| Passes | 6 by default; 20 for our own files (random attacks re-drawn each pass) |
| Split | First 70% of each recording for training, last 30% for testing, split **by time before any attack is added** |
| Classes | normal, drift, noise, replay, spike |
| Model | Random Forest, 200 trees, `class_weight="balanced"`, seed 42 |
| Outputs | `sensor_model.joblib`, `confusion_matrix.png`, `training_dataset.csv` |

### 4.5 Features (24 per window, optionally 32)

Six summaries for each of four signals (ax, ay, az and `mag`, the overall strength of movement):

| Feature | Meaning | Helps catch |
|---|---|---|
| std | How much the values vary | noise (high), replay (zero) |
| range | Highest minus lowest | spike, drift |
| mean_abs_diff | Average jump between neighbouring readings | noise, replay |
| max_abs_diff | Biggest single jump | spike |
| slope | Trend up or down | drift |
| kurtosis | How spiky the shape is | spike |

The raw average value is deliberately not used, because it mostly shows how the sensor is tilted and differs between devices.

**Optional smoothness features** (patch provided, tested on demo data only): `rough` (mean absolute difference divided by std) and `lag1` (lag-1 autocorrelation), for each of the four signals. Real motion is smooth and injected noise is jagged. Adding them makes 32 features, and the same `window_features` function must then be changed in `live_detect.py` and the notebooks, because a model trained on 32 features needs all 32 columns.

Most useful features in the latest run: `mag_slope`, `mag_kurtosis`, `ay_kurtosis`, `az_max_abs_diff`, `az_mean_abs_diff`, `mag_max_abs_diff`.

### 4.6 How the model is stored and used

The Random Forest is not hosted anywhere. It is a Python object in memory during training, saved by `joblib.dump` to `sensor_model.joblib` together with the feature list and class names. Any script loads it with `joblib.load` and runs `predict` or `predict_proba`. A model saved with one scikit-learn version can fail in another, so the same version (1.6.1) must be used for training and testing.

### 4.7 Risk rule (designed, not built)

The model only labels windows (normal, drift, noise, replay, spike). The risk level comes from a rule on those labels plus the wireless check:

| Evidence | Source |
|---|---|
| Which pattern | model label |
| How sure | `predict_proba` |
| How long it lasts | how many of the last 5 windows were odd |
| Is the radio signal damaged | channel check (BER, SNR), from Part 2 |

Proposed rules: last 5 windows normal and channel fine = **Normal**; 1 or 2 odd windows = **Suspicious**; 3 or more odd windows = **High risk**; sensor odd and channel damaged = **High risk**; sensor normal but channel damaged = **Suspicious**. The numbers (5 windows, 3 odd, 0.6 confidence) are tunable settings and should be tuned so that the normal recordings never reach High risk. "High risk" means "very abnormal", not "proven attack".

---

## 5. Results history

### 5.1 Held-out windows (last 30% of the training sessions)

| Stage | What changed | Overall | Kaggle | own_flat | own_shake | own_tilt |
|---|---|---|---|---|---|---|
| A | First run. Own data made zero windows; only Kaggle was tested | about 0.99 | n/a | n/a | n/a | n/a |
| B | First three own files (about 1,200 readings, recorded at about 10 Hz but told 50) | 0.977 | 0.991 | 0.782 | 0.872 | 0.923 |
| C | Own recordings re-used 20 times | 0.971 | 0.987 | 0.850 | 0.935 | 1.000 |
| D | More flat data (1,778 readings) | 0.986 | 0.989 | 0.993 | 0.965 | 0.973 |
| incident | A later matrix showed the normal row at 0.75 (16% called drift, 9% noise). Suspected a wrong `hz` or `to_g` on a file or the Kaggle line. | | | | | |
| E | With the `own_mod*` files and `accdata.csv`: diagonal 0.99 to 1.00 | about 0.99 | | | | |
| F | Re-recorded at `delay(20)` (about 5,350 readings each) | 0.969 | 0.989 | 0.973 | 0.983 | 0.921 |
| G | More tilt data at several speeds | normal row 0.95, drift 0.98, noise 0.99, replay 1.00, spike 1.00 | | | | |

Stages A to E used data recorded at the wrong rate, so they are **history only and should not be quoted as results**. Stage F onwards uses the correct rate.

### 5.2 Per-source mistakes at stage F

| Source | False alarms | Attacks missed |
|---|---|---|
| own_flat | 0.086 | 0.006 |
| own_shake | 0.080 | 0.000 |
| own_tilt | 0.386 | 0.004 |

Run size: 5,784 test windows (noise 1,220, drift 1,197, normal 1,142, replay 1,133, spike 1,092); overall accuracy 0.969.

### 5.3 Fresh recordings (separate sessions, never trained on)

| Test | flat: called normal | tilt: called normal | shake: called normal | Attacks caught (flat / tilt / shake) |
|---|---|---|---|---|
| Fresh test 1 (10 Hz data) | 0.935 | 0.957 | 0.870 | 0.727 / 0.932 / 0.995 |
| Fresh test 2 (10 Hz data) | 1.000 | 0.957 | **0.348** (27 of 46 called noise) | 0.985 / 0.983 / 0.993 |
| **Fresh test 3 (correct rate, current model)** | **0.972** | **0.981** | **0.920** | **0.988 / 0.996 / 0.988** |

Fresh test 3 details: 212 windows per recording. False alarms: flat 6 of 212 (3 drift, 3 spike), tilt 4 of 212, shake 17 of 212 (15 called drift, 2 noise). Combined confusion matrix: normal 0.96, drift 0.97, noise 0.99, replay 1.00, spike 0.97. Replay is perfect in every test.

---

## 6. Problems found and how they were fixed

| # | Problem | How it was found | Fix |
|---|---|---|---|
| 1 | Only 50 readings and a fixed +/-15 attack | Review of the first dataset | New data plan, varied attacks, windowing |
| 2 | Identical confusion matrix after new data | Matrix did not change; printed `own: 50 samples` | A window needs 50 readings; record for a fixed time; add a minimum-length check |
| 3 | Own files made zero windows | Same output line | Record thousands of readings per file |
| 4 | `i = i - 1` inside a MATLAB `for` loop | Code review | Replaced with a `while` loop that skips bad lines |
| 5 | Column names differed between files | Output of file check | Recorder names columns `ax, ay, az` |
| 6 | Wrong units | Flat z was about 9.5 | `to_g = 9.81` for m/s² |
| 7 | Flat attacks called normal | Per-source accuracy 0.782 and mistakes table | More passes for own data, more flat recordings |
| 8 | Recording files overwritten by re-using a condition name | Warning given | Use new names (`test_flat` etc.) for test sets |
| 9 | Normal row dropped to 0.75 | Matrix review | Checked `hz` and `to_g` per file, including the Kaggle line |
| 10 | Shake false alarms (0.35 normal) | Fresh test 2 | Root cause: 10 Hz recording |
| 11 | **Recording rate was 10 Hz, not 50** | MATLAB printed `rate = 10 Hz` | `delay(100)` to `delay(20)`, re-record everything |
| 12 | Tilt false alarms 38.6% | Per-source table after re-recording | More tilt at several speeds |
| 13 | A confusion matrix that looks too good | "Is this overfitting?" question | Explained: test data is from the same sessions, so a fresh-session test is the honest check |

---

## 7. Decisions and the reasons for them

| Decision | Reason |
|---|---|
| One pipeline with one attack dial | Half the work; every attack type can still be demonstrated |
| MATLAB OFDM as a simulation, PlutoSDR optional | No dependence on two working radios or lab time |
| Random Forest | Works well on small tables, trains in seconds, easy to explain |
| Kaggle for normal data volume, own data for realism | Public data cannot give attack labels; own data proves it works on our device |
| Attacks simulated in Python, sized relative to the sensor's spread | Real attacks are hard and unsafe to record; relative sizing works in any unit |
| Windows of 50 points, 24 features | Attacks are patterns over time, not single readings |
| Split by time before adding attacks | Test windows never overlap training windows |
| Two models plus a combining rule | Two people can build the halves separately |
| Skip the fall test | Optional; the sensor range is probably about 2g and a drop can damage the board. Written as a limitation. |
| Stop tuning the sensor model | Fresh-test results are good enough; the remaining work is elsewhere |

---

## 8. Concept clarifications recorded during the project

- **Accelerometer, not gyroscope.** The MPU6050 contains both; we only recorded acceleration. The report should say "accelerometer".
- **Why this is an embedded systems project.** The protected device is an embedded node, and the project covers its data path: firmware, sampling rate and timing (the `delay(100)` issue), serial transfer, and the attacks on what it produces.
- **One model per sensor.** The method carries over to other sensors; the trained model does not. A temperature sensor would need its own normal data and its own model. One sensor is enough as a proof of concept.
- **Where to deploy.** ESP32 itself (a 200-tree forest is probably too big), a gateway or edge computer such as a Raspberry Pi or laptop (**our plan**), or a server. Right now the ESP32 only sends data and everything else runs in Python on a PC.
- **What "normal" means.** The readings the device produces when it works as intended and nobody has tampered with it: our flat, tilt and shake recordings plus Kaggle motion data. It must be defined by what the device is meant to do, recorded from a trusted period, and written down with its boundaries (for example, violent shaking or a drop is outside normal). Whatever the normal data does not cover will be flagged.
- **Security scope.** Integrity (drift, spike, noise in the data) and freshness (replay) are covered on the sensor side; availability (jamming, noise in the channel) will be covered by the OFDM part; confidentiality is **not** covered (no encryption). Detection from patterns complements cryptographic protection; it does not replace it. Key rotation and re-authentication are simulated.
- **Fault versus attack.** From the data alone, a broken sensor and an attacker can look the same. The wireless check helps separate them (a fault leaves the radio healthy, jamming damages it), and the middle risk level should read "abnormal data: attack or fault".
- **A real fall or knock** may be flagged as an attack; this is untested.
- **Why classify the type of attack.** It shows something is wrong, suggests a suitable response, feeds the risk rule, and lets us prove performance with a confusion matrix.
- **Confusion matrix.** Rows are the truth, columns are the model's answer, the diagonal is correct. The dangerous mistake is an attack called normal; a false alarm is normal called an attack. Normalised values make each row add up to 1.00.
- **Overfitting.** The held-out matrices are not overfit, but they are optimistic: the attacks are made by the same code for training and testing, and the test windows come from the same sessions. A fresh session is the honest check.
- **Slide review.** The hardware/software slide should say PlatformIO (not Arduino IDE), merge joblib into scikit-learn, merge the cables into one row, rename "System server" to the laptop or PC, and mark the Raspberry Pi as future work. **(to verify what the "system server" refers to.)**

---

## 9. Files and deliverables

| File | Purpose |
|---|---|
| `record_mpu6050.m` | MATLAB recorder: fixed duration, skips bad lines, prints rate, saves CSV |
| `train_sensor_model.py` | Loads data, makes windows and attacks, extracts features, trains and tests the model, saves outputs |
| `live_detect.py` | Live test on the real ESP32, with attack keys and a summary (tested in fake mode only) |
| `fresh_recordings_test.py` and `Fresh_Recordings_Test.ipynb` | Test the saved model on new recordings, with and without attacks |
| `Sensor_Model_Test_Colab.ipynb` | Replays one recording with attacks (optional) |
| `sensor_model.joblib` | The trained Random Forest (freeze the final one; scikit-learn 1.6.1) |
| `confusion_matrix.png`, `training_dataset.csv` | Outputs of each training run |
| `IoT_Digital_Twin_Architecture.pdf` | Simplified flowchart and the reasons behind it (3 pages) |
| `IoT_Digital_Twin_Full_Guide.pdf` | Architecture plus the 8-phase implementation plan, software list, team split (7 pages) |
| `IoT_Project_Progress_Report.pdf` | Plain-language report of the work, the confusion matrix explained, glossary (11 pages) |
| `README.md` | Repository front page (needs its results updated to the fresh-test numbers) |
| `Project_Progress_Log.md` | This file |

A suggested repository layout (`firmware/`, `matlab/`, `python/`, `notebooks/`, `data/`, `models/`, `results/`, `docs/`) was provided, with advice: do not upload the Kaggle file (link it), remove passwords from firmware, include a pinned `requirements.txt`, keep old 10 Hz recordings out or clearly labelled, and keep the Smart Box app in a separate repository.

---

## 10. Open items to verify

1. **Real sample rate of the re-recorded files.** The notebook trusts the `hz` typed in. About 5,350 readings in 120 s would be about 44.6 Hz, not 50. Use the exact `rate` MATLAB printed for every file.
2. **Kaggle file units and sample rate** (`to_g 9.81`, `hz 50` were assumed). Check the average strength (about 1 means g, about 9.8 means m/s²) and the dataset's stated rate.
3. **Whether the smoothness features were added**, and if so, whether `live_detect.py` and the notebooks were updated to match.
4. **What the `own_mod*` files changed.** Edits made only to remove windows the model got wrong would inflate the results and must not be used that way.
5. **Per-source numbers after the extra tilt recordings** (only the combined matrix has been seen).
6. **`live_detect.py` on the real ESP32** has not been run.
7. **Which `sensor_model.joblib` was used** in the last fresh test. It must be the one from the latest training run.

---

## 11. Remaining work, in order

1. **Close off the AI part.** Freeze `sensor_model.joblib` and the training script together, note the scikit-learn version, commit to GitHub, update the README results with the fresh-test numbers, and run `live_detect.py` once.
2. **Wireless side in MATLAB (biggest job).**
   - Check for the Communications Toolbox with `ver` (not confirmed yet). The simulation can be written in plain MATLAB if it is missing.
   - Build a clean link first: random bits, QPSK, OFDM (IFFT and cyclic prefix), a channel, receiver. Check that BER falls as SNR rises.
   - Add the two channel attacks: lower the SNR (noise) and add a strong tone or pulses (jamming).
   - Run it many times at different strengths, log BER, SNR and packet loss with a label, export a CSV with agreed columns, and train a small second Random Forest.
3. **Digital twin and decision.** One Python program holds the latest sensor window and channel measurements, runs both models, applies the risk rule, shows the simulated response and a simple status screen. Tune the rule so the normal recordings never reach High risk.
4. **Demo and evaluation.** Run four cases (no attack, sensor attack, channel attack, both) and record the risk level for each. Redraw the flowchart as two parallel branches. Update the README and write the report.

**Suggested split:** Person A builds the OFDM simulation and CSV; Person B builds the risk engine and dashboard against fake channel inputs; Person C handles GitHub, README, flowchart and report. First agree the CSV columns and labels and the risk rule.

---

## 12. Limitations (to state in the report)

- The attacks are simulated by our own code; the model has not been tested against a real attacker.
- The test windows come from short recordings that are reused with many random attacks, so scores can move a few points with new recordings.
- Only one sensor type (accelerometer) and three kinds of movement (flat, tilt, shake) were tested. Walking, a fall, and different mounting are untested.
- The model detects abnormal data, not intent; a fault and an attack can look the same.
- "Replay" here means a stuck sensor; looping old recorded data would be harder to detect.
- Shaking still has the most false alarms (about 8% per window).
- "6G" means a standard OFDM simulation with QPSK/QAM as a stand-in, because no 6G standard exists yet.
- Confidentiality (encryption) is out of scope; key rotation and re-authentication are simulated.
- The digital twin runs on a laptop; the Raspberry Pi is future work.

---

## 13. Glossary

| Term | Meaning |
|---|---|
| IoT device | A small smart gadget that senses something and sends data |
| ESP32 | A small microcontroller board with Wi-Fi and Bluetooth |
| MPU6050 | A sensor chip measuring acceleration and rotation |
| PlatformIO | The tool (in VS Code) used to program the ESP32 |
| Sample rate (Hz) | Readings per second |
| Window | A short piece of data (50 readings, 1 second) judged as one unit |
| Feature | A summary number computed from a window |
| Label / class | The model's answer: normal, drift, noise, replay or spike |
| Random Forest | A model made of many small decision trees that vote |
| Confusion matrix | A table of what the model said versus what really happened |
| False alarm | A normal window called an attack |
| Missed attack | An attack called normal (the dangerous mistake) |
| Precision / recall | How trustworthy an alarm is / how many real attacks are found |
| BER | Bit error rate: share of received bits that are wrong |
| SNR | Signal-to-noise ratio: signal strength compared with the noise |
| CSI | Channel state information: how the channel is behaving |
| OFDM | A way of sending data over radio using many small frequencies at once |
| Digital twin | A software copy of the real device used to analyse its behaviour |
| Anomaly | Something that does not look like normal behaviour |

---

*The Smart Box App is a separate project and is not covered here.*
