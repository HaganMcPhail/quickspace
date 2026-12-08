import Foundation

public struct SystemSetting {
    public let name: String
    public let symbol: String
    public let url: URL
    public let search: SearchText

    private init(_ name: String, _ paneID: String, symbol: String, keywords: String = "") {
        self.name = name
        self.symbol = symbol
        url = URL(string: "x-apple.systempreferences:\(paneID)")!
        search = SearchText(name, keywords: "settings preference preferences \(keywords)")
    }

    public static let panes: [SystemSetting] = [
        .init("Displays", "com.apple.Displays-Settings.extension", symbol: "display",
              keywords: "display screen monitor resolution brightness refresh rate scaling arrangement night shift"),
        .init("Wi-Fi", "com.apple.wifi-settings-extension", symbol: "wifi",
              keywords: "wifi wireless hotspot airport"),
        .init("Bluetooth", "com.apple.BluetoothSettings", symbol: "bolt.horizontal",
              keywords: "pair wireless headphones devices"),
        .init("Sound", "com.apple.Sound-Settings.extension", symbol: "speaker.wave.2",
              keywords: "audio volume microphone speakers input output"),
        .init("Keyboard", "com.apple.Keyboard-Settings.extension", symbol: "keyboard",
              keywords: "shortcuts typing function keys text replacement"),
        .init("Trackpad", "com.apple.Trackpad-Settings.extension", symbol: "trackpad", keywords: "gestures scroll tap click"),
        .init("Mouse", "com.apple.Mouse-Settings.extension", symbol: "computermouse", keywords: "pointer scroll tracking speed"),
        .init("Battery", "com.apple.Battery-Settings.extension", symbol: "battery.100percent",
              keywords: "power energy charging low power mode"),
        .init("Appearance", "com.apple.Appearance-Settings.extension", symbol: "circle.lefthalf.filled",
              keywords: "dark mode light theme accent color"),
        .init("Wallpaper", "com.apple.Wallpaper-Settings.extension", symbol: "photo",
              keywords: "desktop background picture"),
        .init("Network", "com.apple.Network-Settings.extension", symbol: "network",
              keywords: "internet ethernet dns proxy vpn"),
        .init("Notifications", "com.apple.preference.notifications", symbol: "bell",
              keywords: "alerts banners badges"),
        .init("Privacy & Security", "com.apple.settings.PrivacySecurity.extension", symbol: "lock.shield",
              keywords: "privacy permissions camera microphone filevault firewall"),
        .init("Accessibility", "com.apple.Accessibility-Settings.extension", symbol: "accessibility",
              keywords: "voiceover zoom captions"),
        .init("Storage", "com.apple.settings.Storage", symbol: "internaldrive", keywords: "disk space capacity"),
        .init("Software Update", "com.apple.Software-Update-Settings.extension", symbol: "arrow.triangle.2.circlepath",
              keywords: "updates upgrade macos")
    ]
}
