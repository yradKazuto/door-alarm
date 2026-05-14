# 🚪 ESP32 Door Alarm – Flutter App

A clean Flutter mobile application that connects to an **ESP32 via WebSocket** and delivers **instant push notifications** whenever your door opens or closes.

---

## 📱 Features

| Feature | Details |
|---|---|
| Real-time door status | Live OPEN / CLOSED display with animated alert |
| Push notifications | Local notifications on door open and close |
| WebSocket connection | Persistent connection with auto-reconnect |
| Settings page | Configure ESP32 IP address and port |
| Event log | Timestamped history of last 50 door events |
| Dark mode | Fully supports system dark/light theme |

---

## 🏗️ Project Structure

```
lib/
├── main.dart                  # App entry point, theme setup
├── models/
│   └── door_event.dart        # DoorEvent data model
├── services/
│   ├── esp32_service.dart     # WebSocket client + state management
│   └── notification_service.dart  # Local push notifications
└── screens/
    ├── home_screen.dart       # Dashboard – status + event log
    └── settings_screen.dart   # IP/port config + ESP32 code hint
```

---

## 🔧 Flutter Setup

### 1. Install dependencies

```bash
cd door_alarm_app
flutter pub get
```

### 2. Run on Android

```bash
flutter run
```

### 3. Build APK

```bash
flutter build apk --release
```

The APK will be at `build/app/outputs/flutter-apk/app-release.apk`.

---

## 🤖 ESP32 Arduino Setup

### Dependencies (Arduino Library Manager)
- **WebSockets** by Markus Sattler (`arduinoWebSockets`)

### Wiring
```
Door Sensor (Magnetic Reed Switch)
  Pin 1  →  GPIO 34 (or any INPUT pin)
  Pin 2  →  GND
```

### Flash the Sketch
Edit `settings_screen.dart` → copy the code block shown there, or use this:

```cpp
#include <WiFi.h>
#include <WebSocketsServer.h>

const char* ssid     = "YOUR_WIFI_SSID";
const char* password = "YOUR_WIFI_PASSWORD";

#define DOOR_SENSOR_PIN 34
WebSocketsServer webSocket(81);

bool lastDoorState = false;

void webSocketEvent(uint8_t num, WStype_t type,
                    uint8_t* payload, size_t length) {}

void setup() {
  Serial.begin(115200);
  pinMode(DOOR_SENSOR_PIN, INPUT_PULLUP);
  WiFi.begin(ssid, password);
  while (WiFi.status() != WL_CONNECTED) delay(500);
  Serial.print("ESP32 IP: ");
  Serial.println(WiFi.localIP());  // Note this IP!
  webSocket.begin();
  webSocket.onEvent(webSocketEvent);
}

void loop() {
  webSocket.loop();
  bool doorOpen = digitalRead(DOOR_SENSOR_PIN) == HIGH;
  if (doorOpen != lastDoorState) {
    lastDoorState = doorOpen;
    String msg = doorOpen ? "door_open" : "door_closed";
    webSocket.broadcastTXT(msg);
    delay(50); // debounce
  }
}
```

### After Flashing
1. Open Serial Monitor (115200 baud)
2. Note the IP address printed (e.g., `192.168.1.105`)

---

## 📲 App Usage

1. **Open the app → Tap the gear icon (⚙️) → Settings**
2. Enter your **ESP32 IP address** and **port** (default: `81`)
3. Tap **Save Settings**
4. On the Home screen, tap **Connect to ESP32**
5. The door status updates in real-time
6. You'll receive a push notification whenever the door opens

---

## ⚠️ Requirements

- Phone and ESP32 **on the same Wi-Fi network**
- Android 5.0+ or iOS 12+
- `android:usesCleartextTraffic="true"` is set (needed for local WS without TLS)

---

## 🔌 WebSocket Protocol

The app expects simple text messages from the ESP32:

| Message | Meaning |
|---|---|
| `door_open` or `1` or `open` | Door opened → red alert + notification |
| `door_closed` or `0` or `closed` | Door closed → green status |

---

## 📦 Dependencies

```yaml
web_socket_channel: ^2.4.0
flutter_local_notifications: ^17.0.0
shared_preferences: ^2.2.3
permission_handler: ^11.3.0
```
