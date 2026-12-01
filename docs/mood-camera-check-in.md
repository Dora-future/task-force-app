# Optional Camera Mood Check-in: Implementation Record

## Purpose

Add an optional, user-started camera check-in to the existing Flutter mood screen. It detects a face and checks for a smile cue in one still image. It does not infer sadness, stress, mental health conditions, or the user's actual mood. The user confirms how they feel before the app shows mood support.

## Implementation steps

1. Reviewed the existing mood screen and platform configuration.
2. Added the Flutter `camera` plugin for a live preview and one still capture.
3. Added `google_mlkit_face_detection` with classification enabled. ML Kit performs on-device face detection and exposes an estimated smile probability. The selected version supports the project Dart SDK (3.11) and requires iOS 15.5+.
4. Added an explicit consent dialog before opening the camera, explaining the one-photo behavior, on-device processing, and limits of facial cues.
5. Added `CameraCaptureScreen`: it selects the front camera when available, disables audio, displays a preview, captures only after the user presses the button, runs face detection, and deletes the temporary photo after processing.
6. Reduced the image result to three cues: smile cue detected, no clear smile cue, or no face detected. No clear smile is never treated as a negative mood.
7. For a detected smile, asked the user whether a positive mood fits. The temporary captured image is deleted after analysis. The app only displays positive-mood support after the user confirms. In all other cases, the user can choose their mood manually.
8. Added Android camera permission, iOS camera usage text, and raised the iOS deployment target to 15.5 for the selected ML Kit package.

## Files changed

- `pubspec.yaml`: camera and face-detection dependencies.
- `lib/screens/mood_check_in_screen.dart`: consent, camera launch, and user confirmation flow.
- `lib/screens/camera_capture_screen.dart`: preview, capture, on-device face analysis, and temporary-image cleanup.
- `android/app/src/main/AndroidManifest.xml`: camera permission declaration.
- `ios/Runner/Info.plist`: camera purpose string shown by iOS.
- `ios/Runner.xcodeproj/project.pbxproj`: iOS deployment target set to 15.5.
- `ios/Podfile`: added CocoaPods integration for Flutter plugins and set the iOS target to 15.5.
- `pubspec.lock`: resolved and recorded package versions.

## User-facing copy

Consent prompt: “Task Force will take one photo and check for a smile cue on this device. A facial expression cannot tell your mood. The photo is not sent online and is deleted after the check, and you can cancel at any time.”

Confirmation prompt: “A smile cue was detected. Does feeling positive fit how you feel right now? The camera cannot determine your mood.”

## Limitations and validation

A smile cue is not a reliable mood measurement and can be absent for many reasons. The feature is a prompt for self-report only. Camera and ML Kit support Android and iOS; web is not supported for this face detector. Run `flutter pub get`, `flutter analyze`, and test on a physical Android/iOS device with camera permission granted and denied before treating this feature as validated. Verify that the iOS build uses Xcode 15.3+ and iOS deployment target 15.5+.
