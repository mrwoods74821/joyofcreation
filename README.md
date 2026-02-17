# Joy of Creation - Development Roadmap

## Project Overview
A custom Garry's Mod gamemode recreating the mechanics of "The Joy of Creation".

## Core Mechanics
- [x] **Free Roam (Room Restricted)**: Player can move freely but is confined to the room.
    - [x] Standard WASD movement.
- [x] **Interaction System**:
    - [x] **Use Key (+USE)**: Pressing the use key on specific objects triggers automatic actions.
    - [x] **Doors**: Pressing use automatically opens the door and toggles the flashlight on/off (Flash).
    - [ ] **Cupcakes**: Pressing use on cupcakes automatically flashes them to make them go away.
- [x] **Camera System**: Interactive 3D2D TV monitor for room surveillance.
    - [x] 3D2D HUD with telemetry (PAN/TILT), F-stop, ISO, and battery status.
    - [x] Motorized panning and tilting via mouse movement.
    - [x] Zoom control via mouse wheel.
    - [x] Navigation buttons for switching between Center, Left, and Right room views.
    - [x] Virtual HUD cursor for interaction.
    - [x] Per-camera position memory and session persistence.
    - [x] Immersive analog transitions (Static bursts, gray signal loss, switch sounds).
    - [x] Randomized initial camera on first use.
    - [x] View angle persistence when exiting the monitor.
- [x] **Phone Call System**: Synchronized tutorial audio and 3D2D skip interface.
- [x] **Custom Playermodel**: Custom playermodel with custom animations using XDR as a base.
- [x] **Dynamic Ambience**: Changes based on game progress (number of Freddy flashes).
- [ ] **Keyhole System**: Ability to look through door keyholes before opening them to find if Bonnie or Foxy are present. Using this takes away precious time.
- [ ] **Post-Flash Evolution**: After flashing Freddy 12 times, animatronics transform into their 'Fallen' counterparts with entirely new mechanics.
- [ ] **Final Boss - Creation**: The ultimate challenge involves surviving against a single animatronic named Creation after the Fallen phase.
- [ ] **Red Anxiety State (9-12 Flashes)**:
    - [ ] **9th Flash**: Player's screen turns red.
    - [ ] **9 to 12 Flashes**: Screen shakiness increases and heartbeat sound grows louder with each flash.
- [ ] **Sanity System**: Affected by Golden Freddy.
    - [ ] **Phantasmagoric Hallucinations**: Variants of Freddy and Foxy will appear like ghosts, following players.
- [ ] **Multiplayer Support**:
    - [x] Cooperative gameplay survive together.
    - [ ] **Scaling Difficulty**: Difficulty increases dynamically for every additional player.
    - [ ] **Spectator System**:
        - [ ] Players joining mid-game are forced into spectator mode until the next round starts.
        - [ ] **Spectator UI**: Provides live statistics on game progression (e.g., Freddy flashes, sanity levels).
    - [x] **Anti-Cheat**: Chatbox and Voice Chat are disabled gamemode-wide to prevent coordination/cheating between spectators and active players.


## Animatronic Logic & AI

### Ignited Freddy
- [x] **Spawn**: Left, Center, or Right Door.
- [x] **Mechanic**: Must be flashed 12 times to win.
- [x] **Interaction**: Opening the door will flash him.
- [x] **Fail State**: If on cameras and not flashed in time:
    - [x] Power failure occurs (Lights Out).
    - [x] Freddy appears behind the center doors and forces them open (Interaction locked).
    - [x] Freddy stands still and plays music box audio.
    - [x] Between the start and end of the music, Freddy begins chasing and kills the player.

### Ignited Bonnie
- [x] **Spawn**: Left, Center, or Right Door.
- [x] **Mechanic**: **Do not** look at him.
    - [x] If seen on camera: Bonnie will punch, causing a camera malfunction for 10 seconds.
    - [x] He will eventually leave if ignored.
- [x] **Fail State**: Opening the door while he is there results in simulated death (Lose).

### Ignited Foxy
- [x] **Spawn**: Left, Center, or Right Door.
- [x] **Mechanic**: Look at him from the TV to make him go away.
- [x] **Fail State**: Opening the door while he is there results in simulated death (Lose).

### Ignited Chica
- [ ] **Spawn**: Wall (slow).
- [ ] **Mechanic**: Find cupcakes to make her go away.
- [ ] **Fail State**: Reaching the player results in simulated death (Lose).

### Ignited Golden Freddy
- [ ] **Phase 1: Anxiety (Normal Mode)**
    - [ ] **Spawn**: Anywhere in the room during the **Red Anxiety State** (9-12 Flashes).
    - [ ] **Mechanic**: Staring at him decreases player sanity.
    - [ ] **Fail State**: If sanity is depleted, Golden Freddy kills the player.
- [ ] **Phase 2: The Final Hunt (Post-Creation)**
    - [ ] **Spawn**: Behind doors (Left, Center, Right).
    - [ ] **Mechanic**: Does **not** appear on cameras.
    - [ ] **Keyhole System**: Players must look through door keyholes to find him.
    - [ ] **Interaction**: Must be flashed **6 times** to trigger the final win.
    - [ ] **Fail State**: If ignored for too long, he enters and ends the run.

### Fallen Animatronics
- [ ] **Endo B "Angel"**:
    - [ ] Appears in the room with players.
    - [ ] **Mechanic**: Only moves when not being looked at.
- [ ] **Endo R "Blue"**:
    - [ ] Approaches from any of the three doors.
    - [ ] **Mechanic**: Players must hide and be out of its line of sight before it enters. Eventually leaves if hidden.
- [ ] **Endo F "Red"**:
    - [ ] Identical mechanic to Endo R "Blue".
- [ ] **Endo C "Mouth"**:
    - [ ] Appears in the room temporarily.
    - [ ] **Mechanic**: Anyone who gets too close dies. Disappears after a set time.

### The Final Boss: Creation
- [ ] **Atmosphere**: The building is burning; players must survive long enough for it to burn down.
- [ ] **Mechanic**: "Sit and survive" gameplay centered on the cameras.
- [ ] **Digital Flash**: Brand new camera mechanic used to force Creation back from the doors.
- [ ] **Progression**: Creation moves through 3 positions per door. If he passes Position 3, he enters and kills the player.
- [ ] **Win Condition (Post-Creation)**: To actually win, players must find and flash Golden Freddy **6 times**.
- [ ] **Golden Freddy Mechanic**: He does NOT appear on cameras. Players must use the **Keyhole System** to find him behind doors.

## Win/Loss Conditions
- [ ] **Win**: Successfully survive all phases (Freddy, Fallen Phase, and Creation) and flash Golden Freddy 6 times.
- [ ] **Lose**:
    - [ ] Freddy capturing the player after power failure.
    - [ ] Opening the door for Foxy or Bonnie.
    - [ ] Chica reaching the player.
    - [ ] Sanity depletion by Golden Freddy.
    - [ ] Dying to the Fallen.
    - [ ] Creation reaching the player.

## UI & Feedback
- [x] **Main Menu**: 3D2D UI on a computer screen prop.
    - [x] Buttons: PLAY, SETTINGS, EXTRAS (Unlockable), DISCONNECT.
    - [ ] **EXTRAS**: Special menu unlocked after completing the game.
- [ ] **Flash Counter**: Clock UI on an in-game prop that counts down from 12 (showing flashes remaining).
- [x] Visual cues for animatronics.
- [x] Sound cues for movement and warnings.
- [x] **Realistic Viewbob**: Emphasizes each step to simulate realistic movement.
- [x] **Custom Pause Menu**: Replaces default ESC menu with custom UI, static background, and fading music.
- [ ] **Hallucinations**: Flashing visual hallucinations and sounds when staring at Golden Freddy for too long.
- [ ] **Dynamic Vignette**: Changes transparency based on situation; turns red when sanity is low.

## Extras (Post-Game Content)
- [ ] **Menu Music Options**: Select different tracks for the main menu.
- [ ] **Model Viewer**: View high-quality models of the animatronics.
- [ ] **New Game Modes**:
    - [ ] **Survival Run Mode**: Speedrun the normal survival mode within a time limit.
    - [ ] **Hard Mode**: Normal survival with significantly increased difficulty.
    - [ ] **Endless Mode**: Survive as long as possible in survival mode.
    - [ ] **Horror Attraction**: Set in Fazbear's Fright; burn the building down while evading Springtrap.
    - [ ] **Horror Attraction Run Mode**: Speedrun the Horror Attraction mode.
    - [ ] **Horror Attraction Hard Mode**: Increased difficulty for the Horror Attraction.

## Bugs to Fix
- [x] Make movement sounds only play on the specific camera its happening on
- [x] Fix door slam happening during the flash
- [x] Fix being able to move during door sequences
- [x] Fix cameras pos and ang not being saved when you close them
- [x] Fix Freddy not being flashed when you open the door
- [x] Fix pause menu not muting all sounds
- [x] Fix pause menu causing phone call to stop
- [x] Fix being able to look around while still being frozen during door sequence
- [x] Fix NPCs lights facing upward instead of forward
- [x] Fix main menu NPCs not having lights enabled
- [x] Fix Foxy not being detected when looked at
- [x] Fix animatronics spawning on Freddy in position 3
- [x] Fix foxy and bonnie spawning in the same spot
- [x] Fix Freddy laughing when he disappears
- [x] Fix freddy's eyes not being turned on during power outage
- [x] Fix lights not turning off when power goes out
- [x] Fix volumetric lighting not updating in cameras
- [x] Fix camera static staying during power outage
- [x] Fix freddy not despawning during power outage
- [x] Fix freddy's lights flicker not synced
- [x] Fix Freddy's movement and erratic teleporting
- [x] Fix animatronics moving when being looked at from an open door
- [x] Fix Freddy not on cooldown after flash retreat
- [ ] Fix snapping camera after using doors, flashlight, cameras
- [x] Fix Freddy's light_dynamic not flickering during music box
- [ ] Fix spawning facing the wrong direction (should be center)
- [x] Fix Freddy not moving when chasing
- [x] Fix freddy not following navmesh
- [x] Fix Freddy teleporting when chasing instead of running normally
- [x] Fix Bonnie & Foxy not moving when chasing
- [X] Fix animatronics not doing forced animations
- [x] Fix Bonnie and Foxy not reacting to being looked at
- [x] Fix getting kicked off cameras when bonnie breaks it
- [x] Fix NPCs idle animations
- [x] Fix jumpscare perspective
- [x] Fix chase animations
- [x] Fix NPCs getting stuck on left door