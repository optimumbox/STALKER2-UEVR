STALKER 2 in VR with eye-tracked quad views, now built on [letmein-vr's STALKER 2 VR mod](https://github.com/letmein-vr/STALKER2-UEVR) 3.4.

## How to play
1. Download **Stalker2VR_QuadViews_Launcher.exe** below. Everything is inside it.
2. Turn on your headset, run it and press **Play in VR**.
3. In the game's graphics settings, choose DLSS or FSR and turn frame generation **off**.

Updating: run the new launcher once. Your options are kept.

## Fixed in this update
- **Quad views now draw two views in one go on every PC.** The mod needs Microsoft's shader compiler (`dxcompiler.dll`) for that, and the releases before did not contain it. It only worked on PCs with the Windows SDK. Without it every shared draw went to the graphics card twice. If you played an earlier quad views release, please update.
- With only an old Windows SDK installed, the old compiler could be picked up, which can crash. The mod now uses its own.

Nothing else has changed since 3.4-quadviews.1.

## What is new since 3.2.1
- **Everything from the main mod up to 3.4.** Your own body and legs in IK Arms mode with your items on the suit, silencers, sights and launchers fitted by hand, the fire mode switch worked by hand, the knife at your left hip, menus that open in front of you, and more. See the [main mod's releases](https://github.com/letmein-vr/STALKER2-UEVR/releases).
- **Index controllers: the weapon wheel is on the right trackpad.** Press and hold it; the left trigger no longer opens the wheel. Choose by moving your hand or with the left thumbstick. If touching the trackpad is your D-pad shift, that still works. How hard you have to press is in the options menu (**How hard to press the trackpad**). Other controllers keep the left trigger.
- **Works with OFXR-Bridge 0.5.1**, the normal version, with quad views. With its Auto mode and 1x allowed, frames are only generated while the game can not reach your headset's rate by itself.
- **Scopes and binoculars:** no more milky veil, and the picture in the lens moves at full speed.
- **Tablet, food and medicine** no longer look doubled with Frame Warp.
- **Fewer stutters:** the world loads in smaller steps while you walk, and the scripts do less work per frame.

## Quad views
- Full quality where you look, Balanced around it. If the game is set lower than Balanced, the edges use the game's setting. On by default.
- The views share draw calls, culling, shadows and lighting work instead of doing it again for each view.
- Optional: **Quad Views: Frame Warp** in the UEVR menu, for more speed. It can show small artifacts.

## Good to know
- The trackpad wheel is new and has not been tried in a headset yet. If it does not open, the left trigger should still do it; please report it.
- Tested on an RTX 4090 only. AMD and Intel cards are untested.
- Without eye tracking the sharp area stays in the middle.
- Restart the game after switching between DLSS and FSR.
- Steam version of the game, Windows 10 or 11.
- The launcher is not signed, so Windows may warn about it, and an antivirus program may object because it loads the mod into the game.
- Source of the UEVR build: [optimumbox/UEVR, branch stalker2-quad-views](https://github.com/optimumbox/UEVR/tree/stalker2-quad-views).

Credits: letmein-vr and contributors for the mod, praydog for UEVR, and LTSharpe, whose Oblivion Remastered Performance Fix showed the upload memory fault.
