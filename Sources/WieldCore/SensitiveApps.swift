import Foundation

/// Bundle IDs cover localized apps. Also check the supplied localized display name
/// independently, including when the bundle ID is absent or the app is allowlisted.
public enum SensitiveApps {
    private static let prefixes = [
        "com.apple.terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.",
        "org.alacritty", "net.kovidgoyal.kitty",
        "com.apple.mail", "com.microsoft.outlook", "com.readdle.smartemail", "com.readdle.spark",
        "org.mozilla.thunderbird", "com.missiveapp.", "com.missive.",
        "com.apple.ichat", "com.apple.messages", "com.apple.mobilesms", "com.tinyspeck.slack", "com.hnc.discord",
        "ru.keepcoder.telegram", "org.telegram.", "org.whispersystems.signal", "net.whatsapp.",
        "com.agilebits.", "com.1password.", "com.bitwarden.", "com.apple.keychainaccess",
        "org.keepassxc.", "com.apple.passwords", "com.apple.systempreferences", "com.apple.systemsettings",
    ]

    private static let names = Set([
        "Terminal", "Terminale", "ターミナル", "终端", "Терминал", "iTerm", "iTerm2", "Ghostty", "Warp", "Alacritty", "Kitty",
        "Mail", "Correo", "Courrier", "Posta", "邮件", "メール", "Почта", "Microsoft Outlook", "Outlook",
        "Spark", "Spark Desktop", "Thunderbird", "Mozilla Thunderbird", "Missive",
        "Messages", "Nachrichten", "Mensajes", "Messaggi", "信息", "メッセージ", "Сообщения",
        "Slack", "Discord", "Telegram", "Signal", "WhatsApp",
        "1Password", "1Password 7", "Bitwarden", "KeePassXC", "Keychain Access", "Schlüsselbundverwaltung",
        "Accès au trousseau", "Trousseaux d’accès", "Acceso a Llaveros", "キーチェーンアクセス",
        "Passwords", "Apple Passwords", "Passwörter", "Contraseñas", "Mots de passe", "パスワード", "密码",
        "System Settings", "System Preferences", "Systemeinstellungen", "Réglages Système", "Ajustes del Sistema",
        "Configuración del Sistema", "Impostazioni di Sistema", "システム設定", "系统设置", "Системные настройки",
    ].map(normalized))

    private static func normalized(_ name: String) -> String {
        name.precomposedStringWithCompatibilityMapping.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func contains(_ target: StepTarget) -> Bool {
        contains(bundleIdentifier: target.bundleIdentifier, name: target.appName)
    }

    public static func contains(bundleIdentifier: String?, name: String) -> Bool {
        let id = bundleIdentifier?.lowercased() ?? ""
        return prefixes.contains(where: id.hasPrefix) || names.contains(normalized(name))
    }
}
