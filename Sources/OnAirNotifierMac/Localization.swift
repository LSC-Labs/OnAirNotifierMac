import Foundation

// UI language handling. Texts live in the tables below (English is the fallback for missing keys).
// The language can be chosen in the settings; an empty value means "use the system language".
enum L10n {
    // Languages with a translation (two letter ISO codes).
    static let supportedLanguages = ["de", "en", "es", "fr", "it"]

    // The language that is used when "system default" is selected; English if the system language has no translation.
    static var systemLanguage: String {
        for identifier in Locale.preferredLanguages {
            let code = String(identifier.prefix(2)).lowercased()
            if supportedLanguages.contains(code) {
                return code
            }
        }
        return "en"
    }

    // The language currently used for all texts.
    static var currentLanguage: String {
        let configured = AppSettings.shared.language
        return supportedLanguages.contains(configured) ? configured : systemLanguage
    }

    // Name of a language in the language itself, e.g. "Deutsch", "Français".
    static func nativeName(of code: String) -> String {
        let locale = Locale(identifier: code)
        guard let name = locale.localizedString(forLanguageCode: code), !name.isEmpty else { return code }
        return name.prefix(1).uppercased(with: locale) + name.dropFirst()
    }

    // Looks up a text in the current language and fills in %@ placeholders.
    static func tr(_ key: Key, _ arguments: CVarArg...) -> String {
        let format = tables[currentLanguage]?[key] ?? tables["en"]?[key] ?? key.rawValue
        return arguments.isEmpty ? format : String(format: format, arguments: arguments)
    }

    enum Key: String {
        case menuStatusPending
        case menuRefresh
        case menuOpenDevice
        case menuSettings
        case menuQuit
        case menuUpdateAvailable

        case statusCameraOn
        case statusCameraOff
        case statusMicrophoneOn
        case statusMicrophoneOff
        case errorRest
        case errorInvalidURL
        case errorBadResponse

        case notifyEnabled
        case notifyCameraOn
        case notifyCameraOff
        case notifyMicrophoneOn
        case notifyMicrophoneOff

        case settingsTitle
        case settingsURL
        case settingsNotifications
        case settingsLaunchAtLogin
        case settingsMenuBarText
        case settingsLanguage
        case settingsLanguageSystem
        case settingsUpdates
        case settingsCheckOnStartup
        case settingsCheckNow
        case settingsInstalledVersion
        case settingsSave

        case updateChecking
        case updateUpToDate
        case updateAvailable
        case updateFailed
        case updateNotifyTitle
        case updateNotifyText
    }

    private static let tables: [String: [Key: String]] = [
        "en": [
            .menuStatusPending: "Determining status ...",
            .menuRefresh: "Update OnAir-Light now",
            .menuOpenDevice: "Open OnAir-Light in browser",
            .menuSettings: "Settings ...",
            .menuQuit: "Quit",
            .menuUpdateAvailable: "Version %@ is available ...",

            .statusCameraOn: "Camera: active",
            .statusCameraOff: "Camera: off",
            .statusMicrophoneOn: "Microphone: active",
            .statusMicrophoneOff: "Microphone: off",
            .errorRest: "REST error: %@",
            .errorInvalidURL: "Invalid OnAir-Light URL",
            .errorBadResponse: "Unexpected HTTP response",

            .notifyEnabled: "Notifications are enabled.",
            .notifyCameraOn: "Camera is now active.",
            .notifyCameraOff: "Camera is now inactive.",
            .notifyMicrophoneOn: "Microphone is now active.",
            .notifyMicrophoneOff: "Microphone is now inactive.",

            .settingsTitle: "OnAir Notifier Settings",
            .settingsURL: "OnAir-Light URL",
            .settingsNotifications: "Enable notifications",
            .settingsLaunchAtLogin: "Start at login",
            .settingsMenuBarText: "Show text in the menu bar",
            .settingsLanguage: "Language",
            .settingsLanguageSystem: "System default (%@)",
            .settingsUpdates: "Updates",
            .settingsCheckOnStartup: "Check for new versions on startup",
            .settingsCheckNow: "Check now",
            .settingsInstalledVersion: "Installed version: %@",
            .settingsSave: "Save",

            .updateChecking: "Checking...",
            .updateUpToDate: "You are using the latest version.",
            .updateAvailable: "Version %@ is available - click here to download it.",
            .updateFailed: "Check failed: %@",
            .updateNotifyTitle: "New version available",
            .updateNotifyText: "OnAir Notifier %@ is available (installed: %@). Click here to open the download page."
        ],
        "de": [
            .menuStatusPending: "Status wird ermittelt ...",
            .menuRefresh: "OnAir-Light jetzt aktualisieren",
            .menuOpenDevice: "OnAir-Light im Browser öffnen",
            .menuSettings: "Einstellungen ...",
            .menuQuit: "Beenden",
            .menuUpdateAvailable: "Version %@ ist verfügbar ...",

            .statusCameraOn: "Kamera: aktiv",
            .statusCameraOff: "Kamera: aus",
            .statusMicrophoneOn: "Mikrofon: aktiv",
            .statusMicrophoneOff: "Mikrofon: aus",
            .errorRest: "REST-Fehler: %@",
            .errorInvalidURL: "Ungültige OnAir-Light URL",
            .errorBadResponse: "Unerwartete HTTP-Antwort",

            .notifyEnabled: "Nachrichten sind aktiviert.",
            .notifyCameraOn: "Kamera ist jetzt aktiv.",
            .notifyCameraOff: "Kamera ist jetzt inaktiv.",
            .notifyMicrophoneOn: "Mikrofon ist jetzt aktiv.",
            .notifyMicrophoneOff: "Mikrofon ist jetzt inaktiv.",

            .settingsTitle: "OnAir Notifier Einstellungen",
            .settingsURL: "OnAir-Light URL",
            .settingsNotifications: "Nachrichten aktivieren",
            .settingsLaunchAtLogin: "Beim Systemstart mitstarten",
            .settingsMenuBarText: "Text in der Menüleiste anzeigen",
            .settingsLanguage: "Sprache",
            .settingsLanguageSystem: "Systemstandard (%@)",
            .settingsUpdates: "Updates",
            .settingsCheckOnStartup: "Beim Start nach neuen Versionen suchen",
            .settingsCheckNow: "Jetzt prüfen",
            .settingsInstalledVersion: "Installierte Version: %@",
            .settingsSave: "Speichern",

            .updateChecking: "Wird geprüft...",
            .updateUpToDate: "Sie verwenden die neueste Version.",
            .updateAvailable: "Version %@ ist verfügbar - hier klicken zum Herunterladen.",
            .updateFailed: "Prüfung fehlgeschlagen: %@",
            .updateNotifyTitle: "Neue Version verfügbar",
            .updateNotifyText: "OnAir Notifier %@ ist verfügbar (installiert: %@). Hier klicken, um die Download-Seite zu öffnen."
        ],
        "es": [
            .menuStatusPending: "Determinando el estado ...",
            .menuRefresh: "Actualizar OnAir-Light ahora",
            .menuOpenDevice: "Abrir OnAir-Light en el navegador",
            .menuSettings: "Configuración ...",
            .menuQuit: "Salir",
            .menuUpdateAvailable: "La versión %@ está disponible ...",

            .statusCameraOn: "Cámara: activa",
            .statusCameraOff: "Cámara: apagada",
            .statusMicrophoneOn: "Micrófono: activo",
            .statusMicrophoneOff: "Micrófono: apagado",
            .errorRest: "Error REST: %@",
            .errorInvalidURL: "URL de OnAir-Light no válida",
            .errorBadResponse: "Respuesta HTTP inesperada",

            .notifyEnabled: "Las notificaciones están activadas.",
            .notifyCameraOn: "La cámara está activa.",
            .notifyCameraOff: "La cámara está inactiva.",
            .notifyMicrophoneOn: "El micrófono está activo.",
            .notifyMicrophoneOff: "El micrófono está inactivo.",

            .settingsTitle: "Configuración de OnAir Notifier",
            .settingsURL: "URL de OnAir-Light",
            .settingsNotifications: "Activar notificaciones",
            .settingsLaunchAtLogin: "Iniciar al iniciar sesión",
            .settingsMenuBarText: "Mostrar texto en la barra de menús",
            .settingsLanguage: "Idioma",
            .settingsLanguageSystem: "Predeterminado del sistema (%@)",
            .settingsUpdates: "Actualizaciones",
            .settingsCheckOnStartup: "Buscar nuevas versiones al iniciar",
            .settingsCheckNow: "Comprobar ahora",
            .settingsInstalledVersion: "Versión instalada: %@",
            .settingsSave: "Guardar",

            .updateChecking: "Comprobando...",
            .updateUpToDate: "Está usando la versión más reciente.",
            .updateAvailable: "La versión %@ está disponible: haga clic aquí para descargarla.",
            .updateFailed: "Error al comprobar: %@",
            .updateNotifyTitle: "Nueva versión disponible",
            .updateNotifyText: "OnAir Notifier %@ está disponible (instalada: %@). Haga clic aquí para abrir la página de descarga."
        ],
        "fr": [
            .menuStatusPending: "Détermination de l'état ...",
            .menuRefresh: "Actualiser OnAir-Light maintenant",
            .menuOpenDevice: "Ouvrir OnAir-Light dans le navigateur",
            .menuSettings: "Paramètres ...",
            .menuQuit: "Quitter",
            .menuUpdateAvailable: "La version %@ est disponible ...",

            .statusCameraOn: "Caméra : active",
            .statusCameraOff: "Caméra : désactivée",
            .statusMicrophoneOn: "Microphone : actif",
            .statusMicrophoneOff: "Microphone : désactivé",
            .errorRest: "Erreur REST : %@",
            .errorInvalidURL: "URL OnAir-Light non valide",
            .errorBadResponse: "Réponse HTTP inattendue",

            .notifyEnabled: "Les notifications sont activées.",
            .notifyCameraOn: "La caméra est maintenant active.",
            .notifyCameraOff: "La caméra est maintenant inactive.",
            .notifyMicrophoneOn: "Le microphone est maintenant actif.",
            .notifyMicrophoneOff: "Le microphone est maintenant inactif.",

            .settingsTitle: "Paramètres OnAir Notifier",
            .settingsURL: "URL OnAir-Light",
            .settingsNotifications: "Activer les notifications",
            .settingsLaunchAtLogin: "Démarrer à l'ouverture de session",
            .settingsMenuBarText: "Afficher le texte dans la barre des menus",
            .settingsLanguage: "Langue",
            .settingsLanguageSystem: "Langue du système (%@)",
            .settingsUpdates: "Mises à jour",
            .settingsCheckOnStartup: "Rechercher de nouvelles versions au démarrage",
            .settingsCheckNow: "Vérifier maintenant",
            .settingsInstalledVersion: "Version installée : %@",
            .settingsSave: "Enregistrer",

            .updateChecking: "Vérification...",
            .updateUpToDate: "Vous utilisez la dernière version.",
            .updateAvailable: "La version %@ est disponible - cliquez ici pour la télécharger.",
            .updateFailed: "Échec de la vérification : %@",
            .updateNotifyTitle: "Nouvelle version disponible",
            .updateNotifyText: "OnAir Notifier %@ est disponible (installée : %@). Cliquez ici pour ouvrir la page de téléchargement."
        ],
        "it": [
            .menuStatusPending: "Determinazione dello stato ...",
            .menuRefresh: "Aggiorna OnAir-Light ora",
            .menuOpenDevice: "Apri OnAir-Light nel browser",
            .menuSettings: "Impostazioni ...",
            .menuQuit: "Esci",
            .menuUpdateAvailable: "È disponibile la versione %@ ...",

            .statusCameraOn: "Fotocamera: attiva",
            .statusCameraOff: "Fotocamera: spenta",
            .statusMicrophoneOn: "Microfono: attivo",
            .statusMicrophoneOff: "Microfono: spento",
            .errorRest: "Errore REST: %@",
            .errorInvalidURL: "URL OnAir-Light non valido",
            .errorBadResponse: "Risposta HTTP inattesa",

            .notifyEnabled: "Le notifiche sono attivate.",
            .notifyCameraOn: "La fotocamera è ora attiva.",
            .notifyCameraOff: "La fotocamera è ora inattiva.",
            .notifyMicrophoneOn: "Il microfono è ora attivo.",
            .notifyMicrophoneOff: "Il microfono è ora inattivo.",

            .settingsTitle: "Impostazioni di OnAir Notifier",
            .settingsURL: "URL di OnAir-Light",
            .settingsNotifications: "Attiva le notifiche",
            .settingsLaunchAtLogin: "Avvia al login",
            .settingsMenuBarText: "Mostra il testo nella barra dei menu",
            .settingsLanguage: "Lingua",
            .settingsLanguageSystem: "Predefinita di sistema (%@)",
            .settingsUpdates: "Aggiornamenti",
            .settingsCheckOnStartup: "Cerca nuove versioni all'avvio",
            .settingsCheckNow: "Verifica ora",
            .settingsInstalledVersion: "Versione installata: %@",
            .settingsSave: "Salva",

            .updateChecking: "Verifica in corso...",
            .updateUpToDate: "Stai usando la versione più recente.",
            .updateAvailable: "È disponibile la versione %@ - clicca qui per scaricarla.",
            .updateFailed: "Verifica non riuscita: %@",
            .updateNotifyTitle: "Nuova versione disponibile",
            .updateNotifyText: "È disponibile OnAir Notifier %@ (installata: %@). Clicca qui per aprire la pagina di download."
        ]
    ]
}
