# Co-Pro Light

A minimalist desktop calendar and home sensor monitor powered by an **ESP32** and a **4.2" e-paper display**, housed in a parametric, support-free 3D-printed PLA enclosure.

<img src="images/coprolight%202.jpeg" alt="Co-Pro Light front view" width="350">

## Features
- **Monthly Calendar View:** ISO 8601 week numbers, highlighted current day, custom visual markers for operational tags, and upcoming events list.
- **Home Sensor View:** fetches and displays plain-text sensor readings over local HTTP.
- **Single Rear Button:**
  - *Short press:* toggles between Calendar and Sensor views.
  - *Long press (> 1 s):* forces a full refresh of the current month.
- **Automatic Local Time (CET/CEST):** synced via NTP with built-in daylight saving calculation.
- **Support-Free 3D Case:** 2-piece OpenSCAD enclosure with hidden bottom-mounted M3 screws and a 45° anti-parallax display bezel.

## Bill of Materials (BOM)
- ESP32 DevKit on a 400-point breadboard
- WeAct Studio 4.2" Black/White E-paper Module (`400×300`, `GDEY042T81`)
- 1× `12×12 mm` tactile push button with round cap
- 2× `M3×10 mm` or `M3×12 mm` screws (bottom lid mounting)
- USB power cable

## Wiring (ESP32)
| Signal | ESP32 Pin |
|---|---|
| E-paper `CS` | `GPIO 5` |
| E-paper `DC` | `GPIO 17` |
| E-paper `RST` | `GPIO 16` |
| E-paper `BUSY` | `GPIO 4` |
| E-paper `SCL / CLK` | `GPIO 18` |
| E-paper `SDA / MOSI` | `GPIO 23` |
| Rear Button | `GPIO 21` → `GND` |

## Firmware Setup
1. Open `firmware/co_pro_light.ino` in the Arduino IDE.
2. Install the required libraries via Library Manager: `GxEPD2`, `Adafruit GFX`, `Time` (`TimeLib`), and `NTPClient`.
3. Fill in your `SSID`, `PASSWORD`, and local URLs for `sensors.txt` and `calendar.txt`.
4. Select your ESP32 board and upload.

### Calendar File Format (`calendar.txt`)
Plain text, one entry per line (`DD/MM` or `DD/MM/YY` followed by event text or tag):
```text
03/12 Dentist appointment
05/12/26 dayoff
```

## 3D Printed Enclosure (`case/`)
The parametric `case/copro_light_case.scad` file includes dedicated print and test modes (`print_shell`, `print_lid`, `test_bezel`, `test_button`). Ready-to-print STL files are in `case/stl/`.

- **Material:** PLA (4 wall loops, 15% Gyroid infill)
- **Supports:** Disabled for both parts
- **Main shell (`shell.stl`):** printed face-down on the build plate (no brim required)
- **Rear lid (`lid.stl`):** printed lying on its side (**5 mm outer brim** recommended)
- **Assembly:** display and rear tactile switch are secured with hot glue; the lid hooks at the top and fastens from underneath with 2× M3 screws.

<img src="images/coprolight%204.jpeg" alt="Co-Pro Light rear view" width="350">

## License
MIT
