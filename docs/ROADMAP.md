# Implementation roadmap

## Stage 1 — face + voice
- Included: landscape immersive UI, expressive eye painter, clock, manual text input, push-to-talk speech recognition, TTS, local name storage, local command routing, Claude-compatible server.
- Verify the device has Arabic and English speech services installed.
- Current voice capture is push-to-talk, not a hotword listener.

## Stage 2 — ESP32 head movement
- Add `flutter_blue_plus` and a BLE GATT service with a writable command characteristic and notify characteristic.
- Send one newline-terminated JSON object per command.
- Map parsed LLM action tags to pan/tilt commands.
- Add a Wi-Fi WebSocket transport as fallback.
- Calibrate servo center, direction, hard stops and speed before mounting the phone.

## Stage 3 — IR remote
- Replace placeholder IR codes with values captured from the actual remote.
- Forward firmware JSON events over BLE notifications.
- Map number keys to screen changes; OK to wake/sleep; mute to voice toggle.

## Stage 4 — camera vision and tracking
- Add `camera` and `google_mlkit_face_detection`.
- Request camera permission at runtime.
- Run face detection on throttled frames (e.g. 8–12 FPS initially).
- Normalize face center to [-1, +1] in x/y.
- Apply bounded PID corrections and send pan/tilt targets at a controlled rate.
- Add a deadband to prevent servo jitter.
- Only enable tracking after the phone is firmly secured and servo limits are tested.
