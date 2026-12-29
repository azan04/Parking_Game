# Parking Ground Prototype

A Godot 4.8 prototype using `VehicleBody3D` and the built-in Jolt 3D physics engine. The test pad, sedan, cones, and markings are procedural placeholder geometry.

## Run

1. Open PowerShell in `C:\Users\moham\Documents\Parking_Game`.
2. Launch the project:

   ```powershell
   .\Godot_v4.8-stable_win64.exe --path .
   ```

   Or open the editor with `.\Godot_v4.8-stable_win64.exe --editor --path .` and press **F6** to run the main scene.

## Controls

| Action | Keyboard / mouse | Xbox-layout controller |
| --- | --- | --- |
| Steer | A / D | Left stick |
| Throttle | W | RT |
| Brake | S | LT |
| Handbrake | Space | A |
| Shift down / up | Q / E | LB / RB |
| Look | Captured mouse | Right stick |
| Change camera | C | Y |
| Capture / release mouse | Left click / Esc | — |

Gears step in order **P → R → N → D** with E / RB; Q / LB steps the other way. From the starting P gear, press E once for R or three times for D. D and R provide automatic creep when the throttle is released. The HUD shows the selected gear, speed, camera, and mouse state.

Press **F3** to toggle the debug overlay, which displays local acceleration, shaped driver inputs, and per-wheel tyre grip. Vehicle, steering, input, and camera tuning is centralized in [vehicle_tuning.tres](./vehicle_tuning.tres); edit its exported fields in the Godot Inspector. Controller deadzones are applied there before response curves and pedal/steering smoothing. Grip transfer is a lightweight approximation driven by measured longitudinal and lateral acceleration.

The **C / Y** camera cycle selects chase, cockpit, and top-down views. Mouse look is active while the mouse is captured, and the right stick controls look in every view. Camera movement uses a swept collision volume so the view stays in front of walls and other physics geometry.

## Smoke test

Run the headless behavior checks from the same project folder:

```powershell
.\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/smoke_test.gd
```

The test checks Jolt configuration, the assigned tuning resource, debug overlay toggle, pedal deadzone, acceleration load transfer, gear changes, Ackermann steering, throttle and engine braking, service/parking/hand brakes, D/R creep, neutral behavior, camera cycling and look input, and camera collision.

## Manual test

1. Start the project and wait for the sedan to settle in P.
2. Press E three times to select D; release the controls briefly and confirm the sedan creeps forward.
3. Use W and A/D (or RT and the left stick) to drive and steer through the cones.
4. Release W to feel engine braking, then use S or LT to stop; press Space or controller A to test the handbrake.
5. Select R with Q twice from D, then check reverse creep and throttle. Select N with Q once and confirm it coasts without engine force.
6. Cycle chase, cockpit, and top-down cameras with C or controller Y. Click to capture the mouse for camera look, and press Esc to release it.
7. With a controller connected, repeat using the analog triggers and sticks and the listed LB/RB/A/Y buttons.
8. Press F3 and confirm local acceleration, driver inputs, and individual tyre-slip values update while driving.
