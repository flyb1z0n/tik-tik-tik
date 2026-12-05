# tik-tik-tik Slate: DIY Build Design

> Exported copy of the [design doc](https://claude.ai/artifact/9XgfWHr86HZQxsRENwZxtN) on 2026-12-05. The online doc is the working version; re-export this file when it changes.

## Overview

We build one Slate prototype from off-the-shelf parts: a Seeed XIAO ESP32-C3, a 2.9 in black-and-white e-paper panel, three buttons and a piezo, in a 3D-printed case of about 96 × 60 × 13 mm. It runs the same timer as the macOS app: seven presets (5, 10, 15, 30, 45, 50, 60 min), start, pause, reset and a chime at zero.

The two looks the user picked come from the case and the software, not from different electronics:

- **Noir**: carbon-look black case, screen drawn light-on-dark.
- **Spectra**: white case with a red GO tab and red stand, screen drawn dark-on-light.

**Key constraint.** Three-colour (black/white/red) e-paper only does full refreshes, about 15 s each with flashing, so it cannot tick every second. v1 uses a black-and-white panel with partial refresh and gets the red from printed parts. A true red screen stays an option for a minutes-only variant.

**Goals**

- Seconds update with no visible flashing; one full refresh on every mode change, matching the mockup.
- Runs a full work week per charge, recharges from any USB-C charger, and keeps running while plugged in.
- Buildable with a soldering iron, a 3D printer and the Arduino IDE.

**Non-goals for v1**

- Syncing with the macOS app over Wi-Fi or Bluetooth.
- Credit-card thickness (6 mm). The printed case is realistically 12 to 15 mm.
- A custom PCB. v1 is hand-wired; a PCB comes after the design settles.

The design mockups are on the [hardware concepts page](https://claude.ai/artifact/FvyV4j19afFnxR71hPWK3Q) (concept 04) and the [Slate variations page](https://claude.ai/artifact/5odZCychhWBsZ9xHAYQfsx) (Noir and Spectra).

## System schema

The XIAO drives the panel over SPI, reads three buttons and the battery, and plays the chime. Every part runs at 3.3 V from the XIAO's regulator, and the XIAO charges the LiPo from USB-C.

```mermaid
flowchart LR
    USB[USB-C 5 V] --> XIAO
    LIPO[LiPo 3.7 V<br/>300-500 mAh] <-->|BAT pads, charges| XIAO
    XIAO[Seeed XIAO ESP32-C3<br/>3.3 V regulator + charger]
    XIAO -->|SPI: SCK D8, MOSI D10<br/>CS D7, DC D6, RST D0| EPD[Waveshare 2.9 in<br/>e-paper, b/w V2]
    EPD -->|BUSY D5| XIAO
    SET[SET tab] -->|D1, wake| XIAO
    GO[GO tab] -->|D3, wake| XIAO
    RST[RST tab] -->|D9| XIAO
    XIAO -->|D4 PWM via 100 Ω| PIEZO[Passive piezo]
    LIPO -->|220k / 220k divider| XIAO
```

Only D0 to D3 (GPIO2 to GPIO5) can wake the ESP32-C3 from deep sleep, so SET and GO sit there. RST uses D9, which is also the board's BOOT button.

### Wiring table

| Signal | XIAO pin | GPIO | Goes to | Notes |
| --- | --- | --- | --- | --- |
| 3V3 | 3V3 | — | Panel VCC | Panel and logic share the 3.3 V rail |
| GND | GND | — | Panel, buttons, piezo, divider | One common ground |
| SCK | D8 | GPIO8 | Panel CLK | Strapping pin; safe as SPI clock |
| MOSI | D10 | GPIO10 | Panel DIN | The panel is write-only, so no MISO |
| CS | D7 | GPIO20 | Panel CS |  |
| DC | D6 | GPIO21 | Panel DC |  |
| Panel RST | D0 | GPIO2 | Panel RST | Strapping pin; must read high at boot (check the module has a pull-up) |
| BUSY | D5 | GPIO7 | Panel BUSY | Kept off GPIO9 so the panel can't force download mode at boot |
| SET tab | D1 | GPIO3 | Switch to GND | Internal pull-up; wakes from deep sleep |
| GO tab | D3 | GPIO5 | Switch to GND | Internal pull-up; wakes from deep sleep |
| RST tab | D9 | GPIO9 | Switch to GND | Same pin as BOOT; don't hold it while plugging in |
| Buzzer | D4 | GPIO6 | Piezo via 100 Ω | PWM tone |
| Battery sense | D2 | GPIO4 | 220 kΩ / 220 kΩ divider midpoint | ADC reads half the cell voltage; add 100 nF to GND |
| BAT+ / BAT− | Pads under the board | — | LiPo | Charger is on the board |

Pin map, strapping pins and wake pins come from Seeed's [XIAO ESP32-C3 wiki](https://wiki.seeedstudio.com/XIAO_ESP32C3_Getting_Started/).

## Bill of materials

These are the parts for the final portable build, about $30 to $45. If you build the Uno bench prototype first, the panel, buzzer and resistor are already bought, so this list adds about $15 to $25. Prices are approximate retail figures from memory, not quotes; check them when ordering.

| Part | Qty | Pick | Approx. price | Details |
| --- | --- | --- | --- | --- |
| Microcontroller | 1 | Seeed XIAO ESP32-C3 | $5 | [Seeed wiki](https://wiki.seeedstudio.com/XIAO_ESP32C3_Getting_Started/) |
| Display | 1 | Waveshare 2.9 in e-Paper Module, b/w (V2, SSD1680) | $15 to $20 | [Waveshare wiki](https://www.waveshare.com/wiki/2.9inch_e-Paper_Module) |
| Buttons | 3 | Side-actuated (right-angle) tactile switch | $1 | Pressed by the printed tabs on the top edge |
| Buzzer | 1 | Passive piezo, 12 mm, 3 V | $1 | Passive, so PWM can play the two-note chime |
| Battery | 1 | Flat LiPo 3.7 V, 300 to 500 mAh (for example a 402535 cell, about 4 × 25 × 35 mm) | $5 | Solder to BAT+ / BAT− pads under the XIAO |
| Resistors | 3 | 2 × 220 kΩ, 1 × 100 Ω | <$1 | Battery divider and buzzer series resistor |
| Capacitor | 1 | 100 nF ceramic | <$1 | Steadies the battery reading |
| Power switch | 1 | Mini slide switch on BAT+ (optional) | <$1 | Cuts the 44 µA sleep drain for storage; must be on to charge |
| Fasteners | 4 + 4 | M2 heat-set inserts, M2 × 6 mm screws | $2 | Hold the back to the front shell |
| Stand magnets | 2 | 6 × 2 mm neodymium (optional) | $1 | Snap-shut kickstand |
| Wire | 1 m | 30 AWG silicone hook-up wire | $1 | Hand wiring inside the case |
| Filament | — | Noir: black PLA-CF. Spectra: white PLA + red PLA | $3 of plastic | See Enclosure |

**Red-screen option.** Swap in the [Waveshare 2.9 in e-Paper Module (B)](<https://www.waveshare.com/wiki/2.9inch_e-Paper_Module_(B)>) (black/white/red). It needs a full refresh for every change, so pair it with the minutes-only firmware mode.

**Easier all-in-one option.** The [LilyGO T5 2.13 in](https://github.com/Xinyuan-LilyGO/LilyGo-T5-Epaper-Series) has an ESP32, a 2.13 in panel, a 500 mA LiPo charger and about 30 µA deep sleep on one board. Only the buttons and buzzer need wiring, but the screen is smaller and the case gets thicker.

**Tools.** Soldering iron, flush cutters, multimeter, a 3D printer (0.4 mm nozzle) and a USB-C cable.

## Uno bench prototype

Before the portable build, the screen, buttons, chime and timer logic get proven on an Arduino Uno on a breadboard, powered over USB. The e-paper module, buzzer and resistor move straight into the final build, and most of the sketch carries over. This stage does not test the battery, sleep, charging or the case.

### Prototype parts

About $25 to $30 if you already own an Uno, $35 to $55 if you buy one. Prices are approximate.

| Part | Qty | Pick | Approx. price | Reused in final build |
| --- | --- | --- | --- | --- |
| Microcontroller | 1 | Arduino Uno R3, or Uno R4 Minima if buying new | $25 genuine, $10 clone; $0 if you own one | No |
| Display | 1 | Waveshare 2.9 in e-Paper Module, b/w (V2), the version with the small driver board | $15 to $20 | Yes, same part as the final parts list |
| Breadboard | 1 | 830-point solderless breadboard | $5 | No |
| Jumper wires | 1 kit | Male–male and male–female Dupont jumpers | $3 | No |
| Buttons | 3 | 6 × 6 mm through-hole tactile switches | $1 | No; the case uses side-actuated switches |
| Buzzer | 1 | Passive piezo, 12 mm, 3 V | $1 | Yes |
| Resistor | 1 | 100 Ω | <$1 | Yes |
| USB cable | 1 | USB-B for the R3, USB-C for the R4 | — | Yes (R4) |

The R3 has 2 KB of RAM, less than one screen image (about 4.7 KB), so GxEPD2 draws the screen in strips. That works but is slower. The R4 Minima has 32 KB of RAM and holds the whole screen.

### Prototype wiring

| Signal | Uno pin | Notes |
| --- | --- | --- |
| Panel VCC | 5V | The driver board shifts 5 V signals down to the panel's 3.3 V; check the board is marked 3.3V/5V before powering it |
| Panel GND | GND | One common ground for panel, buttons and buzzer |
| Panel DIN | D11 | Hardware SPI MOSI |
| Panel CLK | D13 | Hardware SPI clock |
| Panel CS | D10 |  |
| Panel DC | D8 |  |
| Panel RST | D9 |  |
| Panel BUSY | D7 | The six panel pins follow GxEPD2's suggested Uno wiring |
| SET button | D2 | Switch to GND, internal pull-up |
| GO button | D3 | Switch to GND, internal pull-up |
| RST button | D4 | Switch to GND, internal pull-up |
| Buzzer | D5 | Through the 100 Ω resistor; tone() plays the chime |

### Prototype firmware

- Same panel class (GxEPD2_290_T94_V2). On the R3 it gets a page buffer of a few dozen rows and draws with firstPage() / nextPage().
- timer, dotfont and display are shared with the final sketch. Only a pins header and the power module change; the Uno build has no sleep and keeps time with millis().
- Check the compile size: GxEPD2, Adafruit GFX and the sketch have to fit the R3's 32 KB of flash.

What it proves: the timer rules, the screen layout, how partial refresh and ghosting look, button feel and the chime. What it leaves for the XIAO: battery life, sleep and wake, charging, and fit in the case.

## Firmware design

The firmware is an Arduino sketch for the ESP32-C3. It ports the app's timer logic as it is and adds e-paper drawing, buttons and sleep. Libraries: the [Arduino-ESP32 core](https://github.com/espressif/arduino-esp32), [GxEPD2](https://github.com/ZinggJM/GxEPD2) with Adafruit GFX. GxEPD2 added the Waveshare 2.9 in b/w V2 panel with partial update in version 1.3.6, as driver class `GxEPD2_290_T94_V2`.

### Timer logic

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> running: GO
    running --> paused: GO
    paused --> running: GO
    running --> done: time reaches 0
    done --> idle: GO or RST
    running --> idle: RST
    paused --> idle: RST
    idle --> idle: SET (next preset)
```

The rules match [TimerModel.swift](https://github.com/flyb1z0n/tik-tik-tik/blob/main/Sources/TikTikTik/TimerModel.swift): presets 5, 10, 15, 30, 45, 50 and 60 min, 15 min by default, and time left computed from an end timestamp rather than by counting ticks. A SET press while the timer is locked blinks the RST label on screen, as the app blinks “reset”.

### Screen layout (296 × 128, landscape)

- Top line: state on the left (READY, RUNNING, PAUSED, TIME UP) and the preset on the right, in a 9 px font.
- Middle: MM:SS in the 5 × 7 dot font copied from [DotFont.swift](https://github.com/flyb1z0n/tik-tik-tik/blob/main/Sources/TikTikTik/DotFont.swift). Each dot is a 9 px square on an 11 px grid, so the clock is about 259 × 77 px.
- Below it: 20 progress squares that empty as time passes.
- Bottom line: the seven presets, the chosen one drawn inverted.
- Noir draws white on black; Spectra draws black on white. It's one build flag.

### Refresh strategy

| Event | Update | Why |
| --- | --- | --- |
| Each second while running | Partial window over the clock and progress row | Fast, no flashing |
| Start, pause, reset, preset change | One full refresh | Clears ghosting; matches the “flash on mode change” in the mockup |
| Every 60 partial updates | One full refresh | Ghost cleanup; tune by eye, Noir likely needs it more often |
| Time up | Clock area inverts once a second, partial | Visible without sound |
| Red-panel build (option) | Full refresh once a minute, minutes only | That panel has no partial refresh |

### Power states

- **Running:** light sleep between seconds, woken by the 1 s timer or a button. RAM state stays intact.
- **Idle or paused for 30 s:** deep sleep. The screen keeps showing the time with no power. Remaining time and state are kept in RTC memory (`RTC_DATA_ATTR`).
- **Wake:** SET or GO pulls GPIO3 or GPIO5 low.
- **Time up:** the chime plays three times, then repeats every 10 s for one minute, then the device sleeps on the TIME UP screen.

### Code layout

| File | Holds |
| --- | --- |
| `tiktiktik.ino` | Setup, main loop, wiring of the modules below |
| `timer.h/.cpp` | State machine and presets, ported from TimerModel |
| `dotfont.h` | Digit and colon glyphs from DotFont.swift |
| `display.h/.cpp` | Layout, partial and full refresh, Noir/Spectra flag |
| `buttons.h/.cpp` | Debounce (30 ms), press events |
| `power.h/.cpp` | Light and deep sleep, wake sources, battery reading |
| `chime.h/.cpp` | Two-note bell on the piezo |

## Enclosure design

The case is two printed shells, about 96 × 60 × 13 mm with 5 mm corner radii, joined by four M2 screws. Final outer size depends on the measured panel module; design it parametric so the numbers update.

### Layer stack (front to back)

| Layer | Thickness | Notes |
| --- | --- | --- |
| Front wall and bezel | 1.2 mm | Lip overlaps the panel edge by 1.5 mm |
| E-paper module | Measure | Raw panels are about 1 mm; module boards add more |
| Clearance | 0.5 mm | Room for wires behind the panel |
| Electronics bay | 4.5 mm | LiPo (about 4 mm) and XIAO (about 3.5 mm) side by side, not stacked |
| Back wall | 1.2 mm | Holds the stand hinge and buzzer grille |

### Parts of the case

- **Front shell:** window, bezel, four bosses for M2 heat-set inserts, and guide slots for the three tabs on the top edge.
- **Back shell:** battery bay, a cradle for the XIAO with the USB-C port facing a side cutout, a 4-slot buzzer grille, and the stand hinge.
- **Tabs:** three printed caps that slide in their slots and press side-actuated switches soldered to a small perfboard strip. Aim for about 0.5 mm of travel.
- **Stand:** a fold-out leg on a hinge pinned with a piece of 1.75 mm filament. A 6 × 2 mm magnet holds it shut. It leans the device back about 15 to 20°.
- **Panel mount:** printed clips or thin double-sided tape on the panel's back, never on its face.

### Finishes

| Look | Body | Accents | Screen |
| --- | --- | --- | --- |
| Noir | Black PLA-CF (matte, hides layer lines); optional 0.3 mm carbon-fibre sheet glued to the back | Dark grey tabs, stand in grey PETG or a steel strip | Light dots on black |
| Spectra | White PLA | Red GO tab and red stand; SET and RST in light grey | Black dots on white |

### Print settings

- 0.2 mm layers; 0.12 mm for the front shell to smooth curves.
- 3 walls, 20% infill.
- Print the front shell face-down for a clean, even front.
- 0.2 mm clearance for sliding parts (tabs, hinge), 0.4 mm around the panel pocket.
- PLA-CF is abrasive: use a hardened steel nozzle.
- CAD in Onshape, Fusion or OpenSCAD, driven by the measured part sizes.

## Power budget

A 400 mAh cell should last about two weeks of normal office use, which meets the one-work-week goal with margin. Only the 44 µA deep-sleep figure comes from Seeed's spec; the other currents are estimates to replace with measurements.

Assumed use: timers running 5 hours a day, 5 days a week; asleep the rest of the time.

| State | Average current | Hours per week | Charge per week |
| --- | --- | --- | --- |
| Running, screen updates every second | about 8 mA (estimate: 0.35 s awake at about 18 mA plus the panel refresh, then light sleep) | 25 | about 200 mAh |
| Asleep (idle, paused, overnight) | about 55 µA (44 µA board + about 8 µA battery divider + panel standby) | 143 | about 8 mAh |
| **Total** |  | 168 | **about 210 mAh** |

What that means per cell: 300 mAh lasts about 1.4 weeks, 400 mAh about 1.9 weeks, 500 mAh about 2.4 weeks.

**Levers if it falls short**

- Show minutes only until the last minute, then switch to seconds. Running current drops below about 1 mA and battery life goes to months.
- Run the CPU at 80 MHz; it spends most of its awake time waiting for the panel.
- Raise the divider to 2 × 1 MΩ to cut its 8 µA to about 2 µA.

**Measure:** a USB-C power meter for charging and active current; a uCurrent-style meter or a multimeter on the µA range for sleep.

### Charging

You charge it through the USB-C port on the XIAO, which faces a cutout in the side of the case. The board's built-in charger handles the LiPo, so no extra charging parts are needed.

| Item | Design |
| --- | --- |
| Port | The XIAO's own USB-C, reached through the side cutout; the same cable flashes new firmware |
| Charger | On the XIAO: 380 mA fast charge, 40 mA trickle, stops at full |
| Time to full | About 1.5 hours for a 400 mAh cell (estimate) |
| Use while charging | Yes: the timer runs on USB power while the cell charges |
| Battery level | Read from the D2 divider; a battery icon in the screen's top line, and a rising voltage shows as CHARGING |
| Low battery | Below 3.5 V the top line shows LOW BAT. Below 3.3 V it draws CHARGE ME and sleeps; e-ink keeps the message with no power |
| Power switch | If fitted, it sits between the cell and BAT+, so it must be on for the cell to charge |

**Later option: wireless charging.** A Qi receiver coil glued inside the back can feed the XIAO's 5 V input so the device charges on a desk pad. It adds about 1 to 2 mm of thickness and is out of scope for v1.

Two open questions for charging: whether the XIAO's charge LED can be seen through a light pipe in the case, and whether to add a direct USB-detect line (no spare pin is left in the current wiring).

## Build plan

Five milestones, each ending in something you can hold or run:

1. **Breadboard:** Uno, panel, three buttons and the buzzer on a breadboard (see Uno bench prototype). The timer counts down with partial refresh.
2. **Power:** move the sketch to the XIAO, then add the LiPo and battery reading. Sleep and wake work; currents measured against the budget.
3. **Fit test:** measure the real parts, print a quick draft of the shells and a tab test coupon, and fix the fits.
4. **Assembly:** hand-wire into the final shells, Noir or Spectra finish, stand fitted.
5. **Daily use:** a week on the desk. Note battery life, ghosting and timing drift, then decide on a PCB.

### Risks

| Risk | Effect | Mitigation |
| --- | --- | --- |
| Panel RST on strapping pin GPIO2 reads low at power-on | Board won't boot | Add a 10 kΩ pull-up to 3V3, or swap RST and battery sense |
| Light-sleep timing drifts | A 60 min timer ends early or late | Compare a full 60 min run against a phone; stay awake for the last minute if drift is over 2 s |
| Ghosting on the light-on-dark Noir screen | Faint old digits | Full refresh more often than every 60 updates |
| Tabs bind or feel mushy | Missed presses | Print the tab coupon in milestone 3; adjust clearance in 0.05 mm steps |
| Battery life below one week | Daily charging | Minutes-only mode until the last minute |
| LiPo damaged by the hinge or a screw | Swelling, fire risk | Use a cell with a protection circuit; keep the bay clear of screws and the hinge |

### Open questions

- [ ] Exact size and thickness of the panel module board (measure on arrival).
- [ ] Does the module pull its RST line high at power-on?
- [ ] Seconds all the time, or minutes until the last minute?
- [ ] Build Noir or Spectra first?
- [ ] Sync with the macOS app over Wi-Fi in a later version?

## Sources

- [Seeed XIAO ESP32-C3 wiki](https://wiki.seeedstudio.com/XIAO_ESP32C3_Getting_Started/): pin map, strapping pins, wake pins, charger, sleep current, size.
- [GxEPD2](https://github.com/ZinggJM/GxEPD2): panel support, `GxEPD2_290_T94_V2` partial update.
- [Waveshare 2.9 in e-Paper Module](https://www.waveshare.com/wiki/2.9inch_e-Paper_Module) and [module (B)](<https://www.waveshare.com/wiki/2.9inch_e-Paper_Module_(B)>): manuals and wiring guides.
- [LilyGO T5 e-paper series](https://github.com/Xinyuan-LilyGO/LilyGo-T5-Epaper-Series): all-in-one board option.
- [tik-tik-tik repo](https://github.com/flyb1z0n/tik-tik-tik): TimerModel.swift and DotFont.swift to port.
- Design mockups: [hardware concepts](https://claude.ai/artifact/FvyV4j19afFnxR71hPWK3Q), [Slate variations](https://claude.ai/artifact/5odZCychhWBsZ9xHAYQfsx).
