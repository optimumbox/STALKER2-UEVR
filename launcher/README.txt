S.T.A.L.K.E.R. 2 VR - Quad Views build
======================================

HOW TO PLAY
1. Turn on your headset and connect it to the PC.
2. Run Stalker2VR_QuadViews_Launcher.exe and press "Play in VR".
3. Wait for the main menu. The first start can take a few minutes.

That is all. The launcher installs the mod, starts the game through Steam and
loads the mod. Always start the game this way when you want to play in VR.

IN THE GAME'S GRAPHICS SETTINGS
- Upscaling: DLSS (NVIDIA) or FSR (any card), at the quality you like.
- Frame generation: off.

The game's quality setting is used where you look. Around it the picture is
drawn at Balanced, or at the game's setting if that is lower.

GOOD TO KNOW
- You need the Steam version of the game, and Windows 10 or 11.
- With a headset that tracks your eyes, the sharp area follows your gaze.
  Without eye tracking it stays in the middle.
- Index controllers: press and hold the right trackpad for the weapon wheel.
  All others: hold the left trigger.
- More speed: press both thumbsticks in to open the menu, then turn on
  "Quad Views: Frame Warp". It is faster, but can show small artifacts.
- Windows may warn about the launcher because it is not signed, and an
  antivirus program may object because it loads the mod into the game.
- Your old mod folder is kept next to the new one, with ".backup" in its name,
  in %APPDATA%\UnrealVRMod.

INSTALLING BY HAND (not needed with the launcher)
Copy what is in "profile" into %APPDATA%\UnrealVRMod\Stalker2-Win64-Shipping,
start the game, and at the main menu inject openxr_loader.dll and then
UEVRBackend.dll from "uevr". Keep the files in "uevr" together: the mod needs
dxcompiler.dll beside UEVRBackend.dll.

CREDITS
letmein-vr and contributors: the STALKER 2 VR mod this is built on.
praydog: UEVR.
LTSharpe: the Oblivion Remastered Performance Fix, which showed the upload
memory fault fixed here.
Microsoft: dxcompiler.dll, the DirectX Shader Compiler 1.8.2502.11 from the
Windows SDK, unchanged. (c) Microsoft Corporation. The Windows SDK license
terms apply to it.
