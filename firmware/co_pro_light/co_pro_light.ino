#include <Wire.h>
#include <GxEPD2_BW.h>
#include <Adafruit_GFX.h>
#include <Fonts/FreeMonoBold9pt7b.h>
#include <TimeLib.h>
#include <WiFi.h>
#include <NTPClient.h>
#include <WiFiUdp.h>
#include <HTTPClient.h>
#include <vector>

// ─── Hardware ────────────────────────────────────────────────────────────────
#define BUTTON_PIN 21

GxEPD2_BW<GxEPD2_420_GDEY042T81, GxEPD2_420_GDEY042T81::HEIGHT>
  display(GxEPD2_420_GDEY042T81(5, 17, 16, 4));

// ─── Network ─────────────────────────────────────────────────────────────────
const char* SSID         = ""; // Your WiFi SSID
const char* PASSWORD     = ""; // Your WiFi password
const char* URL_SENSORS  = "http://192.168.1.X/sensors.txt";
const char* URL_CALENDAR = "http://192.168.1.X/calendar.txt";

// Offset 0: NTPClient returns UTC; local time (CET/CEST) is computed manually
WiFiUDP   ntpUDP;
NTPClient timeClient(ntpUDP, "pool.ntp.org", 0, 60000);

// ─── Timing ──────────────────────────────────────────────────────────────────
const unsigned long NTP_INTERVAL      = 3600UL * 1000;
const unsigned long CALENDAR_INTERVAL = 3600UL * 1000;
const unsigned long WIFI_TIMEOUT_MS   = 10000;
const unsigned long LONG_PRESS_MS     = 1000;

// ─── Display Rotation Compensation ───────────────────────────────────────────
// Vertical shift (in pixels) applied to the right edge relative to the left
// edge across the 400px display width:
//   0.0f = no rotation (default)
//   > 0  = rotate clockwise (compensates for a panel tilted upward on the right)
//   < 0  = rotate counter-clockwise
const float TILT_PX = 0.0f;
const float ROT_CX  = 200.0f;
const float ROT_CY  = 150.0f;

// ─── Display Layout ──────────────────────────────────────────────────────────
const int X_SHIFT           = 15;
const int X_OFFSET          = 45 + X_SHIFT;
const int Y_OFFSET          = 75;
const int CELL_W            = 45;
const int CELL_H            = 30;
const int MAX_WIDTH         = 380;
const int LINE_HEIGHT       = 15; // Sensor view line spacing
const int EVENT_LINE_HEIGHT = 18; // Event list line spacing
const int CHAR_W            = 11; // FreeMonoBold9pt character width
const int MAX_EVENT_LINES   = 3;  // Max lines shown in the bottom event list

// ─── Localization ────────────────────────────────────────────────────────────
const char* MONTHS[] = {
  "January", "February", "March", "April", "May", "June",
  "July", "August", "September", "October", "November", "December"
};
const char* DAYS[]       = { "M", "T", "W", "T", "F", "S", "S" }; // Mon..Sun
const int   MONTH_DAYS[] = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 };

// ─── State ───────────────────────────────────────────────────────────────────
bool          showSensorsMode     = false;
int           currentMonth        = 1;
int           currentYear         = -1;
int           currentDay          = -1;
unsigned long lastSync            = 0;
unsigned long lastCalendarRefresh = 0;

// ─── Event Struct ────────────────────────────────────────────────────────────
struct CalendarEvent {
  int    day, month, year;
  String text;
  std::vector<String> tags;
};
std::vector<CalendarEvent> events;

// ═════════════════════════════════════════════════════════════════════════════
// Software Rotation (word-by-word / cell-by-cell to keep glyphs sharp)
// ═════════════════════════════════════════════════════════════════════════════

int rotX(float x, float y) {
  float a = TILT_PX / 400.0f;
  return (int)roundf(ROT_CX + (x - ROT_CX) * cosf(a) - (y - ROT_CY) * sinf(a));
}

int rotY(float x, float y) {
  float a = TILT_PX / 400.0f;
  return (int)roundf(ROT_CY + (x - ROT_CX) * sinf(a) + (y - ROT_CY) * cosf(a));
}

// Prints text word by word: each word stays level and crisp,
// while vertical stepping happens only across spaces between words.
void printTiltWords(int x, int y, const char* text) {
  int cx = x;
  int i  = 0;
  while (text[i] != '\0') {
    if (text[i] == ' ') {
      cx += CHAR_W;
      i++;
      continue;
    }
    if ((uint8_t)text[i] < 0x20) { // Skip \r and non-printable bytes
      i++;
      continue;
    }
    String word = "";
    while (text[i] != '\0' && text[i] != ' ' && (uint8_t)text[i] >= 0x20) {
      word += text[i++];
    }
    int midX = cx + ((int)word.length() * CHAR_W) / 2;
    int rx   = rotX(cx, y);
    int ry   = rotY(midX, y);
    display.setCursor(rx, ry);
    display.print(word);
    int adv = display.getCursorX() - rx;
    cx += (adv > 0) ? adv : (int)word.length() * CHAR_W;
  }
}

void printTiltWords(int x, int y, const String& s) {
  printTiltWords(x, y, s.c_str());
}

// ═════════════════════════════════════════════════════════════════════════════
// Calendar Utilities
// ═════════════════════════════════════════════════════════════════════════════

bool isLeapYear(int y) {
  return (y % 4 == 0) && (y % 100 != 0 || y % 400 == 0);
}

int getDaysInMonth(int m, int y) {
  return (m == 2 && isLeapYear(y)) ? 29 : MONTH_DAYS[m - 1];
}

// Day of year (1-366) — used by isoWeekNumber
int dayOfYear(time_t t) {
  tmElements_t tm;
  breakTime(t, tm);
  int total = tm.Day;
  int y     = tmYearToCalendar(tm.Year);
  for (int i = 1; i < tm.Month; i++) {
    total += MONTH_DAYS[i - 1];
    if (i == 2 && isLeapYear(y)) total++;
  }
  return total;
}

// Weekday of the 1st of the month: 0=Mon ... 6=Sun
int firstWeekdayOfMonth(int m, int y) {
  tmElements_t tm = {};
  tm.Day   = 1;
  tm.Month = m;
  tm.Year  = CalendarYrToTm(y);
  return (weekday(makeTime(tm)) + 5) % 7;
}

// ISO 8601 week number: anchored on Thursday (week 1 contains the first Thursday)
int isoWeekNumber(int d, int m, int y) {
  tmElements_t tm = {};
  tm.Day   = d;
  tm.Month = m;
  tm.Year  = CalendarYrToTm(y);
  time_t t = makeTime(tm);

  int    dow      = (weekday(t) + 5) % 7;         // 0=Mon, 6=Sun
  time_t thursday = t + (long)(3 - dow) * 86400L; // Thursday of the same week

  return (dayOfYear(thursday) - 1) / 7 + 1;
}

// ─── Local Time (Automatic CET/CEST) ─────────────────────────────────────────

// Last Sunday of a 31-day month (March/October) at 01:00 UTC
time_t lastSunday01UTC(int y, int m) {
  tmElements_t tm = {};
  tm.Year  = CalendarYrToTm(y);
  tm.Month = m;
  tm.Day   = 31;
  tm.Hour  = 1;
  time_t t = makeTime(tm);
  return t - (long)(weekday(t) - 1) * 86400L; // weekday(): 1=Sunday
}

// Offset in seconds from UTC: +1h in winter (CET), +2h during DST (CEST)
long localUtcOffset(time_t utc) {
  tmElements_t tm;
  breakTime(utc, tm);
  int  y   = tmYearToCalendar(tm.Year);
  bool dst = utc >= lastSunday01UTC(y, 3) &&
             utc <  lastSunday01UTC(y, 10);
  return dst ? 7200L : 3600L;
}

void syncLocalTime() {
  time_t utc = timeClient.getEpochTime();
  setTime(utc + localUtcOffset(utc));
}

// ─── Tag Utilities ───────────────────────────────────────────────────────────

bool hasTag(const std::vector<String>& tags, const char* val) {
  for (const auto& t : tags) {
    String tl = t; tl.toLowerCase();
    if (tl == val) return true;
  }
  return false;
}

bool hasTagPrefix(const std::vector<String>& tags, const char* prefix) {
  for (const auto& t : tags) {
    String tl = t; tl.toLowerCase();
    if (tl.startsWith(prefix)) return true;
  }
  return false;
}

// Operational tags: rendered as symbols on the calendar day and hidden from the bottom text list
bool isOperationalEvent(const std::vector<String>& tags) {
  return hasTag(tags, "dayoff")       ||
         hasTag(tags, "office")       ||
         hasTag(tags, "shift")        ||
         hasTagPrefix(tags, "oncall");
}

// ═════════════════════════════════════════════════════════════════════════════
// WiFi & HTTP Helpers
// ═════════════════════════════════════════════════════════════════════════════

bool ensureWiFi() {
  if (WiFi.status() == WL_CONNECTED) return true;
  WiFi.disconnect();
  WiFi.begin(SSID, PASSWORD);
  unsigned long t = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - t < WIFI_TIMEOUT_MS)
    delay(500);
  return WiFi.status() == WL_CONNECTED;
}

String httpGet(const char* url) {
  if (!ensureWiFi()) return "";
  HTTPClient http;
  http.begin(url);
  String payload = (http.GET() == HTTP_CODE_OK) ? http.getString() : "";
  http.end();
  return payload;
}

// ═════════════════════════════════════════════════════════════════════════════
// Calendar File Parser
// Expected format per line: "DD/MM Event text" or "DD/MM/YY Event text"
// ═════════════════════════════════════════════════════════════════════════════

void parseCalendar() {
  String txt = httpGet(URL_CALENDAR);
  events.clear();
  if (txt.length() == 0) return;

  int start = 0;
  while (start < (int)txt.length()) {
    int len = txt.substring(start).indexOf('\n');
    if (len == -1) len = txt.length() - start;
    String line = txt.substring(start, start + len);
    start += len + 1;
    line.trim();
    if (line.length() < 6) continue;

    int    evDay   = line.substring(0, 2).toInt();
    int    evMonth = line.substring(3, 5).toInt();
    int    evYear;
    String rest;

    if (line.length() >= 8 && line.charAt(5) == '/' &&
        isDigit(line.charAt(6)) && isDigit(line.charAt(7))) {
      evYear = 2000 + line.substring(6, 8).toInt();
      rest   = line.substring(9);
    } else {
      evYear = (currentYear > 0) ? currentYear : year();
      rest   = line.substring(6);
    }

    std::vector<String> tags;
    for (int pos = 0; pos < (int)rest.length(); ) {
      int sp = rest.indexOf(' ', pos);
      if (sp == -1) sp = rest.length();
      tags.push_back(rest.substring(pos, sp));
      pos = sp + 1;
    }
    events.push_back({evDay, evMonth, evYear, line, tags});
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Sensor View
// ═════════════════════════════════════════════════════════════════════════════

void showSensors() {
  String payload = httpGet(URL_SENSORS);

  display.setRotation(0);
  display.setFont(&FreeMonoBold9pt7b);
  display.setTextWrap(false);
  display.setTextColor(GxEPD_BLACK);
  display.setFullWindow();
  display.firstPage();
  do {
    display.fillScreen(GxEPD_WHITE);
    int y = 24;
    if (payload.length() == 0) {
      printTiltWords(10, y, "Error: sensors unavailable");
    } else {
      int start = 0;
      while (start < (int)payload.length() && y < display.height() - LINE_HEIGHT) {
        int len = payload.substring(start).indexOf('\n');
        if (len == -1) len = payload.length() - start;
        if (len > 255) len = 255;
        char buf[256];
        payload.substring(start, start + len).toCharArray(buf, sizeof(buf));
        printTiltWords(10, y, buf);
        y     += LINE_HEIGHT;
        start += len + 1;
      }
    }
  } while (display.nextPage());
  display.hibernate();
}

// ═════════════════════════════════════════════════════════════════════════════
// Calendar Rendering
// ═════════════════════════════════════════════════════════════════════════════

// Draws custom geometric markers around/under days matching operational tags.
// cellX = left edge of cell, numX = actual digit X (single digits are centered)
void drawDayMarkers(int dayNum, int cellX, int numX, int y,
                    const std::vector<String>& tags) {
  char buf[4];
  sprintf(buf, "%d", dayNum);
  int rxNum = rotX(numX, y);
  int ryNum = rotY(numX + CHAR_W / 2, y);

  int16_t  bx, by;
  uint16_t bw, bh;
  display.getTextBounds(buf, rxNum, ryNum, &bx, &by, &bw, &bh);

  if (hasTag(tags, "dayoff")) {
    display.drawRect(bx - 4, by - 4, bw + 8, bh + 8, GxEPD_BLACK);
  }
  if (hasTag(tags, "office")) {
    display.drawLine(rotX(cellX - 2,  y + 4), rotY(cellX - 2,  y + 4),
                     rotX(cellX + 22, y + 4), rotY(cellX + 22, y + 4),
                     GxEPD_BLACK);
  }
  if (hasTag(tags, "shift")) {
    int cx = rotX(cellX + 10, y - 5);
    int cy = rotY(cellX + 10, y - 5);
    display.drawLine(cx,      cy - 16, cx + 16, cy,      GxEPD_BLACK);
    display.drawLine(cx + 16, cy,      cx,      cy + 16, GxEPD_BLACK);
    display.drawLine(cx,      cy + 16, cx - 16, cy,      GxEPD_BLACK);
    display.drawLine(cx - 16, cy,      cx,      cy - 16, GxEPD_BLACK);
  }
  if (hasTagPrefix(tags, "oncall")) {
    display.drawCircle(bx + bw / 2, by + bh / 2, 10, GxEPD_BLACK);
  }
}

// Renders the bottom event list: the date appears only on the first entry for
// each day, and wrapped lines indent cleanly after the date column.
void drawEventList(int targetMonth, int targetYear) {
  int    y          = display.height() - 56;
  int    linesUsed  = 0;
  int    shownCount = 0;
  String prevDate   = "";

  for (const auto& ev : events) {
    if (ev.month != targetMonth || ev.year != targetYear) continue;
    if (isOperationalEvent(ev.tags))                      continue;
    if (shownCount >= 3 || linesUsed >= MAX_EVENT_LINES)  break;

    // Separate leading date (e.g. "03/12") from event description
    int    sp       = ev.text.indexOf(' ');
    String dateStr  = (sp > 0) ? ev.text.substring(0, sp)  : ev.text;
    String body     = (sp > 0) ? ev.text.substring(sp + 1) : "";
    bool   sameDate = (dateStr == prevDate);
    prevDate        = dateStr;

    int bodyX    = 10 + (dateStr.length() + 1) * CHAR_W;
    int maxWidth = MAX_WIDTH - (bodyX - 10);

    // Split event description into words
    std::vector<String> words;
    for (int pos = 0; pos < (int)body.length(); ) {
      int s = body.indexOf(' ', pos);
      if (s == -1) s = body.length();
      if (s > pos) words.push_back(body.substring(pos, s));
      pos = s + 1;
    }

    // Word-wrap into displayable lines
    std::vector<String> lines;
    String   line = "";
    int16_t  x1, y1;
    uint16_t w, h;
    for (const auto& p : words) {
      String temp = line.length() ? line + " " + p : p;
      display.getTextBounds(temp.c_str(), bodyX, y, &x1, &y1, &w, &h);
      if (w <= maxWidth || line.length() == 0) {
        line = temp;
      } else {
        lines.push_back(line);
        line = p;
      }
    }
    if (line.length()) lines.push_back(line);
    if (lines.empty()) lines.push_back("");

    // Print up to 2 lines per event
    for (size_t i = 0; i < lines.size() && i < 2 && linesUsed < MAX_EVENT_LINES; i++) {
      if (i == 0 && !sameDate) {
        printTiltWords(10, y, dateStr);
      }
      printTiltWords(bodyX, y, lines[i]);
      y += EVENT_LINE_HEIGHT;
      linesUsed++;
    }
    shownCount++;
  }
}

void drawCalendar(int targetMonth, int targetYear) {
  parseCalendar();

  display.setRotation(0);
  display.setFont(&FreeMonoBold9pt7b);
  display.setTextWrap(false);
  display.setTextColor(GxEPD_BLACK);
  display.setFullWindow();

  int totalDays = getDaysInMonth(targetMonth, targetYear);
  int startDay  = firstWeekdayOfMonth(targetMonth, targetYear);

  display.firstPage();
  do {
    display.fillScreen(GxEPD_WHITE);

    // Month and year title
    printTiltWords(60  + X_SHIFT, 25, MONTHS[targetMonth - 1]);
    printTiltWords(260 + X_SHIFT, 25, String(targetYear));

    // Weekday header (centered over 2-digit columns)
    printTiltWords(5 + X_SHIFT + CHAR_W / 2, 55, "W");
    for (int i = 0; i < 7; i++) {
      printTiltWords(X_OFFSET + i * CELL_W + CHAR_W / 2, 55, DAYS[i]);
    }

    // Calendar grid
    int dayNum = 1;
    for (int w = 0; w < 6 && dayNum <= totalDays; w++) {
      int cellY = Y_OFFSET + w * CELL_H;

      // ISO week number computed from the first actual day in the row
      int firstRowDay = (w == 0) ? 1 : dayNum;
      int weekNum     = isoWeekNumber(firstRowDay, targetMonth, targetYear);
      int weekX       = 5 + X_SHIFT + (weekNum < 10 ? CHAR_W / 2 : 0);
      display.setCursor(rotX(weekX, cellY), rotY(weekX + CHAR_W / 2, cellY));
      display.print(weekNum);

      for (int d = 0; d < 7; d++) {
        if (w == 0 && d < startDay) continue;
        if (dayNum > totalDays)     break;

        int cellX = X_OFFSET + d * CELL_W;
        int numX  = cellX + (dayNum < 10 ? CHAR_W / 2 : 0); // Center single-digit days
        int y     = cellY;
        int rxNum = rotX(numX, y);
        int ryNum = rotY(numX + CHAR_W / 2, y);

        // Operational tag markers + check for text events
        bool hasEvent = false;
        for (const auto& ev : events) {
          if (ev.day == dayNum && ev.month == targetMonth && ev.year == targetYear) {
            drawDayMarkers(dayNum, cellX, numX, y, ev.tags);
            if (!isOperationalEvent(ev.tags)) hasEvent = true;
          }
        }

        // Highlight current day (inverted black box)
        bool isToday = (dayNum == currentDay && targetMonth == month() && targetYear == year());
        if (isToday) {
          char buf[4];
          sprintf(buf, "%d", dayNum);
          int16_t  bx, by;
          uint16_t bw, bh;
          display.getTextBounds(buf, rxNum, ryNum, &bx, &by, &bw, &bh);
          display.fillRect(bx - 4, by - 4, bw + 8, bh + 8, GxEPD_BLACK);
          display.setTextColor(GxEPD_WHITE);
        }

        display.setCursor(rxNum, ryNum);
        display.print(dayNum);

        if (isToday) display.setTextColor(GxEPD_BLACK);

        // Small dot under days that have a text event
        if (hasEvent) {
          display.fillCircle(rotX(cellX + CHAR_W, y + 8),
                             rotY(cellX + CHAR_W, y + 8), 2, GxEPD_BLACK);
        }

        dayNum++;
      }
    }

    // Bottom text event list
    drawEventList(targetMonth, targetYear);

  } while (display.nextPage());
  display.hibernate();
}

// ═════════════════════════════════════════════════════════════════════════════
// Setup & Main Loop
// ═════════════════════════════════════════════════════════════════════════════

void setup() {
  pinMode(BUTTON_PIN, INPUT_PULLUP);
  display.init();

  WiFi.begin(SSID, PASSWORD);
  while (WiFi.status() != WL_CONNECTED) delay(500);

  timeClient.begin();
  while (!timeClient.update()) timeClient.forceUpdate();
  syncLocalTime();

  currentMonth = month();
  currentYear  = year();
  currentDay   = day();

  drawCalendar(currentMonth, currentYear);
  lastSync            = millis();
  lastCalendarRefresh = millis();
}

void loop() {
  static bool          pressed    = false;
  static bool          actionDone = false;
  static unsigned long pressTime  = 0;

  bool buttonState = (digitalRead(BUTTON_PIN) == LOW);

  // Rising edge (button pressed)
  if (buttonState && !pressed) {
    pressed    = true;
    actionDone = false;
    pressTime  = millis();
  }

  // Long press (> 1s): force refresh of current month calendar
  if (pressed && !actionDone && buttonState) {
    if (millis() - pressTime > LONG_PRESS_MS) {
      currentMonth    = month();
      currentYear     = year();
      showSensorsMode = false;
      drawCalendar(currentMonth, currentYear);
      lastCalendarRefresh = millis();
      actionDone = true;
    }
  }

  // Falling edge (button released)
  if (!buttonState && pressed) {
    if (!actionDone) {
      // Short press: toggle between calendar and sensor views
      if (showSensorsMode) {
        drawCalendar(currentMonth, currentYear);
        lastCalendarRefresh = millis();
        showSensorsMode = false;
      } else {
        showSensors();
        showSensorsMode = true;
      }
    }
    pressed = false;
  }

  // Periodic NTP sync
  if (millis() - lastSync > NTP_INTERVAL) {
    if (ensureWiFi() && timeClient.update())
      syncLocalTime();
    lastSync = millis();
  }

  // Periodic calendar refresh
  if (!showSensorsMode &&
      millis() - lastCalendarRefresh > CALENDAR_INTERVAL) {
    drawCalendar(currentMonth, currentYear);
    lastCalendarRefresh = millis();
  }

  // Automatic day rollover at midnight
  if (day() != currentDay) {
    currentDay      = day();
    currentMonth    = month();
    currentYear     = year();
    showSensorsMode = false;
    drawCalendar(currentMonth, currentYear);
    lastCalendarRefresh = millis();
  }

  delay(10);
}