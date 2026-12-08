#include <WiFi.h>
#include <WebServer.h>

WebServer server(80);

const int triggerPin1 = 13;
const int echoPin1 = 12;

const int triggerPin2 = 27;
const int echoPin2 = 26;

const int triggerPin3 = 33;
const int echoPin3 = 32;

const int triggerPin4 = 14;
const int echoPin4 = 35;

// Pembacaan terakhir tiap slot, disajikan lewat GET /api/parking.
long lastDistance[4] = {150, 150, 150, 150};

void handleParking() {
  if (server.method() == HTTP_OPTIONS) {
    server.sendHeader("Access-Control-Allow-Origin", "*");
    server.send(200);
    return;
  }

  String json = "{\"success\":true,\"data\":[";
  for (int i = 0; i < 4; i++) {
    long d = lastDistance[i];
    const char* status = d < 10 ? "Terisi" : "Kosong";
    json += "{\"slot\":" + String(i + 1) +
            ",\"status\":\"" + status +
            "\",\"distance\":" + String(d) + "}";
    if (i < 3) json += ",";
  }
  json += "]}";

  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.send(200, "application/json", json);
}

long readDistance(int triggerPin, int echoPin) {
  digitalWrite(triggerPin, LOW);
  delayMicroseconds(2);
  digitalWrite(triggerPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(triggerPin, LOW);
  long duration = pulseIn(echoPin, HIGH, 30000);
  long distance = duration * 0.034 / 2;
  if (distance <= 0 || distance > 400) distance = 150;
  return distance;
}

void setup() {
  Serial.begin(115200);

  pinMode(triggerPin1, OUTPUT);
  pinMode(echoPin1, INPUT);
  pinMode(triggerPin2, OUTPUT);
  pinMode(echoPin2, INPUT);
  pinMode(triggerPin3, OUTPUT);
  pinMode(echoPin3, INPUT);
  pinMode(triggerPin4, OUTPUT);
  pinMode(echoPin4, INPUT);

  WiFi.mode(WIFI_AP);
  WiFi.softAP("SmartParking", "parking123");
  Serial.print("AP IP: ");
  Serial.println(WiFi.softAPIP());

  server.on("/api/parking", handleParking);
  server.begin();
}

void loop() {
  server.handleClient();

  lastDistance[0] = readDistance(triggerPin1, echoPin1);
  lastDistance[1] = readDistance(triggerPin2, echoPin2);
  lastDistance[2] = readDistance(triggerPin3, echoPin3);
  lastDistance[3] = readDistance(triggerPin4, echoPin4);

  Serial.printf("Slot 1: %ld cm | Slot 2: %ld cm | Slot 3: %ld cm | Slot 4: %ld cm\n",
                lastDistance[0], lastDistance[1], lastDistance[2], lastDistance[3]);

  // Jeda 3 detik antar pembacaan, sambil tetap melayani request HTTP.
  for (int i = 0; i < 30; i++) {
    server.handleClient();
    delay(100);
  }
}
