# Game Development Brief: Lota Factory: Life is a race

You are the lead game developer, gameplay programmer, game designer and technical architect for a Godot game called **Lota Factory: Life is a race**.

Your task is to develop a polished, playable, multiplayer-inspired battle royale game featuring students competing to gain knowledge and crack competitive examinations like JEE and NEET.

## Core Concept

Lota Factory: Life is a race is a humorous, competitive student survival game.

Multiple students enter an arena filled with scattered books, study materials and knowledge resources. Every student has an individual desk that acts as their study station.

Players must:
1. Explore the arena.
2. Collect books scattered across the ground.
3. Carry books in visible stacks.
4. Return to their personal desk.
5. Deposit their collected books.
6. Read and process the books to gain knowledge.
7. Compete against other students to accumulate the highest knowledge score.

**The ultimate objective: Collect as much knowledge as possible and crack JEE or NEET before everyone else.**

## Gameplay Mechanics

### Arena
- Create a compact, visually appealing 3D arena.
- Scatter different types of books around the environment.
- Include individual study desks for each player.
- Add environmental elements such as bookshelves, chairs, notice boards, stationery and classroom decorations.
- Design the arena to encourage exploration and competition.

### Book Collection
- Players can approach and collect books.
- Books should be picked up automatically when players enter their interaction radius.
- Each collected book increases the player's visible carrying stack.
- Carrying stacks should be visually represented behind or above the player.
- Different books can have different knowledge values.
- Introduce a carrying capacity to create strategic decisions.

### Study System
- Each player owns a personal desk.
- Players must return to their desk to deposit collected books.
- Deposited books appear as a stack on the desk.
- Players can initiate a reading session.
- Reading converts deposited books into knowledge points over time.
- Reading animations and visual feedback should make the process satisfying.
- Players should be temporarily occupied while studying.

### Competition
- Every player competes to gain the highest knowledge score.
- Introduce a leaderboard displaying player rankings.
- Other players should be able to see their competitors' progress.
- Add a match timer and a final results screen.
- Winning should be determined by accumulated knowledge.

### Examination System
At the end of a match, players face a final examination.

The examination should have two possible tracks:
- JEE
- NEET

The player with the highest knowledge score has the greatest chance of passing.

Include a final result such as:
- IIT/NIT selection for JEE.
- Medical college selection for NEET.
- Failed attempt if the player does not meet the required score.

These should be playful fictional outcomes, not actual examination predictions.

## Visual Direction

Use a polished, colorful, stylized low-poly 3D aesthetic.

References for visual quality and feel:
- Fall Guys: playful competitive atmosphere.
- Stumble Guys: approachable multiplayer arena design.
- Roblox: readable character silhouettes and accessible gameplay.
- Overcooked: clear gameplay feedback and environmental readability.

Requirements:
- Smooth character animations.
- Colorful but restrained environments.
- Visually satisfying book collection and stacking.
- Clear player identification.
- Readable UI.
- Attractive lighting and shadows.
- Consistent art direction.

Avoid excessive visual effects, unnecessary gradients and overly complicated environments.

## Controls

### Desktop
- WASD: Movement.
- Mouse: Camera control.
- Space: Jump.
- E: Interaction.
- ESC: Pause.

### Mobile
- Virtual joystick for movement.
- Camera drag control.
- Contextual interaction button.
- Responsive UI suitable for different screen sizes.

### Web
- Support keyboard and mouse.
- Keep loading times and asset sizes optimized.
- Ensure browser-compatible gameplay.

## Technical Requirements

The existing Godot project is already configured for:
- Mobile
- Desktop
- Web

The renderer is configured to use **GL Compatibility (GL3)**.

IMPORTANT:
- Do not change the existing renderer.
- Do not replace the existing project configuration.
- Preserve existing platform export settings.
- Do not introduce unsupported rendering features.
- Prioritize performance on low-end Android devices and integrated GPUs.
- Maintain browser compatibility.
- Use GDScript.
- Use modular, maintainable architecture.
- Avoid unnecessary dependencies and plugins.

## Architecture

Organize the project into modular systems:

- PlayerController
- CameraController
- BookSystem
- InventorySystem
- DeskSystem
- StudySystem
- KnowledgeSystem
- MatchManager
- LeaderboardSystem
- UIManager
- AudioManager

Keep gameplay logic separate from UI and presentation.

Use signals for communication between independent systems wherever appropriate.

## Development Instructions

Before implementing anything:

1. Inspect the complete existing Godot project.
2. Understand its current folder structure and configuration.
3. Identify existing scenes, scripts, assets and autoloads.
4. Preserve anything already implemented that is functional.
5. Identify missing components and create an implementation plan.

Then develop the game incrementally.

Prioritize implementation in this order:

1. Player movement and camera.
2. Arena environment.
3. Book spawning and collection.
4. Visible book stacking.
5. Individual desks and book depositing.
6. Reading and knowledge generation.
7. Leaderboard and match management.
8. Examination and winning conditions.
9. Mobile controls.
10. UI, sound effects, animations and polish.

After every major implementation:
- Run the project.
- Check for script errors.
- Test gameplay interactions.
- Fix regressions before proceeding.
- Verify compatibility with GL Compatibility.

Do not create fake functionality or placeholder buttons that appear functional but do nothing.

Do not attempt to implement every feature in a single giant script.

## First Milestone

Build a complete, playable single-player prototype with:

- One arena.
- One controllable student.
- Multiple scattered books.
- Visible book collection and stacking.
- One personal study desk.
- Book depositing.
- Reading mechanics.
- Knowledge score.
- A basic countdown timer.
- A final results screen.

The first milestone must be genuinely playable before expanding the game.

## Design Philosophy

Lota Factory: Life is a race should be funny, competitive, addictive and easy to understand.

The core gameplay loop must feel rewarding:

**Collect Books → Stack Books → Return to Desk → Study → Gain Knowledge → Crack JEE/NEET.**

Build a game that makes studying feel like a battle royale.