using System.Collections.Generic;

namespace Hindreel
{
    internal static class L
    {
        public static string Lang = "en";

        private static readonly Dictionary<string, string[]> texts = new Dictionary<string, string[]>
        {
            { "tabHome", new[] { "Home", "Accueil" } },
            { "tabShortcuts", new[] { "Shortcuts", "Raccourcis" } },
            { "tabSettings", new[] { "Settings", "Paramètres" } },
            { "tabAbout", new[] { "About", "À propos" } },

            { "stRunning", new[] { "Ready to save", "Prêt à enregistrer" } },
            { "stStarting", new[] { "Starting", "Démarrage" } },
            { "stPaused", new[] { "Paused", "En pause" } },
            { "stNoFfmpeg", new[] { "One more step", "Encore une étape" } },
            { "stFailed", new[] { "Recording stopped", "Enregistrement arrêté" } },
            { "hintRunning", new[] { "Press {0} to save {1}.", "Appuyez sur {0} pour garder {1}." } },
            { "hintRunningNoKey", new[] { "Add a shortcut to save your clips.", "Ajoutez un raccourci pour garder vos clips." } },
            { "hintStarting", new[] { "Getting the screen ready", "Préparation de l'écran" } },
            { "hintPaused", new[] { "Nothing is kept in memory.", "Rien n'est gardé en mémoire." } },
            { "hintNoFfmpeg", new[] { "Hindreel needs FFmpeg to record your screen.", "Hindreel a besoin de FFmpeg pour filmer votre écran." } },
            { "pause", new[] { "Pause", "Pause" } },
            { "resume", new[] { "Resume", "Reprendre" } },
            { "memory", new[] { "In memory: {0}, {1}", "En mémoire : {0}, {1}" } },
            { "encoderGpu", new[] { "Graphics card", "Carte graphique" } },
            { "encoderCpu", new[] { "Processor", "Processeur" } },

            { "ffTitle", new[] { "Get FFmpeg", "Obtenir FFmpeg" } },
            { "ffText", new[] { "Free, about 100 MB, downloaded once from gyan.dev.", "Gratuit, environ 100 Mo, téléchargé une fois depuis gyan.dev." } },
            { "ffDownload", new[] { "Download", "Télécharger" } },
            { "ffPick", new[] { "I have ffmpeg.exe", "J'ai ffmpeg.exe" } },
            { "ffBusy", new[] { "Downloading {0} %", "Téléchargement {0} %" } },
            { "ffError", new[] { "Download failed: {0}", "Échec du téléchargement : {0}" } },
            { "ffBlocked", new[] { "Windows blocked this ffmpeg.exe.", "Windows a bloqué ce ffmpeg.exe." } },

            { "recent", new[] { "Recent clips", "Clips récents" } },
            { "openFolder", new[] { "Open folder", "Ouvrir le dossier" } },
            { "noClips", new[] { "Your clips will appear here.", "Vos clips apparaîtront ici." } },
            { "noClipsHint", new[] { "Press {0} after something great happens.", "Appuyez sur {0} après un bon moment." } },
            { "play", new[] { "Play", "Lire" } },
            { "showInFolder", new[] { "Show in folder", "Afficher dans le dossier" } },
            { "delete", new[] { "Delete", "Supprimer" } },
            { "confirmDeleteClip", new[] { "Send {0} to the Recycle Bin?", "Envoyer {0} à la corbeille ?" } },

            { "shortcuts", new[] { "Shortcuts", "Raccourcis" } },
            { "add", new[] { "Add", "Ajouter" } },
            { "saveLastN", new[] { "Save {0}", "Garder {0}" } },
            { "noKey", new[] { "No key yet", "Pas encore de touche" } },
            { "keyTaken", new[] { "Used by another app", "Utilisé par une autre appli" } },
            { "keepHint", new[] { "Hindreel keeps {0} in memory, the length of your longest shortcut.", "Hindreel garde {0} en mémoire, la durée de votre plus long raccourci." } },
            { "noShortcuts", new[] { "No shortcut yet", "Aucun raccourci" } },
            { "editTitle", new[] { "Shortcut", "Raccourci" } },
            { "newTitle", new[] { "New shortcut", "Nouveau raccourci" } },
            { "length", new[] { "Clip length", "Durée du clip" } },
            { "seconds", new[] { "Seconds", "Secondes" } },
            { "keys", new[] { "Keys", "Touches" } },
            { "keysHint", new[] { "Click, then press the keys.", "Cliquez, puis appuyez sur les touches." } },
            { "save", new[] { "Save", "Enregistrer" } },
            { "cancel", new[] { "Cancel", "Annuler" } },
            { "recording", new[] { "Press keys...", "Appuyez..." } },
            { "addModifier", new[] { "Add Ctrl, Alt or Shift", "Ajoutez Ctrl, Alt ou Maj" } },
            { "none", new[] { "None", "Aucun" } },
            { "keyShift", new[] { "Shift", "Maj" } },
            { "keySpace", new[] { "Space", "Espace" } },
            { "duplicateKey", new[] { "Another shortcut already uses these keys.", "Un autre raccourci utilise déjà ces touches." } },
            { "lengthRange", new[] { "Between 1 and 600 seconds.", "Entre 1 et 600 secondes." } },

            { "secVideo", new[] { "Video", "Vidéo" } },
            { "secAudio", new[] { "Audio", "Audio" } },
            { "secClips", new[] { "Clips", "Clips" } },
            { "secGeneral", new[] { "General", "Général" } },
            { "screen", new[] { "Screen", "Écran" } },
            { "screenN", new[] { "Screen {0}", "Écran {0}" } },
            { "screenMain", new[] { "(main)", "(principal)" } },
            { "fps", new[] { "Frame rate", "Images par seconde" } },
            { "quality", new[] { "Quality", "Qualité" } },
            { "qLow", new[] { "Low", "Basse" } },
            { "qMedium", new[] { "Medium", "Moyenne" } },
            { "qHigh", new[] { "High", "Haute" } },
            { "qMax", new[] { "Max", "Max" } },
            { "resolution", new[] { "Resolution", "Résolution" } },
            { "resNative", new[] { "Native", "Native" } },
            { "resHint", new[] { "Lower resolutions use a bit more processor.", "Les résolutions réduites utilisent un peu plus de processeur." } },
            { "encoder", new[] { "Encoder", "Encodeur" } },
            { "encAuto", new[] { "Auto", "Auto" } },
            { "encHint", new[] { "Now: {0}", "Actuel : {0}" } },
            { "cursor", new[] { "Mouse pointer", "Pointeur de la souris" } },
            { "memoryUse", new[] { "About {0} of memory for {1}.", "Environ {0} de mémoire pour {1}." } },
            { "systemAudio", new[] { "PC sound", "Son du PC" } },
            { "systemAudioHint", new[] { "Games, videos, calls", "Jeux, vidéos, appels" } },
            { "mic", new[] { "Microphone", "Microphone" } },
            { "micHint", new[] { "Your voice", "Votre voix" } },
            { "device", new[] { "Device", "Appareil" } },
            { "defaultDevice", new[] { "Windows default", "Par défaut de Windows" } },
            { "systemVolume", new[] { "PC sound volume", "Volume du son du PC" } },
            { "micVolume", new[] { "Microphone volume", "Volume du microphone" } },
            { "separate", new[] { "Separate tracks", "Pistes séparées" } },
            { "separateHint", new[] { "PC sound and voice on their own tracks, for editing", "Son du PC et voix sur leur propre piste, pour le montage" } },
            { "appSounds", new[] { "App sounds", "Sons des applis" } },
            { "appSoundsAll", new[] { "Every app at its normal volume", "Toutes les applis à leur volume normal" } },
            { "appIsMuted", new[] { "{0} muted", "{0} coupé" } },
            { "appSoundsNeeds", new[] { "Needs Windows 11", "Nécessite Windows 11" } },
            { "appSoundsText", new[] { "Set how loud each app is in your clips, or mute one, like your music. Hindreel remembers it for the next time the app opens.", "Réglez le volume de chaque appli dans vos clips, ou coupez-en une, comme votre musique. Hindreel s'en souvient la prochaine fois que l'appli s'ouvre." } },
            { "appSoundsEmpty", new[] { "No app has made a sound yet. Open the app and play something, then come back here.", "Aucune appli n'a encore fait de son. Ouvrez l'appli et lancez un son, puis revenez ici." } },
            { "playingNow", new[] { "Playing sound now", "Joue du son en ce moment" } },
            { "mutedLabel", new[] { "Muted", "Son coupé" } },
            { "mute", new[] { "Mute", "Couper le son" } },
            { "unmute", new[] { "Unmute", "Remettre le son" } },
            { "adjust", new[] { "Adjust", "Régler" } },
            { "capture", new[] { "Capture", "Capturer" } },
            { "recordingName", new[] { "Recording", "Enregistrement" } },
            { "stRecording", new[] { "Recording {0}", "Enregistrement {0}" } },
            { "stRecPaused", new[] { "Recording paused {0}", "En pause, {0}" } },
            { "hintRecKeys", new[] { "{0} to stop and save, {1} to pause.", "{0} pour arrêter, {1} pour la pause." } },
            { "hintRecPausedKeys", new[] { "{1} to resume, {0} to stop and save.", "{1} pour reprendre, {0} pour arrêter." } },
            { "hintRecStopKey", new[] { "{0} to stop and save.", "{0} pour arrêter et enregistrer." } },
            { "hintRec", new[] { "Stop to save the video in your clip folder.", "Arrêtez pour enregistrer la vidéo dans votre dossier." } },
            { "hintRecPaused", new[] { "Resume when you are ready.", "Reprenez quand vous êtes prêt." } },
            { "recMeta", new[] { "{0} so far, {1}", "{0} pour l'instant, {1}" } },
            { "freeOn", new[] { "{0} free on\u00A0{1}", "{0} libres sur\u00A0{1}" } },
            { "record", new[] { "Record", "Filmer" } },
            { "stop", new[] { "Stop", "Arrêter" } },
            { "startRecording", new[] { "Start recording", "Démarrer l'enregistrement" } },
            { "stopRecording", new[] { "Stop and save the recording", "Arrêter et enregistrer" } },
            { "pauseRecording", new[] { "Pause the recording", "Mettre l'enregistrement en pause" } },
            { "resumeRecording", new[] { "Resume the recording", "Reprendre l'enregistrement" } },
            { "osdRecStarted", new[] { "Recording", "Enregistrement" } },
            { "osdRecPaused", new[] { "Recording paused", "Enregistrement en pause" } },
            { "osdRecResumed", new[] { "Recording resumed", "Enregistrement repris" } },
            { "osdRecSaved", new[] { "Recording saved, {0}", "Enregistrement sauvegardé, {0}" } },
            { "osdRecFailed", new[] { "Recording could not start", "L'enregistrement n'a pas pu démarrer" } },
            { "osdRecStopped", new[] { "Recording stopped", "Enregistrement arrêté" } },
            { "osdRecSpace", new[] { "Recording stopped, {0} is almost full", "Enregistrement arrêté, {0} est presque plein" } },
            { "osdLowSpace", new[] { "Low space on {0}: {1} left", "Peu d'espace sur {0} : il reste {1}" } },
            { "osdRecovered", new[] { "An unfinished recording was saved", "Un enregistrement inachevé a été sauvegardé" } },
            { "errSpace", new[] { "Not enough space on\u00A0{0} ({1} free)", "Pas assez d'espace sur\u00A0{0} ({1} libres)" } },
            { "errJoinKept", new[] { "The video could not be joined, its pieces are in your clip folder", "La vidéo n'a pas pu être assemblée, ses morceaux sont dans votre dossier" } },
            { "action", new[] { "Action", "Action" } },
            { "actClip", new[] { "Save a clip", "Sauver un clip" } },
            { "actRecord", new[] { "Start or stop", "Démarrer ou arrêter" } },
            { "actPause", new[] { "Pause", "Pause" } },
            { "kindRecord", new[] { "Start or stop recording", "Démarrer ou arrêter l'enregistrement" } },
            { "kindPause", new[] { "Pause or resume recording", "Mettre en pause ou reprendre" } },
            { "badgeRec", new[] { "REC", "REC" } },            { "captureScreen", new[] { "Screen", "Écran" } },
            { "countdown", new[] { "Countdown before recording", "Compte à rebours" } },
            { "countdownHint", new[] { "3 seconds before a recording starts or resumes", "3 secondes avant qu'un enregistrement démarre ou reprenne" } },
            { "osdRecIn", new[] { "Recording in {0}", "Enregistrement dans {0}" } },
            { "osdResumeIn", new[] { "Resuming in {0}", "Reprise dans {0}" } },
            { "osdCancelled", new[] { "Recording cancelled", "Enregistrement annulé" } },            { "captureWindow", new[] { "Window", "Fenêtre" } },
            { "osdNotReady", new[] { "The screen is not ready yet", "L'écran n'est pas encore prêt" } },
            { "window", new[] { "Window", "Fenêtre" } },
            { "windowClosed", new[] { "{0} (closed)", "{0} (fermée)" } },
            { "windowClosedHint", new[] { "Closed, the screen is recorded until it opens", "Fermée, l'écran est enregistré en attendant" } },
            { "windowNone", new[] { "Choose a window to record", "Choisissez une fenêtre à enregistrer" } },
            { "noWindows", new[] { "No window open", "Aucune fenêtre ouverte" } },
            { "windowWaiting", new[] { "{0} is closed, recording the screen", "{0} est fermée, enregistrement de l'écran" } },
            { "choose", new[] { "Choose", "Choisir" } },
            { "done", new[] { "Done", "Terminé" } },
            { "folder", new[] { "Folder", "Dossier" } },
            { "change", new[] { "Change", "Changer" } },
            { "pickFolder", new[] { "Where should clips be saved?", "Où enregistrer les clips ?" } },
            { "format", new[] { "Format", "Format" } },
            { "formatHint", new[] { "MP4 plays everywhere, MKV survives crashes better", "MP4 se lit partout, MKV résiste mieux aux plantages" } },
            { "nameAfterApp", new[] { "Name clips after the app", "Nommer les clips d'après l'appli" } },
            { "nameAfterAppHint", new[] { "Like \"Firefox 2026-12-19 14-03-22\"", "Par exemple \"Firefox 2026-12-19 14-03-22\"" } },
            { "sound", new[] { "Sound when saved", "Son à l'enregistrement" } },
            { "message", new[] { "Message when saved", "Message à l'enregistrement" } },
            { "language", new[] { "Language", "Langue" } },
            { "theme", new[] { "Theme", "Thème" } },
            { "themeLight", new[] { "Light", "Clair" } },
            { "themeSystem", new[] { "System", "Système" } },
            { "themeDark", new[] { "Dark", "Sombre" } },
            { "startup", new[] { "Start with Windows", "Démarrer avec Windows" } },
            { "startupHint", new[] { "Ready to save from the moment you sign in", "Prêt dès que vous ouvrez votre session" } },
            { "ffmpeg", new[] { "FFmpeg", "FFmpeg" } },
            { "ffMissing", new[] { "Not found", "Introuvable" } },
            { "logs", new[] { "Logs", "Logs" } },
            { "open", new[] { "Open", "Ouvrir" } },
            { "installTitle", new[] { "Install on this PC", "Installer sur ce PC" } },
            { "installHint", new[] { "Runs from this folder for now", "Lancé depuis ce dossier pour l'instant" } },
            { "install", new[] { "Install", "Installer" } },
            { "uninstallTitle", new[] { "Uninstall Hindreel", "Désinstaller Hindreel" } },
            { "uninstallHint", new[] { "Your clips are kept", "Vos clips sont conservés" } },
            { "uninstall", new[] { "Uninstall", "Désinstaller" } },
            { "uninstallAsk", new[] { "Remove Hindreel from this PC? Your clips in {0} are kept.", "Retirer Hindreel de ce PC ? Vos clips dans {0} sont conservés." } },
            { "uninstallDone", new[] { "Hindreel was removed. Your clips are still in {0}.", "Hindreel a été retiré. Vos clips sont toujours dans {0}." } },

            { "about", new[] { "Saves what just happened on your screen. Press a shortcut and the last seconds become a clip.", "Garde ce qui vient de se passer à l'écran. Un raccourci, et les dernières secondes deviennent un clip." } },
            { "versionLabel", new[] { "Version {0}", "Version {0}" } },
            { "novaSub", new[] { "More apps and games on novafox.fr", "Plus d'applis et de jeux sur novafox.fr" } },
            { "ffCredit", new[] { "Records with FFmpeg, free software under the GPL.", "Enregistre avec FFmpeg, logiciel libre sous licence GPL." } },

            { "menuOpen", new[] { "Open Hindreel", "Ouvrir Hindreel" } },
            { "menuSave", new[] { "Save {0}", "Garder {0}" } },
            { "menuFolder", new[] { "Open clips folder", "Ouvrir le dossier des clips" } },
            { "menuQuit", new[] { "Quit", "Quitter" } },

            { "osdSaved", new[] { "Clip saved, {0}", "Clip enregistré, {0}" } },
            { "osdFailed", new[] { "Clip not saved", "Clip non enregistré" } },
            { "errNothing", new[] { "Nothing recorded yet.", "Rien n'a encore été filmé." } },
            { "errSave", new[] { "The clip could not be written. See the logs.", "Le clip n'a pas pu être écrit. Voir les logs." } },
            { "errCapture", new[] { "The screen could not be captured. Retrying soon.", "L'écran n'a pas pu être capturé. Nouvel essai bientôt." } },
            { "errDuplicate", new[] { "Windows refused to share this screen. Retrying soon.", "Windows a refusé de partager cet écran. Nouvel essai bientôt." } },
            { "errBlocked", new[] { "Windows blocked FFmpeg. Choose another ffmpeg.exe in Settings.", "Windows a bloqué FFmpeg. Choisissez un autre ffmpeg.exe dans les paramètres." } },
            { "errNoScreen", new[] { "No screen found.", "Aucun écran trouvé." } },
            { "errNotRunning", new[] { "Hindreel is not recording right now.", "Hindreel ne filme pas en ce moment." } },

            { "wTitle", new[] { "Welcome to Hindreel", "Bienvenue dans Hindreel" } },
            { "wSub", new[] { "Your last seconds, one shortcut away.", "Vos dernières secondes, à un raccourci." } },
            { "wInstall", new[] { "Install on this PC", "Installer sur ce PC" } },
            { "wInstallText", new[] { "Recommended. Adds Hindreel to the Start menu and to Apps.", "Recommandé. Ajoute Hindreel au menu Démarrer et aux Applications." } },
            { "wHere", new[] { "Run from this folder", "Lancer depuis ce dossier" } },
            { "wHereText", new[] { "Nothing is copied. You can install later in Settings.", "Rien n'est copié. Vous pourrez installer plus tard dans les paramètres." } },
            { "wDesktop", new[] { "Shortcut on the desktop", "Raccourci sur le bureau" } },
            { "wStartMenu", new[] { "Shortcut in the Start menu", "Raccourci dans le menu Démarrer" } },
            { "wContinue", new[] { "Install and start", "Installer et démarrer" } },
            { "wStart", new[] { "Start Hindreel", "Démarrer Hindreel" } },
            { "wError", new[] { "Hindreel could not be installed: {0}", "Hindreel n'a pas pu être installé : {0}" } },
            { "pickInstall", new[] { "Where should Hindreel be installed?", "Où installer Hindreel ?" } },
            { "loading", new[] { "Loading...", "Chargement..." } },
        };

        public static string T(string key)
        {
            string[] v;
            if (!texts.TryGetValue(key, out v)) return key;
            return Lang == "fr" ? v[1] : v[0];
        }

        public static string F(string key, params object[] args)
        {
            return string.Format(T(key), args);
        }

        public static string Duration(double seconds)
        {
            int s = (int)System.Math.Round(seconds);
            if (s < 60) return s + " s";
            if (s % 60 == 0) return (s / 60) + " min";
            return (s / 60) + " min " + (s % 60).ToString("00");
        }

        public static string Size(long bytes)
        {
            if (bytes < 1024 * 1024) return (bytes / 1024) + (Lang == "fr" ? "\u00A0Ko" : "\u00A0KB");
            double mb = bytes / (1024.0 * 1024.0);
            System.Globalization.CultureInfo ci = System.Globalization.CultureInfo.GetCultureInfo(Lang == "fr" ? "fr-FR" : "en-US");
            if (mb < 1024) return mb.ToString(mb < 10 ? "0.0" : "0", ci) + (Lang == "fr" ? "\u00A0Mo" : "\u00A0MB");
            return (mb / 1024).ToString("0.0", ci) + (Lang == "fr" ? "\u00A0Go" : "\u00A0GB");
        }

        public static string Last(double seconds)
        {
            int s = (int)System.Math.Round(seconds);
            bool fr = Lang == "fr";
            if (s < 60) return fr ? "les " + s + " dernières secondes" : "the last " + s + " seconds";
            if (s == 60) return fr ? "la dernière minute" : "the last minute";
            if (s % 60 == 0) return fr ? "les " + (s / 60) + " dernières minutes" : "the last " + (s / 60) + " minutes";
            return fr ? "les dernières " + Duration(s) : "the last " + Duration(s);
        }

        public static string Cap(string s)
        {
            return string.IsNullOrEmpty(s) ? s : char.ToUpper(s[0]) + s.Substring(1);
        }
    }
}
