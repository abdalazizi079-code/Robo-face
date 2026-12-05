# ESP32 wiring diagram

```text
                 +---------------------------+
                 |           ESP32           |
                 |                           |
 PAN servo SIG --+ GPIO18                    |
 TILT servo SIG -+ GPIO19                    |
 IR receiver OUT + GPIO27                    |
                 | GND ----------------------+----------+
                 +---------------------------+          |
                                                        |
 External regulated 5–6 V supply                        |
   +V  ------------------------------------+             |
   GND ------------------------------------+-------------+
                                            |             |
                                      +-----+-----+  +----+------+
                                      | PAN servo |  | TILT servo|
                                      | V+  GND   |  | V+  GND   |
                                      +-----------+  +-----------+

 IR receiver:
   OUT -> GPIO27
   GND -> ESP32 GND
   VCC -> module-rated supply (check module; many accept 3.3–5 V)
```

- Tie external servo-supply ground to ESP32 ground.
- Do not connect servo V+ to the ESP32 3.3 V rail.
- Confirm the servo's rated voltage and stall current before selecting the supply.
- Put a bulk capacitor near the servo connectors; size it based on the servo supply and wiring.
- Keep servo power wiring separate from signal wiring where practical.
- Check signal voltage compatibility; ESP32 GPIO is 3.3 V logic.


## Bluetooth LE configuration

- Advertised device name: `ROBO-FACE-ESP32`
- GATT service UUID: `7b6e0001-7a5b-4d3c-9e21-6a8f0b120001`
- Command/notification characteristic UUID: `7b6e0002-7a5b-4d3c-9e21-6a8f0b120001`
- Phone writes JSON commands to the characteristic; the ESP32 sends IR events as notifications on the same characteristic.
- Keep the UUIDs identical in the firmware and `lib/services/ble_robot_service.dart`.
