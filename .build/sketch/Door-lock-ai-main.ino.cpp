#include <Arduino.h>
#line 1 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
#include "lgfx_CYD.hpp"
#include <HTTPClient.h>
#include <Preferences.h>
#include <WebServer.h>
#include <WiFi.h>
#include <esp_system.h>
#include <esp_task.h>
#include <esp_task_wdt.h>
#include <lwip/ip_addr.h>
#include <ping/ping_sock.h>
#include <sys/time.h>
#include <time.h>

LGFX tft;                // LovyanGFX object
int currentRotation = 0; // 6: Portrait Un-mirrored (Full Screen 240x320)
bool invertDisplayState = false;
Preferences prefs;

// ================= WIFI =================
const char *ssid = "HitchHiker";
const char *password = "noc@pkcl";
IPAddress local_IP(10, 81, 100, 72);
IPAddress gateway(10, 81, 100, 254);
IPAddress subnet(255, 255, 255, 0);
IPAddress dns1(172, 16, 60, 9);
IPAddress dns2(172, 16, 60, 8);

WebServer server(80);

// ================= PINS =================
#define RELAY_PIN 22
#define GREEN_LED 17

// ================= STATE =================
unsigned long UNLOCK_DURATION = 10000;
unsigned long actionStart = 0;
bool activeMode = false;
bool manualHold = false;
bool pendingReboot = false;
unsigned long rebootAtMs = 0;
String currentEmpId = "";
String currentName = "";
String currentTimeStr = "";
String currentDateStr = "";
unsigned long lastDisplayDrawMs = 0;
unsigned long lastTimeSyncMs = 0;
String drawnEmpId = "";
String drawnName = "";

struct UnlockedUser {
  String empId;
  String name;
  unsigned long unlockTime;
};
const int MAX_RECENT = 50;
UnlockedUser recentUsers[MAX_RECENT];
int recentUserCount = 0;
unsigned long SAME_PERSON_COOLDOWN = 20000;
unsigned long lastAnonymousUnlock = 0;
bool wdtSubscribed = false;

#line 62 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void feedWatchdog();
#line 69 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void openDoor();
#line 76 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void closeDoor();
#line 106 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
static void onPingSuccess(esp_ping_handle_t hdl, void *args);
#line 123 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
static void onPingTimeout(esp_ping_handle_t hdl, void *args);
#line 131 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
static void onPingEnd(esp_ping_handle_t hdl, void *args);
#line 154 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void startPingTarget(int idx);
#line 195 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void startPingCheck();
#line 215 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getCurrentTime();
#line 227 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getCurrentDate();
#line 240 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void drawIdleScreen();
#line 455 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void resetLockState();
#line 467 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void enterIdle();
#line 473 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String urlDecode(String str);
#line 501 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String cleanString(String s);
#line 510 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getRawBody();
#line 522 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String extractJsonValue(const String &body, const String &key);
#line 563 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void syncSystemTime(String timeStr, String dateStr);
#line 599 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getNameFromRequest(const String &body);
#line 656 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getIdFromRequest(const String &body);
#line 710 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getTimeFromRequest(const String &body);
#line 739 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
String getDateFromRequest(const String &body);
#line 762 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
int findRecentUser(String empId, String name);
#line 772 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void addOrUpdateRecentUser(String empId, String name, unsigned long uTime);
#line 793 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void sendJsonResponse(int code, const String &json);
#line 880 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void processUnlockRequest(const char *source);
#line 989 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleOn();
#line 1016 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleSilent();
#line 1017 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleOff();
#line 1023 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleStatus();
#line 1027 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handlePing();
#line 1031 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void loadStoredSettings();
#line 1059 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleNetworkConfig();
#line 1123 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleLockConfig();
#line 1143 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleRecentUsers();
#line 1160 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleReboot();
#line 1167 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleRotation();
#line 1184 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void handleInvert();
#line 1203 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void setup();
#line 1294 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void loop();
#line 62 "/Users/psl/hanif_3.0/Door-lock-ai-main/Door-lock-ai-main.ino"
void feedWatchdog() {
  if (wdtSubscribed) {
    esp_task_wdt_reset();
  }
}

// ================= RELAY =================
void openDoor() {
  digitalWrite(RELAY_PIN, LOW);
  digitalWrite(GREEN_LED, HIGH);
  Serial.printf(
      "[LOCK] Door UNLOCKED (Relay pin %d -> LOW, LED pin %d -> HIGH)\n",
      RELAY_PIN, GREEN_LED);
}
void closeDoor() {
  digitalWrite(RELAY_PIN, HIGH);
  digitalWrite(GREEN_LED, LOW);
  Serial.printf(
      "[LOCK] Door LOCKED (Relay pin %d -> HIGH, LED pin %d -> LOW)\n",
      RELAY_PIN, GREEN_LED);
}

// ================= PING CHECK =================
struct PingTarget {
  const char *label;
  const char *ip;
  uint8_t a, b, c, d;
};

const PingTarget PING_TARGETS[] = {
    {"Target IP", "10.1.11.250", 10, 1, 11, 250},
    {"Gateway", "10.1.11.254", 10, 1, 11, 254},
    {"DNS1", "172.16.60.9", 172, 16, 60, 9},
    {"DNS2", "172.16.60.8", 172, 16, 60, 8},
};
const int PING_TARGET_COUNT = sizeof(PING_TARGETS) / sizeof(PING_TARGETS[0]);
const char *PING_TARGET_IP = "10.1.11.250";
esp_ping_handle_t pingHandle = nullptr;
volatile bool pingInProgress = false;
volatile bool pingSessionDone = false;
int currentPingIdx = 0;
char pingResults[4][24] = {"PENDING", "PENDING", "PENDING", "PENDING"};
char lastPingSummary[48] = "PENDING";

static void onPingSuccess(esp_ping_handle_t hdl, void *args) {
  uint8_t ttl = 0;
  uint16_t seqno = 0;
  uint32_t elapsed_time = 0;
  uint32_t recv_len = 0;
  esp_ping_get_profile(hdl, ESP_PING_PROF_SEQNO, &seqno, sizeof(seqno));
  esp_ping_get_profile(hdl, ESP_PING_PROF_TTL, &ttl, sizeof(ttl));
  esp_ping_get_profile(hdl, ESP_PING_PROF_TIMEGAP, &elapsed_time,
                       sizeof(elapsed_time));
  esp_ping_get_profile(hdl, ESP_PING_PROF_SIZE, &recv_len, sizeof(recv_len));
  const PingTarget &target = PING_TARGETS[currentPingIdx];
  Serial.printf(
      "[PING] Reply from %s (%s): bytes=%lu seq=%u ttl=%u time=%lums\n",
      target.ip, target.label, (unsigned long)recv_len, seqno, ttl,
      (unsigned long)elapsed_time);
}

static void onPingTimeout(esp_ping_handle_t hdl, void *args) {
  uint16_t seqno = 0;
  esp_ping_get_profile(hdl, ESP_PING_PROF_SEQNO, &seqno, sizeof(seqno));
  const PingTarget &target = PING_TARGETS[currentPingIdx];
  Serial.printf("[PING] Request timeout for %s (%s) seq=%u\n", target.ip,
                target.label, seqno);
}

static void onPingEnd(esp_ping_handle_t hdl, void *args) {
  uint32_t transmitted = 0;
  uint32_t received = 0;
  uint32_t total_time_ms = 0;
  esp_ping_get_profile(hdl, ESP_PING_PROF_REQUEST, &transmitted,
                       sizeof(transmitted));
  esp_ping_get_profile(hdl, ESP_PING_PROF_REPLY, &received, sizeof(received));
  esp_ping_get_profile(hdl, ESP_PING_PROF_DURATION, &total_time_ms,
                       sizeof(total_time_ms));
  const PingTarget &target = PING_TARGETS[currentPingIdx];
  snprintf(pingResults[currentPingIdx], sizeof(pingResults[currentPingIdx]),
           "%s (%lu/%lu)", received > 0 ? "OK" : "FAIL",
           (unsigned long)received, (unsigned long)transmitted);
  if (currentPingIdx == 0) {
    snprintf(lastPingSummary, sizeof(lastPingSummary), "%s", pingResults[0]);
  }
  Serial.printf(
      "[PING] Summary %s (%s) -> sent=%lu, received=%lu, time=%lums\n",
      target.ip, target.label, (unsigned long)transmitted,
      (unsigned long)received, (unsigned long)total_time_ms);
  pingSessionDone = true;
}

void startPingTarget(int idx) {
  if (idx < 0 || idx >= PING_TARGET_COUNT) {
    pingInProgress = false;
    return;
  }
  currentPingIdx = idx;
  const PingTarget &target = PING_TARGETS[idx];

  ip_addr_t targetAddr;
  memset(&targetAddr, 0, sizeof(targetAddr));
  IP_ADDR4(&targetAddr, target.a, target.b, target.c, target.d);

  esp_ping_config_t pingConfig = ESP_PING_DEFAULT_CONFIG();
  pingConfig.target_addr = targetAddr;
  pingConfig.count = 3;
  pingConfig.interval_ms = 500;
  pingConfig.timeout_ms = 800;

  esp_ping_callbacks_t cbs = {};
  cbs.on_ping_success = onPingSuccess;
  cbs.on_ping_timeout = onPingTimeout;
  cbs.on_ping_end = onPingEnd;

  pingSessionDone = false;
  esp_err_t err = esp_ping_new_session(&pingConfig, &cbs, &pingHandle);
  if (err != ESP_OK) {
    snprintf(pingResults[idx], sizeof(pingResults[idx]), "ERR(%d)", (int)err);
    if (idx == 0) {
      snprintf(lastPingSummary, sizeof(lastPingSummary), "%s", pingResults[0]);
    }
    Serial.printf("[PING] Failed to create session for %s: %d\n", target.ip,
                  (int)err);
    pingSessionDone = true;
    return;
  }

  snprintf(pingResults[idx], sizeof(pingResults[idx]), "RUNNING");
  Serial.printf("[PING] Pinging %s (%s)...\n", target.ip, target.label);
  esp_ping_start(pingHandle);
}

void startPingCheck() {
  if (pingInProgress) {
    Serial.println("[PING] Ping sweep already in progress");
    return;
  }
  if (WiFi.status() != WL_CONNECTED) {
    snprintf(lastPingSummary, sizeof(lastPingSummary), "NO_WIFI");
    Serial.println("[PING] Skipped - WiFi not connected");
    return;
  }

  for (int i = 0; i < PING_TARGET_COUNT; i++) {
    snprintf(pingResults[i], sizeof(pingResults[i]), "QUEUED");
  }
  pingInProgress = true;
  snprintf(lastPingSummary, sizeof(lastPingSummary), "RUNNING");
  startPingTarget(0);
}

// ================= TIME & DATE =================
String getCurrentTime() {
  struct tm timeinfo;
  if (!getLocalTime(&timeinfo, 10)) {
    if (currentTimeStr.length() > 0)
      return currentTimeStr;
    return "--:--";
  }
  char buf[16];
  strftime(buf, sizeof(buf), "%H:%M:%S", &timeinfo);
  return String(buf);
}

String getCurrentDate() {
  struct tm timeinfo;
  if (!getLocalTime(&timeinfo, 10)) {
    if (currentDateStr.length() > 0)
      return currentDateStr;
    return "--/--/----";
  }
  char buf[16];
  strftime(buf, sizeof(buf), "%d-%m-%Y", &timeinfo);
  return String(buf);
}

// ================= IDLE SCREEN =================
void drawIdleScreen() {
  tft.setRotation(currentRotation);
  tft.fillScreen(TFT_WHITE);
  int w = tft.width();
  int h = tft.height();

  if (h >= w) {
    // ======== FULL-SCREEN PORTRAIT (Dynamic 240x320 or 320x480) ========
    // 1. Header Banner
    tft.fillRect(0, 0, w, 56, 0x0110);
    tft.drawFastHLine(0, 55, w, 0x039F);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(2);
    tft.drawCenterString("PAKIZA", w / 2, 10);
    tft.setTextColor(0x5E3F, 0x0110);
    tft.setTextSize(1);
    tft.drawCenterString("SOFTWARE LTD", w / 2, 34);

    // 2. Center Face Recognition Standby Card
    int cardY = 64;
    int footerH = 44;
    int cardH = h - cardY - footerH - 16;
    tft.fillRoundRect(8, cardY, w - 16, cardH, 12, 0xF7BE);
    tft.drawRoundRect(8, cardY, w - 16, cardH, 12, 0xC618);

    // Camera circle target
    int cx = w / 2;
    int cy = cardY + (cardH / 3);
    tft.drawCircle(cx, cy, 38, 0x0110);
    tft.drawCircle(cx, cy, 37, 0x0110);
    tft.fillCircle(cx, cy, 6, TFT_GREEN);

    // Corner brackets for facial scanner
    tft.drawFastHLine(cx - 50, cy - 50, 20, 0x0110);
    tft.drawFastVLine(cx - 50, cy - 50, 20, 0x0110);
    tft.drawFastHLine(cx + 30, cy - 50, 20, 0x0110);
    tft.drawFastVLine(cx + 50, cy - 50, 20, 0x0110);
    tft.drawFastHLine(cx - 50, cy + 50, 20, 0x0110);
    tft.drawFastVLine(cx - 50, cy + 30, 20, 0x0110);
    tft.drawFastHLine(cx + 30, cy + 50, 20, 0x0110);
    tft.drawFastVLine(cx + 50, cy + 30, 20, 0x0110);

    tft.setTextColor(0x0110, 0xF7BE);
    tft.setTextSize(2);
    tft.drawCenterString("READY TO SCAN", cx, cy + 55);

    tft.setTextColor(0x7BEF, 0xF7BE);
    tft.setTextSize(1);
    tft.drawCenterString("Please look at camera", cx, cy + 90);

    // 3. Footer Banner: Online Status & IP
    int footerY = h - footerH - 8;
    tft.fillRoundRect(8, footerY, w - 16, footerH, 8, 0x0110);
    tft.fillCircle(24, footerY + (footerH / 2), 4, TFT_GREEN);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(1);
    tft.drawString("SYSTEM ONLINE", 36, footerY + (footerH / 2) - 4);
    tft.setTextColor(0x5E3F, 0x0110);
    tft.drawRightString(WiFi.localIP().toString(), w - 16,
                        footerY + (footerH / 2) - 4);
  } else {
    // ======== FULL-SCREEN LANDSCAPE (320 x 240) ========
    // 1. Header
    tft.fillRect(0, 0, 320, 42, 0x0110);
    tft.drawFastHLine(0, 41, 320, 0x039F);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(2);
    tft.drawCenterString("PAKIZA SOFTWARE LTD", 160, 12);

    // 2. Card (Edge-to-edge)
    tft.fillRoundRect(8, 46, 304, 152, 10, 0xF7BE);
    tft.drawRoundRect(8, 46, 304, 152, 10, 0xC618);

    int cx = 160, cy = 96;
    tft.drawCircle(cx, cy, 28, 0x0110);
    tft.drawCircle(cx, cy, 27, 0x0110);
    tft.fillCircle(cx, cy, 5, TFT_GREEN);

    tft.setTextColor(0x0110, 0xF7BE);
    tft.setTextSize(2);
    tft.drawCenterString("READY TO SCAN", 160, 138);

    tft.setTextColor(0x7BEF, 0xF7BE);
    tft.setTextSize(1);
    tft.drawCenterString("Please look at camera", 160, 166);

    // 3. Footer (Edge-to-edge)
    tft.fillRoundRect(8, 202, 304, 34, 6, 0x0110);
    tft.fillCircle(22, 219, 4, TFT_GREEN);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(1);
    tft.drawString("SYSTEM ONLINE", 34, 214);
    tft.drawRightString(WiFi.localIP().toString(), 302, 214);
  }
}

// ================= ACCESS GRANTED =================
void drawAccessCard(String name, String empId, String accessTime = "",
                    String accessDate = "") {
  tft.setRotation(currentRotation);
  tft.fillScreen(TFT_WHITE);
  int w = tft.width();
  int h = tft.height();

  String displayName =
      name.length() > 0 ? name
                        : (empId.length() > 0 ? "ID: " + empId : "AUTHORIZED");

  String showTime = accessTime.length() > 0 ? accessTime : getCurrentTime();
  String showDate = accessDate.length() > 0 ? accessDate : getCurrentDate();

  if (h >= w) {
    // ======== FULL-SCREEN PORTRAIT (Dynamic 240x320 or 320x480) ========
    // 1. Header
    tft.fillRect(0, 0, w, 56, 0x0110);
    tft.drawFastHLine(0, 55, w, TFT_GREEN);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(2);
    tft.drawCenterString("PAKIZA", w / 2, 10);
    tft.setTextColor(0x5E3F, 0x0110);
    tft.setTextSize(1);
    tft.drawCenterString("SOFTWARE LTD", w / 2, 34);

    // 2. Green Access Card (Edge-to-Edge, full height)
    int cardY = 64;
    int cardH = h - cardY - 12;
    tft.fillRoundRect(8, cardY, w - 16, cardH, 12, 0x01A0);
    tft.drawRoundRect(8, cardY, w - 16, cardH, 12, TFT_GREEN);

    // Green OK badge
    tft.fillCircle(w / 2, cardY + 36, 22, TFT_GREEN);
    tft.setTextColor(0x01A0, TFT_GREEN);
    tft.setTextSize(2);
    tft.drawCenterString("OK", w / 2, cardY + 28);

    // Title
    tft.setTextColor(TFT_GREEN, 0x01A0);
    tft.setTextSize(2);
    tft.drawCenterString("ACCESS GRANTED", w / 2, cardY + 68);

    // Name Box
    tft.fillRoundRect(16, cardY + 100, w - 32, 34, 6, 0x00A0);
    tft.setTextColor(TFT_WHITE, 0x00A0);
    tft.setTextSize(2);
    tft.drawCenterString(displayName, w / 2, cardY + 108);

    // ID Box
    if (empId.length() > 0) {
      tft.fillRoundRect(16, cardY + 144, w - 32, 32, 6, 0x00A0);
      tft.setTextColor(TFT_CYAN, 0x00A0);
      tft.setTextSize(2);
      tft.drawCenterString("ID: " + empId, w / 2, cardY + 151);
    }

    // Date & Time
    tft.setTextColor(TFT_YELLOW, 0x01A0);
    tft.setTextSize(2);
    if (showDate.length() > 0 && showDate != "--/--/----") {
      tft.drawCenterString("Date: " + showDate, w / 2, cardY + 188);
      tft.drawCenterString("Time: " + showTime, w / 2, cardY + 218);
      tft.drawCenterString("DOOR UNLOCKED", w / 2, cardY + 258);
      tft.fillRoundRect(24, cardY + 288, w - 48, 6, 3, TFT_GREEN);
    } else {
      tft.drawCenterString("Time: " + showTime, w / 2, cardY + 195);
      tft.drawCenterString("DOOR UNLOCKED", w / 2, cardY + 235);
      tft.fillRoundRect(24, cardY + 265, w - 48, 6, 3, TFT_GREEN);
    }
  } else {
    // ======== FULL-SCREEN LANDSCAPE (320 x 240) ========
    // 1. Header
    tft.fillRect(0, 0, 320, 42, 0x0110);
    tft.drawFastHLine(0, 41, 320, TFT_GREEN);
    tft.setTextColor(TFT_WHITE, 0x0110);
    tft.setTextSize(2);
    tft.drawCenterString("PAKIZA SOFTWARE LTD", 160, 12);

    // 2. Card (Edge-to-edge)
    tft.fillRoundRect(8, 46, 304, 188, 10, 0x01A0);
    tft.drawRoundRect(8, 46, 304, 188, 10, TFT_GREEN);

    // Title
    tft.setTextColor(TFT_GREEN, 0x01A0);
    tft.setTextSize(2);
    tft.drawCenterString("ACCESS GRANTED", 160, 56);

    // Name
    tft.fillRoundRect(16, 84, 288, 28, 6, 0x00A0);
    tft.setTextColor(TFT_WHITE, 0x00A0);
    tft.setTextSize(2);
    tft.drawCenterString(displayName, 160, 90);

    // ID
    if (empId.length() > 0) {
      tft.fillRoundRect(16, 118, 288, 26, 6, 0x00A0);
      tft.setTextColor(TFT_CYAN, 0x00A0);
      tft.setTextSize(2);
      tft.drawCenterString("ID: " + empId, 160, 123);
    }

    // Time & Date Status
    tft.setTextColor(TFT_YELLOW, 0x01A0);
    tft.setTextSize(2);
    if (showDate.length() > 0 && showDate != "--/--/----") {
      tft.drawCenterString(showDate + "  " + showTime, 160, 154);
    } else {
      tft.drawCenterString("Time: " + showTime, 160, 154);
    }

    tft.setTextSize(1);
    tft.drawCenterString("DOOR UNLOCKED", 160, 184);

    tft.fillRoundRect(30, 214, 260, 4, 2, TFT_GREEN);
  }
}

void resetLockState() {
  closeDoor();
  activeMode = false;
  manualHold = false;
  currentEmpId = "";
  currentName = "";
  currentTimeStr = "";
  currentDateStr = "";
  drawnEmpId = "";
  drawnName = "";
}

void enterIdle() {
  resetLockState();
  drawIdleScreen();
}

// ================= HELPERS & PARSERS =================
String urlDecode(String str) {
  String decoded = "";
  char temp[] = "0x00";
  int len = str.length();
  int i = 0;
  while (i < len) {
    char c = str[i];
    if (c == '+') {
      decoded += ' ';
      i++;
    } else if (c == '%' && i + 2 < len) {
      temp[2] = str[i + 1];
      temp[3] = str[i + 2];
      char val = (char)strtol(temp, NULL, 16);
      if (val != 0) {
        decoded += val;
      } else {
        decoded += c;
      }
      i += 3;
    } else {
      decoded += c;
      i++;
    }
  }
  return decoded;
}

String cleanString(String s) {
  s = urlDecode(s);
  s.replace("\"", "");
  s.replace("\\", "");
  s.replace("+", " ");
  s.trim();
  return s;
}

String getRawBody() {
  if (server.hasArg("plain"))
    return server.arg("plain");
  if (server.hasArg("payload"))
    return server.arg("payload");
  if (server.hasArg("body"))
    return server.arg("body");
  if (server.hasArg("data"))
    return server.arg("data");
  return "";
}

String extractJsonValue(const String &body, const String &key) {
  if (body.length() == 0)
    return "";

  int keyIdx = body.indexOf("\"" + key + "\"");
  if (keyIdx < 0) {
    keyIdx = body.indexOf(key);
    if (keyIdx < 0)
      return "";
  }

  int colonIdx = body.indexOf(':', keyIdx + key.length());
  if (colonIdx < 0)
    return "";

  int startIdx = colonIdx + 1;
  while (startIdx < (int)body.length() &&
         (body[startIdx] == ' ' || body[startIdx] == '\t' ||
          body[startIdx] == '\r' || body[startIdx] == '\n')) {
    startIdx++;
  }
  if (startIdx >= (int)body.length())
    return "";

  if (body[startIdx] == '\"') {
    startIdx++;
    int endIdx = body.indexOf('\"', startIdx);
    if (endIdx < 0)
      return "";
    return body.substring(startIdx, endIdx);
  } else {
    int endIdx = startIdx;
    while (endIdx < (int)body.length() && body[endIdx] != ',' &&
           body[endIdx] != '}' && body[endIdx] != ']' && body[endIdx] != '\r' &&
           body[endIdx] != '\n') {
      endIdx++;
    }
    return body.substring(startIdx, endIdx);
  }
}

void syncSystemTime(String timeStr, String dateStr) {
  if (timeStr.length() < 4)
    return;

  int hour = 0, min = 0, sec = 0;
  sscanf(timeStr.c_str(), "%d:%d:%d", &hour, &min, &sec);

  int day = 17, month = 9, year = 2026;
  if (dateStr.length() >= 8) {
    if (dateStr.indexOf('-') > 0) {
      sscanf(dateStr.c_str(), "%d-%d-%d", &day, &month, &year);
    } else if (dateStr.indexOf('/') > 0) {
      sscanf(dateStr.c_str(), "%d/%d/%d", &day, &month, &year);
    }
  }

  struct tm tm_info;
  memset(&tm_info, 0, sizeof(tm_info));
  tm_info.tm_hour = hour;
  tm_info.tm_min = min;
  tm_info.tm_sec = sec;
  tm_info.tm_year = (year >= 1970) ? (year - 1900) : (2026 - 1900);
  tm_info.tm_mon = (month >= 1 && month <= 12) ? (month - 1) : 8;
  tm_info.tm_mday = (day >= 1 && day <= 31) ? day : 17;

  time_t t = mktime(&tm_info);
  if (t != (time_t)-1) {
    struct timeval tv = {.tv_sec = t, .tv_usec = 0};
    settimeofday(&tv, NULL);
    Serial.printf(
        "[TIME] System clock synchronized to %02d:%02d:%02d %02d-%02d-%04d\n",
        hour, min, sec, tm_info.tm_mday, tm_info.tm_mon + 1,
        tm_info.tm_year + 1900);
  }
}

String getNameFromRequest(const String &body) {
  String val = "";

  // 1. HIGHER PRIORITY: Request Payload (JSON body)
  if (body.length() > 0) {
    val = extractJsonValue(body, "employee_name");
    if (val.length() == 0)
      val = extractJsonValue(body, "name");
    if (val.length() == 0)
      val = extractJsonValue(body, "emp_name");
    if (val.length() == 0)
      val = extractJsonValue(body, "empName");
    if (val.length() == 0)
      val = extractJsonValue(body, "userName");
    if (val.length() == 0)
      val = extractJsonValue(body, "user_name");
    if (val.length() == 0)
      val = extractJsonValue(body, "full_name");
    if (val.length() == 0)
      val = extractJsonValue(body, "fullName");
  }

  // 2. FALLBACK: URL Query / Form arguments
  if (val.length() == 0) {
    if (server.hasArg("employee_name"))
      val = server.arg("employee_name");
    else if (server.hasArg("name"))
      val = server.arg("name");
    else if (server.hasArg("emp_name"))
      val = server.arg("emp_name");
    else if (server.hasArg("empName"))
      val = server.arg("empName");
    else if (server.hasArg("userName"))
      val = server.arg("userName");
    else if (server.hasArg("user_name"))
      val = server.arg("user_name");
    else if (server.hasArg("full_name"))
      val = server.arg("full_name");
    else if (server.hasArg("fullName"))
      val = server.arg("fullName");
  }

  // 3. Fallback: scan all argument names
  if (val.length() == 0) {
    for (int i = 0; i < server.args(); i++) {
      String a = server.argName(i);
      a.toLowerCase();
      if (a.indexOf("name") >= 0) {
        val = server.arg(i);
        break;
      }
    }
  }

  return cleanString(val);
}

String getIdFromRequest(const String &body) {
  String val = "";

  // 1. HIGHER PRIORITY: Request Payload (JSON body)
  if (body.length() > 0) {
    val = extractJsonValue(body, "employee_id");
    if (val.length() == 0)
      val = extractJsonValue(body, "id");
    if (val.length() == 0)
      val = extractJsonValue(body, "emp_id");
    if (val.length() == 0)
      val = extractJsonValue(body, "empId");
    if (val.length() == 0)
      val = extractJsonValue(body, "emp");
    if (val.length() == 0)
      val = extractJsonValue(body, "userId");
    if (val.length() == 0)
      val = extractJsonValue(body, "user_id");
  }

  // 2. FALLBACK: URL Query / Form arguments
  if (val.length() == 0) {
    if (server.hasArg("employee_id"))
      val = server.arg("employee_id");
    else if (server.hasArg("id"))
      val = server.arg("id");
    else if (server.hasArg("emp_id"))
      val = server.arg("emp_id");
    else if (server.hasArg("empId"))
      val = server.arg("empId");
    else if (server.hasArg("emp"))
      val = server.arg("emp");
    else if (server.hasArg("userId"))
      val = server.arg("userId");
    else if (server.hasArg("user_id"))
      val = server.arg("user_id");
  }

  // 3. Fallback: scan all argument names
  if (val.length() == 0) {
    for (int i = 0; i < server.args(); i++) {
      String a = server.argName(i);
      a.toLowerCase();
      if ((a.indexOf("id") >= 0 || a.indexOf("emp") >= 0) &&
          a.indexOf("url") < 0 && a.indexOf("pic") < 0) {
        val = server.arg(i);
        break;
      }
    }
  }

  return cleanString(val);
}

String getTimeFromRequest(const String &body) {
  String val = "";

  // 1. HIGHER PRIORITY: Request Payload (JSON body)
  if (body.length() > 0) {
    val = extractJsonValue(body, "time");
    if (val.length() == 0)
      val = extractJsonValue(body, "timestamp");
    if (val.length() == 0)
      val = extractJsonValue(body, "time_str");
    if (val.length() == 0)
      val = extractJsonValue(body, "datetime");
  }

  // 2. FALLBACK: URL Query / Form arguments
  if (val.length() == 0) {
    if (server.hasArg("time"))
      val = server.arg("time");
    else if (server.hasArg("time_str"))
      val = server.arg("time_str");
    else if (server.hasArg("timestamp"))
      val = server.arg("timestamp");
    else if (server.hasArg("datetime"))
      val = server.arg("datetime");
  }

  return cleanString(val);
}

String getDateFromRequest(const String &body) {
  String val = "";

  // 1. HIGHER PRIORITY: Request Payload (JSON body)
  if (body.length() > 0) {
    val = extractJsonValue(body, "date");
    if (val.length() == 0)
      val = extractJsonValue(body, "date_str");
    if (val.length() == 0)
      val = extractJsonValue(body, "date_time");
  }

  // 2. FALLBACK: URL Query / Form arguments
  if (val.length() == 0) {
    if (server.hasArg("date"))
      val = server.arg("date");
    else if (server.hasArg("date_str"))
      val = server.arg("date_str");
  }

  return cleanString(val);
}

int findRecentUser(String empId, String name) {
  for (int i = 0; i < recentUserCount; i++) {
    if (empId.length() > 0 && recentUsers[i].empId == empId)
      return i;
    if (name.length() > 0 && recentUsers[i].name == name)
      return i;
  }
  return -1;
}

void addOrUpdateRecentUser(String empId, String name, unsigned long uTime) {
  int idx = findRecentUser(empId, name);
  if (idx >= 0) {
    recentUsers[idx].unlockTime = uTime;
    if (name.length() > 0)
      recentUsers[idx].name = name;
    if (empId.length() > 0)
      recentUsers[idx].empId = empId;
    return;
  }
  if (recentUserCount < MAX_RECENT) {
    recentUsers[recentUserCount++] = {empId, name, uTime};
  } else {
    int oldest = 0;
    for (int i = 1; i < MAX_RECENT; i++)
      if (recentUsers[i].unlockTime < recentUsers[oldest].unlockTime)
        oldest = i;
    recentUsers[oldest] = {empId, name, uTime};
  }
}

void sendJsonResponse(int code, const String &json) {
  server.sendHeader(
      "Connection",
      "close"); // FIX: close socket immediately to prevent socket exhaustion
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.sendHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  server.sendHeader("Access-Control-Allow-Headers", "Content-Type");
  server.send(code, "application/json", json);
}

String buildStatusJson(bool success = true, const String &msg = "") {
  unsigned long remainingMs = 0;
  if (activeMode && !manualHold) {
    unsigned long elapsed = millis() - actionStart;
    remainingMs = (elapsed < UNLOCK_DURATION) ? (UNLOCK_DURATION - elapsed) : 0;
  }
  String json = "{";
  json += "\"status\":\"" + String(success ? "success" : "failure") + "\",";
  json += "\"success\":" + String(success ? "true" : "false") + ",";
  if (msg.length() > 0)
    json += "\"message\":\"" + msg + "\",";
  json += "\"locked\":" + String(activeMode ? "false" : "true") + ",";
  json += "\"unlocked\":" + String(activeMode ? "true" : "false") + ",";
  json += "\"manual_hold\":" + String(manualHold ? "true" : "false") + ",";
  json += "\"remaining_ms\":" + String(remainingMs) + ",";
  json += "\"employee_id\":\"" + currentEmpId + "\",";
  json += "\"employee_name\":\"" + currentName + "\",";
  json += "\"time\":\"" + currentTimeStr + "\",";
  json += "\"date\":\"" + currentDateStr + "\",";
  json += "\"ip\":\"" + WiFi.localIP().toString() + "\",";
  json += "\"configured_ip\":\"" + local_IP.toString() + "\",";
  json += "\"subnet\":\"" + subnet.toString() + "\",";
  json += "\"gateway\":\"" + gateway.toString() + "\",";
  json += "\"dns1\":\"" + dns1.toString() + "\",";
  json += "\"dns2\":\"" + dns2.toString() + "\",";
  json += "\"wifi\":\"" +
          String(WiFi.status() == WL_CONNECTED ? "connected" : "disconnected") +
          "\",";
  json += "\"rssi\":" + String(WiFi.RSSI()) + ",";
  json += "\"unlock_duration_ms\":" + String(UNLOCK_DURATION) + ",";
  json += "\"cooldown_ms\":" + String(SAME_PERSON_COOLDOWN) + ",";
  json += "\"rotation\":" + String(currentRotation) + ",";
  json += "\"invert\":" + String(invertDisplayState ? "true" : "false") + ",";
  json += "\"ping_target\":\"" + String(PING_TARGET_IP) + "\",";
  json += "\"ping_status\":\"" + String(lastPingSummary) + "\",";
  json += "\"ping_results\":{";
  json += "\"ip\":\"" + String(pingResults[0]) + "\",";
  json += "\"gateway\":\"" + String(pingResults[1]) + "\",";
  json += "\"dns1\":\"" + String(pingResults[2]) + "\",";
  json += "\"dns2\":\"" + String(pingResults[3]) + "\"},";
  json += "\"recent_users\":[";
  unsigned long nowMs = millis();
  int recentAdded = 0;
  for (int i = recentUserCount - 1; i >= 0 && recentAdded < 5; i--) {
    if (recentAdded > 0)
      json += ",";
    json += "{\"id\":\"" + recentUsers[i].empId + "\",";
    json += "\"name\":\"" + recentUsers[i].name + "\",";
    json += "\"age_sec\":" +
            String((nowMs - recentUsers[i].unlockTime) / 1000) + "}";
    recentAdded++;
  }
  json += "],";
  json += "\"uptime_sec\":" + String(millis() / 1000);
  json += "}";
  return json;
}

void sendResponse(int code, bool success, const String &msg,
                  const String &empId = "", const String &name = "",
                  const String &timeStr = "", const String &dateStr = "") {
  String json = "{";
  json += "\"status\":\"" + String(success ? "success" : "failure") + "\",";
  json += "\"success\":" + String(success ? "true" : "false") + ",";
  json += "\"message\":\"" + msg + "\"";
  if (empId.length() > 0)
    json += ",\"employee_id\":\"" + empId + "\"";
  if (name.length() > 0)
    json += ",\"employee_name\":\"" + name + "\"";
  if (timeStr.length() > 0)
    json += ",\"time\":\"" + timeStr + "\"";
  if (dateStr.length() > 0)
    json += ",\"date\":\"" + dateStr + "\"";
  json += "}";
  sendJsonResponse(code, json);
}

void processUnlockRequest(const char *source) {
  // FIX: Read request body ONCE to prevent repeated heap allocations
  String body = getRawBody();
  String empId = getIdFromRequest(body);
  String name = getNameFromRequest(body);
  String reqTime = getTimeFromRequest(body);
  String reqDate = getDateFromRequest(body);

  if (reqTime.length() > 0 || reqDate.length() > 0) {
    if (lastTimeSyncMs == 0 || millis() - lastTimeSyncMs >= 60000) {
      syncSystemTime(reqTime, reqDate);
      lastTimeSyncMs = millis();
    }
    currentTimeStr = reqTime;
    currentDateStr = reqDate;
  } else {
    currentTimeStr = getCurrentTime();
    currentDateStr = getCurrentDate();
  }

  Serial.printf(
      "[REQ] Source: %s, ID: '%s', Name: '%s', Time: '%s', Date: '%s'\n",
      source, empId.c_str(), name.c_str(), reqTime.c_str(), reqDate.c_str());

  if (name.length() == 0 && empId.length() > 0) {
    if (empId == currentEmpId && currentName.length() > 0)
      name = currentName;
    else {
      int r = findRecentUser(empId, "");
      if (r >= 0)
        name = recentUsers[r].name;
    }
  }

  // Same-person cooldown check (non-blocking millis(), protected by TWDT)
  int userIdx = findRecentUser(empId, name);
  bool isOnCooldown = false;
  if (userIdx >= 0 && (empId.length() > 0 || name.length() > 0)) {
    if (millis() - recentUsers[userIdx].unlockTime < SAME_PERSON_COOLDOWN)
      isOnCooldown = true;
  }

  if (activeMode && isOnCooldown) {
    Serial.printf("[LOCK] Door already unlocked (cooldown active for '%s')\n",
                  name.length() > 0 ? name.c_str() : empId.c_str());
    sendResponse(200, true, "DOOR UNLOCKED", currentEmpId, currentName,
                 currentTimeStr, currentDateStr);
    return;
  }

  if (!activeMode && isOnCooldown) {
    Serial.printf("[LOCK] Request ignored - cooldown active for '%s'\n",
                  name.length() > 0 ? name.c_str() : empId.c_str());
    sendResponse(200, false, "COOLDOWN ACTIVE", empId, name);
    return;
  }

  bool isHold = (server.hasArg("hold") && server.arg("hold") == "1") ||
                (server.hasArg("manual") && server.arg("manual") == "1");

  if (activeMode) {
    addOrUpdateRecentUser(empId, name, millis());
    if (isHold)
      manualHold = true;
    sendResponse(200, true, "DOOR UNLOCKED", empId, name, currentTimeStr,
                 currentDateStr);
    bool personChanged = (empId != drawnEmpId || name != drawnName);
    if (personChanged && millis() - lastDisplayDrawMs >= 2500) {
      currentEmpId = empId;
      currentName = name;
      drawnEmpId = empId;
      drawnName = name;
      lastDisplayDrawMs = millis();
      feedWatchdog();
      drawAccessCard(name, empId, currentTimeStr, currentDateStr);
      feedWatchdog();
    }
    return;
  }

  currentEmpId = empId;
  currentName = name;
  addOrUpdateRecentUser(empId, name, millis());

  manualHold = isHold;

  openDoor();
  actionStart = millis();
  activeMode = true;
  if (manualHold) {
    Serial.println("[LOCK] Manual HOLD ON -> door stays unlocked until /off");
  } else {
    Serial.printf("[LOCK] Auto-lock scheduled in %lu ms\n", UNLOCK_DURATION);
  }

  // FIX: Send HTTP response immediately (<2ms) before performing slow SPI
  // display draw
  sendResponse(200, true, "DOOR UNLOCKED", empId, name, currentTimeStr,
               currentDateStr);

  // Render to display after HTTP response has been sent
  drawnEmpId = empId;
  drawnName = name;
  lastDisplayDrawMs = millis();
  feedWatchdog();
  drawAccessCard(name, empId, currentTimeStr, currentDateStr);
  feedWatchdog();
}

void handleOn() {
  bool isManual = (server.hasArg("hold") && server.arg("hold") == "1") ||
                  (server.hasArg("manual") && server.arg("manual") == "1") ||
                  (server.hasArg("source") && server.arg("source") == "app");
  if (isManual) {
    bool isHold = (server.hasArg("hold") && server.arg("hold") == "1") ||
                  (server.hasArg("manual") && server.arg("manual") == "1");
    currentEmpId = server.hasArg("id") ? server.arg("id") : "";
    currentName = server.hasArg("name") ? server.arg("name")
                                        : (isHold ? "MANUAL ON" : "MOBILE APP");
    currentTimeStr = getCurrentTime();
    currentDateStr = getCurrentDate();
    manualHold = isHold;
    openDoor();
    actionStart = millis();
    activeMode = true;
    Serial.printf("[LOCK] App UNLOCK (%s)\n",
                  manualHold ? "MANUAL HOLD" : "10s TIMER");
    sendJsonResponse(200, buildStatusJson(true, "DOOR UNLOCKED"));
    drawnEmpId = currentEmpId;
    drawnName = currentName;
    lastDisplayDrawMs = millis();
    drawAccessCard(currentName, currentEmpId, currentTimeStr, currentDateStr);
    return;
  }
  processUnlockRequest("/on");
}
void handleSilent() { processUnlockRequest("/silent"); }
void handleOff() {
  Serial.println("[LOCK] Manual OFF/LOCK requested via HTTP");
  resetLockState();
  sendJsonResponse(200, buildStatusJson(true, "DOOR LOCKED"));
  drawIdleScreen();
}
void handleStatus() {
  sendJsonResponse(
      200, buildStatusJson(true, activeMode ? "DOOR UNLOCKED" : "DOOR LOCKED"));
}
void handlePing() {
  startPingCheck();
  sendJsonResponse(200, buildStatusJson(true, "PING TRIGGERED"));
}
void loadStoredSettings() {
  if (!prefs.begin("doorlock", true)) {
    return;
  }
  String sIp = prefs.getString("ip", "");
  String sMask = prefs.getString("subnet", "");
  String sGw = prefs.getString("gateway", "");
  String sDns1 = prefs.getString("dns1", "");
  String sDns2 = prefs.getString("dns2", "");
  UNLOCK_DURATION = prefs.getULong("unlock_ms", UNLOCK_DURATION);
  SAME_PERSON_COOLDOWN = prefs.getULong("cooldown_ms", SAME_PERSON_COOLDOWN);
  currentRotation = prefs.getInt("rotation", currentRotation);
  invertDisplayState = prefs.getBool("invert", invertDisplayState);
  prefs.end();

  IPAddress parsed;
  if (sIp.length() > 0 && parsed.fromString(sIp))
    local_IP = parsed;
  if (sMask.length() > 0 && parsed.fromString(sMask))
    subnet = parsed;
  if (sGw.length() > 0 && parsed.fromString(sGw))
    gateway = parsed;
  if (sDns1.length() > 0 && parsed.fromString(sDns1))
    dns1 = parsed;
  if (sDns2.length() > 0 && parsed.fromString(sDns2))
    dns2 = parsed;
}

void handleNetworkConfig() {
  String body = getRawBody();
  String sIp = server.hasArg("ip") ? server.arg("ip") : extractJsonValue(body, "ip");
  String sMask = server.hasArg("subnet") ? server.arg("subnet") : extractJsonValue(body, "subnet");
  if (sMask.length() == 0)
    sMask = server.hasArg("mask") ? server.arg("mask") : extractJsonValue(body, "mask");
  String sGw = server.hasArg("gateway") ? server.arg("gateway") : extractJsonValue(body, "gateway");
  String sDns1 = server.hasArg("dns1") ? server.arg("dns1") : extractJsonValue(body, "dns1");
  String sDns2 = server.hasArg("dns2") ? server.arg("dns2") : extractJsonValue(body, "dns2");

  IPAddress newIp = local_IP, newMask = subnet, newGw = gateway, newDns1 = dns1, newDns2 = dns2;
  if (sIp.length() > 0 && !newIp.fromString(sIp)) {
    sendJsonResponse(400, buildStatusJson(false, "Invalid IP address"));
    return;
  }
  if (sMask.length() > 0 && !newMask.fromString(sMask)) {
    sendJsonResponse(400, buildStatusJson(false, "Invalid Subnet Mask"));
    return;
  }
  if (sGw.length() > 0 && !newGw.fromString(sGw)) {
    sendJsonResponse(400, buildStatusJson(false, "Invalid Gateway address"));
    return;
  }
  if (sDns1.length() > 0 && !newDns1.fromString(sDns1)) {
    sendJsonResponse(400, buildStatusJson(false, "Invalid DNS1 address"));
    return;
  }
  if (sDns2.length() > 0 && !newDns2.fromString(sDns2)) {
    sendJsonResponse(400, buildStatusJson(false, "Invalid DNS2 address"));
    return;
  }

  local_IP = newIp;
  subnet = newMask;
  gateway = newGw;
  dns1 = newDns1;
  dns2 = newDns2;

  prefs.begin("doorlock", false);
  prefs.putString("ip", local_IP.toString());
  prefs.putString("subnet", subnet.toString());
  prefs.putString("gateway", gateway.toString());
  prefs.putString("dns1", dns1.toString());
  prefs.putString("dns2", dns2.toString());
  prefs.end();

  Serial.printf("[NET] Saved config -> IP:%s Mask:%s GW:%s DNS1:%s DNS2:%s\n",
                local_IP.toString().c_str(), subnet.toString().c_str(),
                gateway.toString().c_str(), dns1.toString().c_str(),
                dns2.toString().c_str());

  bool applyNow = (server.hasArg("apply") && server.arg("apply") == "1") ||
                  extractJsonValue(body, "apply") == "1" ||
                  extractJsonValue(body, "apply") == "true";

  sendJsonResponse(200,
                   buildStatusJson(true, applyNow ? "SAVED AND REBOOTING"
                                                  : "NETWORK CONFIG SAVED"));
  if (applyNow) {
    pendingReboot = true;
    rebootAtMs = millis() + 300;
  }
}

void handleLockConfig() {
  if (server.hasArg("unlock_ms")) {
    long v = server.arg("unlock_ms").toInt();
    if (v >= 1000 && v <= 120000)
      UNLOCK_DURATION = (unsigned long)v;
  }
  if (server.hasArg("cooldown_ms")) {
    long v = server.arg("cooldown_ms").toInt();
    if (v >= 0 && v <= 120000)
      SAME_PERSON_COOLDOWN = (unsigned long)v;
  }
  prefs.begin("doorlock", false);
  prefs.putULong("unlock_ms", UNLOCK_DURATION);
  prefs.putULong("cooldown_ms", SAME_PERSON_COOLDOWN);
  prefs.end();
  Serial.printf("[CFG] Updated lock timing -> unlock=%lums cooldown=%lums\n",
                UNLOCK_DURATION, SAME_PERSON_COOLDOWN);
  sendJsonResponse(200, buildStatusJson(true, "LOCK SETTINGS SAVED"));
}

void handleRecentUsers() {
  String json = "{\"users\":[";
  unsigned long now = millis();
  int added = 0;
  for (int i = recentUserCount - 1; i >= 0; i--) {
    if (added > 0)
      json += ",";
    json += "{\"id\":\"" + recentUsers[i].empId + "\",";
    json += "\"name\":\"" + recentUsers[i].name + "\",";
    json += "\"age_sec\":" +
            String((now - recentUsers[i].unlockTime) / 1000) + "}";
    added++;
  }
  json += "]}";
  sendJsonResponse(200, json);
}

void handleReboot() {
  Serial.println("[SYS] Reboot requested via HTTP");
  sendJsonResponse(200, buildStatusJson(true, "REBOOTING"));
  pendingReboot = true;
  rebootAtMs = millis() + 300;
}

void handleRotation() {
  if (server.hasArg("r")) {
    currentRotation = server.arg("r").toInt() % 4;
    prefs.begin("doorlock", false);
    prefs.putInt("rotation", currentRotation);
    prefs.end();
  }
  tft.setRotation(currentRotation);
  if (activeMode) {
    drawAccessCard(currentName, currentEmpId, currentTimeStr, currentDateStr);
  } else {
    drawIdleScreen();
  }
  feedWatchdog();
  sendJsonResponse(200, buildStatusJson(true, "ROTATION UPDATED"));
}

void handleInvert() {
  bool inv = true;
  if (server.hasArg("mode")) {
    inv = (server.arg("mode").toInt() == 1);
  }
  invertDisplayState = inv;
  prefs.begin("doorlock", false);
  prefs.putBool("invert", invertDisplayState);
  prefs.end();
  tft.invertDisplay(inv);
  if (activeMode) {
    drawAccessCard(currentName, currentEmpId, currentTimeStr, currentDateStr);
  } else {
    drawIdleScreen();
  }
  feedWatchdog();
  sendJsonResponse(200, buildStatusJson(true, inv ? "INVERT ON" : "INVERT OFF"));
}

void setup() {
  Serial.begin(115200);
  Serial.println("\n[SYS] Booting Door Lock System...");
  Serial.printf("[SYS] Reset reason: %d\n", (int)esp_reset_reason());

  pinMode(RELAY_PIN, OUTPUT);
  pinMode(GREEN_LED, OUTPUT);

  // Turn ON Backlight (Active-LOW on CYD)
  pinMode(21, OUTPUT);
  digitalWrite(21, LOW);
  pinMode(27, OUTPUT);
  digitalWrite(27, HIGH);
  pinMode(16, OUTPUT);
  digitalWrite(16, HIGH);

  closeDoor();
  loadStoredSettings();

  tft.init();
  tft.setRotation(currentRotation);
  tft.invertDisplay(invertDisplayState);
  tft.fillScreen(TFT_BLACK);

  configTime(6 * 3600, 0, "pool.ntp.org");

  WiFi.persistent(false);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.config(local_IP, gateway, subnet, dns1, dns2);
  WiFi.begin(ssid, password);
  WiFi.setSleep(false); // FIX: Disable WiFi modem sleep to eliminate connection
                        // latency and dropped SYNs
  Serial.print("[WIFI] Connecting");
  unsigned long wifiStart = millis();
  unsigned long lastDot = 0;
  while (WiFi.status() != WL_CONNECTED && millis() - wifiStart < 15000) {
    vTaskDelay(pdMS_TO_TICKS(10));
    if (millis() - lastDot >= 300) {
      lastDot = millis();
      Serial.print(".");
    }
  }
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\n[WIFI] Connected");
    Serial.print("[WIFI] IP Address: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println("\n[WIFI] Initial connect timed out - continuing & auto-reconnecting");
  }

  server.on("/on", handleOn);
  server.on("/off", handleOff);
  server.on("/lock", handleOff);
  server.on("/status", handleStatus);
  server.on("/silent", handleSilent);
  server.on("/unlock", handleOn);
  server.on("/open", handleOn);
  server.on("/ping", handlePing);
  server.on("/config/network", handleNetworkConfig);
  server.on("/config/lock", handleLockConfig);
  server.on("/recent", handleRecentUsers);
  server.on("/reboot", handleReboot);
  server.on("/rotation", handleRotation);
  server.on("/invert", handleInvert);
  server.onNotFound([]() {
    sendJsonResponse(404, buildStatusJson(false, "Endpoint not found"));
  });
  server.enableDelay(false);
  server.begin();

  enterIdle();

  // Configure ESP32 Task Watchdog Timer (8s timeout, auto-reset on hang)
  esp_task_wdt_config_t twdtConfig = {
      .timeout_ms = 8000,
      .idle_core_mask = (1 << 0),
      .trigger_panic = true,
  };
  if (esp_task_wdt_reconfigure(&twdtConfig) == ESP_ERR_INVALID_STATE) {
    esp_task_wdt_init(&twdtConfig);
  }
  if (esp_task_wdt_add(NULL) == ESP_OK) {
    wdtSubscribed = true;
    Serial.println("[WDT] Task Watchdog enabled (8000 ms)");
  }

  Serial.println("[SYS] HTTP server started. Door Lock System READY!");
  startPingCheck();
}

void loop() {
  feedWatchdog();
  server.handleClient();

  static unsigned long lastWifiCheck = 0;
  if (WiFi.status() != WL_CONNECTED && millis() - lastWifiCheck >= 10000) {
    lastWifiCheck = millis();
    Serial.println("[WIFI] Disconnected - attempting reconnect...");
    WiFi.reconnect();
  }

  if (pendingReboot && millis() >= rebootAtMs) {
    Serial.println("[SYS] Restarting now...");
    ESP.restart();
  }
  if (activeMode && !manualHold && millis() - actionStart >= UNLOCK_DURATION) {
    Serial.println("[LOCK] Unlock duration elapsed -> returning to idle");
    enterIdle();
    feedWatchdog();
  }

  if (pingSessionDone) {
    pingSessionDone = false;
    if (pingHandle != nullptr) {
      esp_ping_stop(pingHandle);
      esp_ping_delete_session(pingHandle);
      pingHandle = nullptr;
    }
    int nextIdx = currentPingIdx + 1;
    if (nextIdx < PING_TARGET_COUNT) {
      startPingTarget(nextIdx);
    } else {
      pingInProgress = false;
      Serial.printf(
          "[PING] Sweep complete -> 10.1.11.250: %s | 10.1.11.254: %s | "
          "172.16.60.9: %s | 172.16.60.8: %s\n",
          pingResults[0], pingResults[1], pingResults[2], pingResults[3]);
    }
  }

  static unsigned long lastHeartbeat = 0;
  if (millis() - lastHeartbeat >= 5000) {
    lastHeartbeat = millis();
    Serial.printf(
        "[STATUS] Door: %s | WiFi: %s | IP: %s | Ping [250:%s, 254:%s, "
        "DNS9:%s, DNS8:%s] | Uptime: %lus\n",
        activeMode ? "UNLOCKED" : "LOCKED",
        WiFi.status() == WL_CONNECTED ? "OK" : "DISCONNECTED",
        WiFi.localIP().toString().c_str(), pingResults[0], pingResults[1],
        pingResults[2], pingResults[3], millis() / 1000);
  }
}
