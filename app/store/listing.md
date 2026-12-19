# Hindreel on the Microsoft Store

Everything to paste into Partner Center. Images are made by the build in `data\store\listing\`.

## 1. Product identity

Partner Center, Product management, Product identity. Copy the three values into `app\store\identity.json`:

| Partner Center | identity.json |
|---|---|
| Package/Identity/Name | `name` |
| Package/Identity/Publisher | `publisher` |
| Package/Properties/PublisherDisplayName | `publisherDisplayName` |

Then build:

```
powershell -ExecutionPolicy Bypass -File app\store\build-store.ps1
```

Upload `data\store\Hindreel-<version>.msix` in Packages. Leave it unsigned: the Store signs it.

## 2. Pricing and availability

- Price: Free
- Markets: all
- Visibility: Public (or Private audience first for a test install)

## 3. Properties

- Category: Photo & video. Subcategory: none
- Privacy policy: https://novafox.fr/privacy/
- Website: https://novafox.fr/apps/hindreel/
- Support contact: https://novafox.fr/contact/
- System requirements: Windows 10 version 2004 or later, 64 bit, DirectX 11 graphics
- Product declarations: none of the boxes apply

## 4. Age ratings

Answer the questionnaire like this. Expected result: 3+ / Everyone.

- Category: Utility, productivity, communication or other
- Does the app let users interact or exchange content: No
- Does the app share the user's location: No
- Does the app allow digital purchases: No
- Is the app a web browser or search engine: No
- Does the app show unrestricted internet content: No

## 5. Store listing, English (United States)

**Description**

Something great just happened on your screen? Press a shortcut and the last seconds become a video clip.

Hindreel keeps the last seconds of your screen and sound in memory, light enough to leave running all day. Press one of your shortcuts and that moment is saved as an MP4 in the folder you choose. Nothing is recorded to disk until you ask.

Make as many shortcuts as you like, each with its own length: 15 seconds, 30 seconds, 2 minutes. Pick the screen, the quality and the frame rate, add your microphone, and set a volume for each. Hindreel uses your graphics card to encode when it can, so games keep their frame rate.

Free, no account, no ads. Your clips never leave your PC.

**What's new in this version**

Choose which apps are recorded: leave your music or chat out of your clips. Sharper taskbar icon and smoother list hover.

**Product features**

- Save the last seconds of your screen with one shortcut
- Several shortcuts, each with its own clip length
- PC sound and microphone, each with its own volume, mixed or on separate tracks
- Leave chosen apps out of your clips, like your music (Windows 11)
- Hardware encoding on NVIDIA, AMD and Intel graphics, with a CPU fallback
- Choose the screen, resolution, frame rate and quality
- Clips list with previews, play, show in folder and delete
- Starts with Windows if you want, waits quietly in the tray
- English and French, light, dark or system theme

**Screenshots**: `screenshot-1.png`, `screenshot-2.png`, `screenshot-3.png` (1600 x 900)

**Store logo (1:1)**: `store-logo-300.png`

**Short description**: Save the last seconds of your screen with one shortcut.

**Search terms**: replay, clip, screen recorder, instant replay, game clip, record screen, capture

**Copyright**: © 2026 NovaFox

**Additional license terms**: Includes FFmpeg (GPL), built by gyan.dev. Source: https://ffmpeg.org/download.html

## 6. Store listing, French (France)

**Description**

Un beau moment vient de passer à l'écran ? Un raccourci, et les dernières secondes deviennent un clip vidéo.

Hindreel garde en mémoire les dernières secondes de votre écran et du son, assez léger pour tourner toute la journée. Appuyez sur un de vos raccourcis et ce moment est enregistré en MP4 dans le dossier de votre choix. Rien n'est écrit sur le disque tant que vous ne le demandez pas.

Créez autant de raccourcis que vous voulez, chacun avec sa durée : 15 secondes, 30 secondes, 2 minutes. Choisissez l'écran, la qualité et les images par seconde, ajoutez votre micro et réglez le volume de chacun. Hindreel utilise votre carte graphique pour encoder quand c'est possible, pour que vos jeux restent fluides.

Gratuit, sans compte, sans publicité. Vos clips ne quittent jamais votre PC.

**Nouveautés de cette version**

Choisissez les applis enregistrées : laissez votre musique ou vos appels hors de vos clips. Icône de barre des tâches plus nette et survol de liste plus doux.

**Fonctionnalités**

- Enregistrez les dernières secondes de votre écran avec un raccourci
- Plusieurs raccourcis, chacun avec sa durée de clip
- Son du PC et micro, chacun avec son volume, mélangés ou sur des pistes séparées
- Laissez certaines applis hors de vos clips, comme votre musique (Windows 11)
- Encodage matériel sur cartes NVIDIA, AMD et Intel, avec repli sur le processeur
- Choix de l'écran, de la résolution, des images par seconde et de la qualité
- Liste des clips avec aperçus, lecture, ouverture du dossier et suppression
- Démarre avec Windows si vous voulez, attend discrètement dans la zone de notification
- Anglais et français, thème clair, sombre ou système

**Description courte** : Enregistrez les dernières secondes de votre écran avec un raccourci.

**Mots clés** : replay, clip, enregistreur d'écran, capture, jeu, enregistrer l'écran

## 7. Submission options, Notes for certification

Paste this in "Notes for certification":

Hindreel is a desktop (Win32) app packaged as MSIX. It needs runFullTrust because it captures the screen with the Desktop Duplication API, records PC sound and the microphone with WASAPI, and registers global keyboard shortcuts. To test: start Hindreel, wait a few seconds, then press Ctrl+Alt+F7. A 30 second clip is saved to Videos\Hindreel and appears in the Home tab. The bundled FFmpeg (GPL, from gyan.dev) is run as a separate process to encode the video. The app makes no network requests. Start with Windows uses the windows.startupTask extension and is off by default.

**Restricted capability justification (runFullTrust)**: Hindreel is a Win32 desktop app. It needs full trust for screen capture with the Desktop Duplication API, audio capture with WASAPI, global hotkeys and running the bundled FFmpeg encoder.
