# Robo-Face

A Flutter Android desk-companion robot starter project. The phone is the face/head display; an ESP32 controls a two-axis pan/tilt mount.

## Build sequence

1. **Face + voice (included as the first runnable milestone):** animated green eyes, expression states, Arabic/English speech recognition and TTS, Claude-compatible backend endpoint, local name/preferences, clock/weather/camera screen placeholders, idle sleep/wake.
2. **ESP32 head movement (implemented in this BLE update):** Flutter scans for `ROBO-FACE-ESP32`, connects over BLE GATT, sends newline-terminated JSON pan/tilt/home commands, and receives IR events as BLE notifications. Wi-Fi fallback is intentionally removed for this hardware configuration.
3. **IR remote:** arrow/OK/number/mute events forwarded to the app.
4. **Camera vision and tracking:** camera preview, ML Kit face detection, PID corrections.

The project intentionally keeps later hardware/camera integrations isolated so the first milestone can be built and tested before adding more moving parts.

## Parts list

- Android phone with front camera, microphone, speaker and Bluetooth LE.
- ESP32 development board (ESP32-WROOM-32 recommended).
- 2 × positional servos suitable for the phone mount load (metal-geared servos are preferable; select torque after measuring the phone + cradle).
- Separate regulated 5–6 V servo power supply sized for the servos' stall current.
- IR receiver module (e.g. VS1838B) and compatible IR remote.
- Common ground between ESP32 and servo supply.
- Optional ESP32-CAM if a separate camera/streaming module is desired.
- Pan/tilt bracket and phone cradle.

## Phone mount / 3D-print suggestions

- Use a two-axis pan/tilt bracket: base servo rotates the vertical axis; upper servo tilts the phone cradle.
- Design the phone cradle around the exact phone width and thickness, with soft pads and a safety lip.
- Keep the phone's front camera and microphone unobstructed.
- Put the phone's center of mass close to the tilt axis to reduce servo load.
- Use heat-set inserts or captive nuts for the servo brackets; avoid relying on printed threads for moving joints.
- Print structural parts in PETG or ABS/ASA rather than brittle PLA if the mount will be used continuously.
- Add mechanical end-stops and limit the software range before attaching the phone.
- Never power servos from the ESP32 3.3 V pin or the phone USB port.

## Software setup

### 1. Install prerequisites

- Flutter stable SDK
- Android Studio / Android SDK
- Arduino IDE 2.x (for ESP32 firmware)
- Node.js 20+ (only if using the included sample backend)

Check Flutter:

```bash
flutter doctor
```

### 2. Run the Android app

From this directory (the Android platform folder is a minimal starter manifest):

```bash
flutter create --platforms=android .
flutter pub get
flutter run
```

Open the `android/` folder in Android Studio if you need to configure signing or inspect the manifest.

### 3. Configure Claude securely

The app sends conversation requests to your own backend, not directly to Anthropic. In `lib/config.dart`, set `assistantEndpoint` to your backend URL.

The included sample backend is in `backend/`:

```bash
cd backend
npm install
cp .env.example .env
# Edit .env and add your Anthropic API key
npm start
```

For local Android emulator testing, use `http://10.0.2.2:8787/chat` as the endpoint. For a physical phone, use your computer's LAN IP and ensure both devices are on the same trusted network. For production, use HTTPS and authentication. Do not commit `.env`.

The backend uses Anthropic's Messages API and streams Server-Sent Events to the app. The sample returns the completed assistant text to keep the mobile integration simple; it can be extended to forward token events for true incremental speech playback.

### 4. BLE connection and movement

1. Install the firmware from `esp32/robo_face_esp32.ino` on the ESP32-WROOM-32.
2. Install the Arduino libraries **ESP32Servo**, **ArduinoJson**, and **IRremote**. The ESP32 Arduino core provides the BLE library.
3. Power the ESP32 and open Robo-Face on the Android phone. Grant Bluetooth scan/connect permissions when requested.
4. Tap the Bluetooth icon in the top bar. The app scans for `ROBO-FACE-ESP32` and connects.
5. When connected, use the arrow controls at the bottom to move pan/tilt; the center button returns both axes to 90 degrees. Voice commands “turn left/right” also move the pan axis.
6. The IR remote events are sent back over BLE notifications. Replace the sample IR codes in the firmware with the values from your own remote.

### 5. Voice permissions

The Android manifest includes microphone, Bluetooth, camera and network permissions. Android may still ask at runtime. Speech recognition availability and offline language packs vary by device. Test Arabic and English separately.

## Face / voice test checklist

1. Launch app in landscape/fullscreen. Confirm black screen and two green eyes.
2. Tap the face: it should wake from sleep.
3. Tap the Bluetooth icon and confirm connection to `ROBO-FACE-ESP32`; test the pan/tilt arrows and home button.
3. Wait for a blink; try the expression buttons in the debug drawer.
4. Tap the microphone button and say “Hello Robo” or “مرحبا روبو”.
5. Confirm recognized text appears, a reply is returned by the backend, and Android TTS speaks it.
6. Test “show the time”, “show camera”, “go to sleep”, “turn left”, “turn right”.
7. Enter a name in the profile field and restart the app; the name should remain saved.

## Hardware wiring

| Part | ESP32 pin | Notes |
|---|---:|---|
| Pan servo signal | GPIO 18 | PWM signal wire |
| Tilt servo signal | GPIO 19 | PWM signal wire |
| IR receiver OUT | GPIO 27 | Receiver VCC/GND per module specification |
| Servo supply + | External 5–6 V | Sized for servo stall current |
| Servo supply GND | GND | Join to ESP32 GND |
| ESP32 power | USB / regulated 5 V input | Do not feed servo current through the board |

**Power warning:** servo stall current can be high. Use a separate regulated supply, connect grounds together, and add a suitably sized bulk capacitor near the servo power input. Confirm the servo's voltage and current ratings. Do not connect a 5 V signal to an ESP32 GPIO.

## BLE GATT and JSON protocol

The app and firmware use the following custom BLE service and characteristic UUIDs:

- Service: `7b6e0001-7a5b-4d3c-9e21-6a8f0b120001`
- Command + notification characteristic: `7b6e0002-7a5b-4d3c-9e21-6a8f0b120001`

Phone to ESP32:

```json
{"cmd":"pan","angle":90}
{"cmd":"tilt","angle":45}
{"cmd":"sweep"}
{"cmd":"home"}
```

ESP32 to phone events:

```json
{"event":"ir","key":"left"}
{"event":"ir","key":"ok"}
{"event":"ir","key":"mute"}
```

The firmware advertises a BLE GATT service. The app scans for the device name `ROBO-FACE-ESP32`, then discovers the service and command/notify characteristic. USB Serial remains available for debugging. The BLE UUIDs are documented in `esp32/WIRING.md` and must match the Flutter service.

## IR mapping

- Arrow keys: pan/tilt
- OK: wake/sleep
- 1: Face
- 2: Clock
- 3: Camera
- 4: Weather
- Mute: voice on/off

Remote codes differ by manufacturer. The firmware prints decoded raw values and includes clearly marked placeholders in `handleIrCommand()`. Replace them with the values printed by your remote.

## Safety / limitations

- This is a starter implementation, not a certified consumer product.
- Do not leave a moving phone mount unattended until mechanical limits and stall behavior are tested.
- Face tracking is a later milestone; do not enable automatic tracking until pan/tilt direction, limits and PID gains have been calibrated.
- The project has not yet been compiled on your specific phone or tested with your physical ESP32 and servos; verify BLE connection and motor direction with the phone removed from the mount first.
- Weather screen is a placeholder until a weather provider/API is configured.
- Camera view initially uses the phone camera preview placeholder; camera permissions and the camera package are added in the later milestone.
- Wake-word detection is not always-on in this first milestone. The microphone button starts speech recognition. A true low-power “Hey Robo” wake-word engine is planned as a separate module because Android background microphone restrictions and battery use need careful handling.
