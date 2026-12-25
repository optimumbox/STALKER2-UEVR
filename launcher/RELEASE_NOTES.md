STALKER 2 in VR with eye-tracked quad views, built on [letmein-vr's STALKER 2 VR mod](https://github.com/letmein-vr/STALKER2-UEVR) 3.2.1.

## How to play
1. Download **Stalker2VR_QuadViews_Launcher.exe** below. Everything is inside it.
2. Turn on your headset, run it and press **Play in VR**.
3. In the game's graphics settings, choose DLSS or FSR and turn frame generation **off**.

## What is new
- **Quad views, on by default.** Full quality where you look, Balanced around it. If the game is set lower than Balanced, the edges use the game's setting.
- **Single-pass drawing.** The views share draw calls, culling, shadows and lighting work, instead of doing it again for each view.
- **DLSS and FSR** both work with quad views.
- **Use things by hand.** Put a hand near something and press the grip or X.
- **Gun alignment** for real rifle stocks, left trigger holds the off-hand grip, and shots follow the sights.
- **Real recoil.** The gun kicks in your hands with each shot, more for heavier guns, and your view stays still.
- **No idle animation on the gun.** The game's breathing and sway are gone, so the gun only moves when you move it.
- No camera shake while sprinting, and a flashlight that switches with one squeeze.
- Fewer stutters while walking: the game no longer throws away and remakes its upload memory, and people out of view update less often. Everyone you can see keeps full animation.
- Hands are in the right place when no weapon is out.
- Optional: **Quad Views: Frame Warp** in the UEVR menu, for more speed. It can show small artifacts.

## Good to know
- Tested on an RTX 4090 only. FSR was tested on that card; AMD and Intel cards are untested.
- Eye tracking uses the headset's OpenXR eye tracking. That part has not been tried on a real headset without an add-on yet. Without eye tracking the sharp area stays in the middle.
- Restart the game after switching between DLSS and FSR.
- Steam version of the game, Windows 10 or 11.
- The launcher is not signed, so Windows may warn about it, and an antivirus program may object because it loads the mod into the game.

Credits: letmein-vr and contributors for the mod, praydog for UEVR, and LTSharpe, whose Oblivion Remastered Performance Fix showed the upload memory fault.
