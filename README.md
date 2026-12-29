# Multi-Storey Parking Game

A Godot 4.8 parking game using `VehicleBody3D` and Jolt physics. It uses the supplied Oldsmobile Cutlass model, including its original wheel meshes, for the player and parked cars while retaining the game's four physics wheel nodes. ambientCG PBR asphalt/concrete/metal textures cover the procedural two-level garage, and a Poly Haven garage HDRI provides ambient lighting. The garage layout, ramps, pillars, kerbs, marked bays, and HUD remain generated at runtime.

The garage has an HDRI sky, a shadow-casting key light, one-shot reflection probes, and baked indirect lighting. Since the layouts are generated at runtime and their meshes need no UV2, each layout uses `VoxelGI.bake()` after its static geometry is assembled. This requires the desktop **Forward+** renderer; the project uses half-resolution GI and the exported **Garage Voxel GI Subdivision** defaults to 64 cells to limit GPU cost. Low disables VoxelGI, while Balanced and High bake a layout the first time it is visited in that run. `LightmapGI` is not used because it is editor-only and does not support these runtime-generated primitive meshes.

The quality setting in **Pause → Settings** offers Low, Balanced, and High presets for render scale, MSAA, shadow atlas size, directional shadow splits, and shadow distance; values can be tuned in the scene script's exported **Visuals** properties. Reflection probes complement the baked indirect light with cached reflections.

Third-party assets and their licenses are listed in [CREDITS.md](./CREDITS.md).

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
| Capture mouse / pause | Left click / Esc | B pauses / resumes |

## Parking challenges

The HUD buttons or **1 / 2 / 3** select forward, reverse, and parallel parking. **R** restarts the current challenge, **N** advances to the next one, and **F** enters free-roam; the buttons provide the same actions. There is no timer. To succeed, the whole car must fit inside the highlighted bay, be aligned within the exported tolerance, be fully stopped, and be in **P**. Completion and the selected challenge are saved in `user://parking_progress.cfg`.

Garage impacts briefly show the other object and the estimated collision position in the HUD, with a red marker at that location. The driving and camera controls above continue to work in challenges and free-roam.

Gears step in order **P → R → N → D** with E / RB; Q / LB steps the other way. From the starting P gear, press E once for R or three times for D. D and R provide automatic creep when the throttle is released. The HUD shows the selected gear, speed, camera, and mouse state.

Press **F3** to toggle the debug overlay, which displays local acceleration, shaped driver inputs, and per-wheel tyre grip. Vehicle, steering, input, and camera tuning is centralized in [vehicle_tuning.tres](./vehicle_tuning.tres); edit its exported fields in the Godot Inspector. Controller deadzones are applied there before response curves and pedal/steering smoothing. Grip transfer is a lightweight approximation driven by measured longitudinal and lateral acceleration.

The **C / Y** camera cycle selects chase, cockpit, and top-down views. Mouse look is active while the mouse is captured, and the right stick controls look in every view. Camera movement uses a swept collision volume so the view stays in front of walls and other physics geometry. Low-resolution left/right mirror feeds stay visible on the HUD; the rear camera appears while Reverse is selected. Parking sensors beep when an obstacle is close in Drive or Reverse, with faster beeps as the distance closes.

Press **Esc** or controller **B** to pause. The pause menu and settings work with mouse clicks or controller focus navigation. Settings include master volume, mouse-look sensitivity, impact vibration, and control rebinding for keyboard keys, mouse buttons, controller buttons, and analog axes. Rebindings and settings are saved in `user://parking_settings.cfg`; resume restores mouse capture if it was active before pausing. The vibration setting applies to supported connected controllers.

## Smoke test

Run the headless behavior checks from the same project folder:

```powershell
.\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/smoke_test.gd
.\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/parking_hud_test.gd
.\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/parking_challenge_test.gd
.\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/parking_visuals_test.gd
```

The tests cover vehicle behavior, HUD camera feeds, pause/settings menus, parking sensors and beeps, persistent control rebinding, garage challenges, saved challenge progress, and imported visuals, materials, lighting, reflections, and quality presets.

## Manual test

1. Start the project, choose Forward, and drive into the highlighted bay.
2. Stop fully inside the marked lines, select P, and confirm the success status. Restart and confirm the challenge resets.
3. Use Next or select Reverse, drive backward into its bay, stop, and select P.
4. Select Parallel and maneuver into the side-facing bay; confirm the success criteria also apply there.
5. Enter free-roam and drive between the lower level and upper level using the ramps. Check the walls, kerbs, pillars, and parked cars for collisions.
6. Cause a gentle collision and confirm the HUD reports an object and position and a red marker appears at the estimated impact location.
7. Restart the game and confirm completed challenges remain recorded. There is no countdown timer.
8. Cycle chase, cockpit, and top-down cameras with C or controller Y. Click to capture the mouse for camera look, and press Esc to release it.
9. With a controller connected, repeat using the analog triggers and sticks and the listed LB/RB/A/Y buttons. Press F3 to check the debug overlay.
10. Pause with Esc or controller B, navigate to Settings using both mouse and controller, adjust volume/sensitivity, toggle vibration, and rebind a keyboard, mouse, controller-button, and analog-axis input.
11. Drive close to a wall in D and R to check the proximity beeps and confirm the reverse camera appears only in R. Cause a collision with a controller connected and confirm impact vibration can be toggled in Settings.
