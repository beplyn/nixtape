pragma Singleton
import QtQuick
import Quickshell

// Nerd Font glyphs as codepoints, so editors can't mangle them
Singleton {
    function g(...cps) {
        return String.fromCodePoint(...cps)
    }

    readonly property string logo: g(0xF313)

    // media
    readonly property string music: g(0xF075A)
    readonly property string play: g(0xF040A)
    readonly property string pause: g(0xF03E4)
    readonly property string previous: g(0xF04AE)
    readonly property string next: g(0xF04AD)

    // system
    readonly property string cpu: g(0xF2DB)
    readonly property string memory: g(0xEFC5)
    readonly property string temperature: g(0xF2C9)
    readonly property string gpu: g(0xF08AE)
    readonly property string uptime: g(0xF0150)
    readonly property string today: g(0xF00F6)
    readonly property string plus: g(0xF0415)
    readonly property string repeat: g(0xF0456)
    readonly property string repeatOne: g(0xF0458)
    readonly property string book: g(0xF00BA)
    readonly property string chart: g(0xF0128)
    readonly property string message: g(0xF0369)
    readonly property var backlight: [0xE38D, 0xE3D3, 0xE3D1, 0xE3CF, 0xE3CE, 0xE3CD, 0xE3CA, 0xE3C8, 0xE39B].map(c => g(c))
    readonly property string performance: g(0xF0E7)
    readonly property string gamepad: g(0xF0297)
    readonly property string replay: g(0xF0459)
    readonly property string update: g(0xF06B0)
    readonly property string balanced: g(0xF24E)
    readonly property string powerSaver: g(0xF06C)
    // empty to full, for the battery pill
    readonly property var battery: [0xF008E, 0xF007A, 0xF007B, 0xF007C, 0xF007D, 0xF007E, 0xF007F, 0xF0080, 0xF0081, 0xF0082, 0xF0079].map(c => g(c))
    readonly property string batteryCharging: g(0xF0084)
    readonly property string batteryHealth: g(0xF120F)
    readonly property string awake: g(0xF0176)
    readonly property string idle: g(0xF04B2)
    readonly property string nightLight: g(0xF0594)
    readonly property string daylight: g(0xF05A8)

    // screen share picker
    readonly property string screenShare: g(0xF1483)
    readonly property string monitor: g(0xF0379)
    readonly property string window: g(0xF05B6)
    readonly property string camera: g(0xF05A0)

    // audio
    readonly property var volume: [0xF026, 0xF027, 0xF028].map(c => g(c))
    readonly property string muted: g(0xF075F)
    readonly property string speaker: g(0xF028)
    readonly property string mic: g(0xF036C)
    readonly property string micOff: g(0xF036D)
    readonly property string noSound: g(0xF050A)
    readonly property string mixer: g(0xF062E)
    readonly property string dashboard: g(0xF0548)

    // notifications
    readonly property string bell: g(0xF009A)
    readonly property string bellOff: g(0xF009B)
    readonly property string dnd: g(0xF1F6)

    // control center
    readonly property string brightness: g(0xF05A8)
    readonly property string wifi: g(0xF05A9)
    readonly property string wifiOff: g(0xF05AA)
    readonly property string bluetooth: g(0xF00AF)
    readonly property string bluetoothOff: g(0xF00B2)
    readonly property string bluetoothConnected: g(0xF00B1)
    // A glyph for BlueZ's freedesktop icon name (audio-headset, input-mouse…).
    function btDevice(name) {
        const n = name ?? ""
        return n.includes("headset") ? g(0xF02CE)
            : n.includes("headphone") || n.includes("audio-card") ? g(0xF02CB)
            : n.includes("speaker") ? g(0xF04C3)
            : n.includes("mouse") ? g(0xF037D)
            : n.includes("keyboard") ? g(0xF030C)
            : n.includes("gaming") || n.includes("joystick") ? g(0xF0297)
            : n.includes("phone") ? g(0xF011C)
            : n.includes("computer") ? g(0xF0322)
            : g(0xF00AF)
    }
    readonly property string record: g(0xF044A)
    readonly property string wallpaper: g(0xF03E)
    readonly property string shuffle: g(0xF049D)
    readonly property string power: g(0xF0906)
    readonly property string reboot: g(0xF0453)
    readonly property string lock: g(0xF033E)
    readonly property string exit: g(0xF0343)
    readonly property string sleep: g(0xF0904)
    readonly property string chevronLeft: g(0xF0141)
    readonly property string chevronRight: g(0xF0142)
    readonly property string chevronDown: g(0xF0140)
    readonly property string chevronUp: g(0xF0143)
    readonly property string ethernet: g(0xF0200)
    readonly property string vpn: g(0xF0121)
    readonly property var wifiLevels: [0xF092F, 0xF091F, 0xF0922, 0xF0925, 0xF0928].map(c => g(c))
    readonly property string check: g(0xF012C)

    // launcher
    readonly property string apps: g(0xF003B)
    readonly property string calculator: g(0xF00EC)
    readonly property string terminal: g(0xF018D)
    readonly property string web: g(0xF059F)

    // clipboard
    readonly property string clipboard: g(0xF0A38)
    readonly property string clipboardEmpty: g(0xF161B)
    readonly property string pin: g(0xF0403)
    readonly property string pinOutline: g(0xF0931)
    readonly property string pinOff: g(0xF0930)
    readonly property string trash: g(0xF09E7)
    readonly property string clearAll: g(0xF05E9)
    readonly property string search: g(0xF0349)
    readonly property string close: g(0xF0156)
    readonly property string history: g(0xF02DA)
    readonly property string text: g(0xF09AA)
    readonly property string image: g(0xF0976)
    readonly property string link: g(0xF0337)
    readonly property string palette: g(0xF03D8)
    readonly property string folder: g(0xF024B)
    readonly property string email: g(0xF01F0)
    readonly property string code: g(0xF0169)
    readonly property string number: g(0xF03A0)
    readonly property string file: g(0xF0224)
    readonly property string info: g(0xF02FD)
    readonly property string keyboard: g(0xF097B)

    // Picks the entry of `icons` matching a 0..100 level.
    // weather, by WMO code (open-meteo) and day / night
    readonly property string sunny: g(0xF0599)
    readonly property string night: g(0xF0594)
    readonly property string partlyCloudy: g(0xF0595)
    readonly property string nightCloudy: g(0xF0F31)
    readonly property string cloudy: g(0xF0590)
    readonly property string fog: g(0xF0591)
    readonly property string rainy: g(0xF0597)
    readonly property string pouring: g(0xF0596)
    readonly property string snowy: g(0xF0598)
    readonly property string storm: g(0xF067E)
    readonly property string wind: g(0xF059D)
    readonly property string humidity: g(0xF058E)
    readonly property string umbrella: g(0xF054A)
    readonly property string sunrise: g(0xF059C)
    readonly property string sunset: g(0xF059B)

    // timers, notes, pickers
    readonly property string timer: g(0xF051B)
    readonly property string hourglass: g(0xF06AD)
    readonly property string stopwatch: g(0xF2F2)
    readonly property string pomodoro: g(0xF051F)
    readonly property string note: g(0xF082E)
    readonly property string eyedropper: g(0xF020A)
    readonly property string ocr: g(0xF113A)
    readonly property string emoji: g(0xF01F2)
    readonly property string stop: g(0xF04DB)

    function weather(code, day) {
        if (code === 0 || code === 1) return day ? sunny : night
        if (code === 2) return day ? partlyCloudy : nightCloudy
        if (code === 3) return cloudy
        if (code === 45 || code === 48) return fog
        if (code >= 51 && code <= 57) return rainy
        if (code >= 61 && code <= 67) return code >= 65 ? pouring : rainy
        if (code >= 71 && code <= 77) return snowy
        if (code >= 80 && code <= 82) return code === 82 ? pouring : rainy
        if (code === 85 || code === 86) return snowy
        if (code >= 95) return storm
        return cloudy
    }

    function level(icons, pct) {
        const i = Math.round(Math.max(0, Math.min(100, pct)) / 100 * (icons.length - 1))
        return icons[i]
    }
}
