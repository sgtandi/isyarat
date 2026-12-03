# Isyarat: learn BISINDO with your iPhone camera

An iOS app for practising Indonesian Sign Language (BISINDO). Open it and the front camera starts. Sign the five words of a sentence one by one (*Halo, saya senang bertemu kamu*), and the app ticks each one off as it recognises it. Finish all five and you've signed the whole sentence.

Everything runs on the iPhone. Camera frames are analysed and dropped; nothing is stored or uploaded.

## How it works

```
front camera ─▶ Vision: hand pose (21 joints × 2 hands) + face box
             ─▶ feature vector per frame
             ─▶ last 1.5 s of movement, resampled to 16 frames
             ─▶ nearest-neighbour classifier with dynamic time warping
             ─▶ "is this the sign we're waiting for?" held for ~0.5 s ─▶ ✓
```

**1. Seeing the hands.** Apple's Vision framework (`VNDetectHumanHandPoseRequest`) finds up to two hands per frame and returns 21 joints for each: wrist, knuckles and fingertips. A face detector runs on the same frame.

**2. Turning a frame into numbers** (`SignFeatures.swift`). For every joint the app records two things:
- **Where the hand is**, relative to the face and measured in face-widths. Many signs differ only in location (at the chest, beside the head), and measuring against the face means it doesn't matter how close you sit to the phone.
- **The handshape**: each joint relative to the wrist, measured in palm-lengths, so the same shape gives the same numbers anywhere in the frame.

**3. Recognising a sign** (`SignClassifier.swift`). Signs are movements, not still poses, so the app compares the last 1.5 seconds of motion with your recorded examples using **dynamic time warping** (DTW). DTW lines two sequences up even when one is done faster than the other. The closest example decides the sign.

The classifier can also say "none of these". For each sign it learns a distance threshold: wider than how much your own examples vary, and at least halfway to the nearest *different* sign. A recorded **Netral** class (hands resting or moving normally) helps it ignore everyday movement.

**4. Practice flow** (`SessionModel.swift`). The target sign has to be recognised in four consecutive checks (about half a second) before it ticks, which stops one lucky frame from counting.

### Why not a big neural network?

There's no public BISINDO dataset to train one on. Nearest-neighbour with DTW works from **3–5 examples per sign**, "trains" instantly on the phone, and adding a new sign is just a new recording. The trade-off is that it recognises *your* signing best. The natural next step, once there's a dataset recorded by many signers, is a Create ML **hand action classifier** (see below).

## Teaching it the signs

The app doesn't come with signs built in, and I deliberately didn't make any up: a wrong sign would teach you something false. So:

1. **Learn the five signs from a real BISINDO source**, ideally a Deaf teacher or Deaf-led BISINDO classes or videos. BISINDO varies by region, so learn the version used where you are.
2. Open the **Rekam** (record) tab, choose a word, press the red button, and sign it when the 3-2-1 countdown ends. Record each word **5 times** with small variations (slightly different speed and position).
3. Record **Netral** 5 times too: hands at rest, scratching your face, reaching for something.
4. Go back to **Latihan** (practice). Once every word has at least 3 recordings, practice unlocks.

Recordings are saved on the phone (`Application Support/sign-samples.json`).

## Running it

Requirements: Xcode 26 or later and an iPhone running iOS 18 or later. The Simulator has no camera, but it does show a debug button that walks through the flow.

```bash
brew install xcodegen      # once
xcodegen generate          # creates Isyarat.xcodeproj from project.yml
open Isyarat.xcodeproj
```

In Xcode, select the **Isyarat** target, go to *Signing & Capabilities*, choose your Team, then pick your iPhone and press Run.

Tests (classifier, DTW, resampling, features):

```bash
xcodebuild test -project Isyarat.xcodeproj -scheme Isyarat -destination 'platform=iOS Simulator,name=<your simulator>'
```

## Project layout

```
Isyarat/
  Camera/HandTracker.swift        camera + Vision hand pose and face detection
  Camera/CameraPreview.swift      full-screen selfie preview
  Recognition/SignFeatures.swift  frame → feature vector, resampling
  Recognition/SignClassifier.swift nearest-neighbour + DTW, rejection thresholds
  Recognition/SignLibrary.swift   recorded examples, saved as JSON
  Session/SessionModel.swift      practice and record logic
  Model/Lesson.swift              the sentence and its five signs
  Views/                          SwiftUI: practice panel, record panel, overlay, completion
IsyaratTests/                     unit tests for the recognition code
```

## Limitations and next steps

- **Signer-dependent:** it recognises the person who recorded the examples best. To make it work for anyone: collect clips from many signers, train a Create ML *Hand Action Classifier*, and swap it in behind the same `predict` call.
- **Hands and face only:** BISINDO also uses facial expression and mouth movement, which this version ignores.
- **More lessons:** the sentence lives in `Lesson.swift`, so adding lessons (numbers, family, daily phrases) is mostly content work.
- **Build it with the Deaf community:** have Deaf signers check the signs and the feedback. That's the difference between a demo and a useful learning tool.
