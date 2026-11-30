# DEUS EX CODE – Asset Development Rules

## Project Identity
- Game: DEUS EX CODE – CODE OF GODS
- Engine: Godot 4.7.2
- Language: GDScript
- Game Type: 2D Isometric RTS + RPG
- Initial Faction: DEUS
- Art Style: Sci-Fi, inspired by classic RTS games.

## Art Direction
- DEUS colors: Blue, White, Dark Steel.
- Maintain consistent isometric camera angle.
- Maintain consistent lighting and proportions.
- Buildings and units must look like they belong to the same faction.
- All game sprites must use real transparent backgrounds.
- Preferred format: PNG with Alpha channel.

## Asset Management
- Keep original source images unchanged.
- Store originals separately from processed assets.
- Use descriptive English filenames.
- Never overwrite existing assets without approval.
- Do not use one image containing multiple buildings as independent sprites.
- Do not stretch sprites disproportionately.
- Preserve aspect ratio.
- Check transparency before importing.
- Do not remove dark details by automatically deleting black pixels.

## Folder Structure
- `assets/originals/deus/`
- `assets/processed/deus/buildings/`
- `assets/processed/deus/units/`
- `assets/processed/deus/vehicles/`
- `assets/processed/deus/effects/`
- `assets/processed/deus/icons/`
- `assets/environment/terrain/`
- `assets/environment/roads/`
- `assets/environment/props/`
- `assets/ui/`
- `scenes/buildings/`
- `scenes/units/`
- `scenes/battlefield/`
- `scripts/`
- `data/`

## Godot Integration
- Use Godot 4.7.2 compatible resources.
- Use res:// paths.
- Use Sprite2D for static sprites.
- Use AnimatedSprite2D or SpriteFrames for animations when needed.
- Use TileMapLayer for terrain tiles.
- Keep gameplay logic separate from visual assets.
- Configure texture import settings appropriately.

## Safety Rules
- Inspect the project before editing.
- Never delete project files.
- Never modify project.godot without approval.
- Never execute flutter clean, Godot cache deletion,
  or other destructive cleanup commands.
- Never overwrite existing scripts or scenes without approval.
- Do not install packages or plugins without approval.
- Explain proposed changes before applying them.

## Workflow
1. Inspect.
2. Report findings.
3. Propose changes.
4. Wait for approval.
5. Apply changes.
6. Test in Godot.
7. Report modified files and test results.
