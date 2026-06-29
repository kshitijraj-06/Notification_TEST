# Backend Payload Reference

> Documents the exact JSON structure sent from `notification_sync_kit` to the backend for driver behaviour analysis.
> Monitored apps: **Uber**, **Ola**, **Rapido**, **InDrive** — ride-hailing platforms only.

---

## Monitored Applications

Only notifications from the following four apps are captured and sent to the backend. All other apps are filtered out at the listener level.

| App | Package Name | Notification Types |
|---|---|---|
| Uber Driver | `com.ubercab.driver` | Trip requests, rider messages, surge alerts, trip status |
| Ola Captain | `com.olacabs.captain` | Ride requests, passenger messages, earnings, trip updates |
| Rapido Captain | `com.rapido.captain` | Booking alerts, rider chat, order notifications |
| InDrive | `com.sinet.indriver` | Ride offers, passenger messages, bid notifications |

> **Note:** Verify these package names on your target device using `adb shell pm list packages | grep -E "uber|ola|rapido|indrive"` before deploying.

---

## Payload Structure

Each notification is sent as a single JSON object via HTTP POST once it is resolved (removed by the driver).

```json
{
  "id": "com.ubercab.driver|42|1747612800000",
  "packageName": "com.ubercab.driver",
  "title": "New Trip Request",
  "text": "Pickup: Connaught Place → Drop: IGI Airport",
  "timestampMillis": 1747612800000,
  "hasRemoved": true,
  "canReply": false,
  "haveExtraPicture": false,
  "speedKmph": 38.5,
  "latitude": 28.632735,
  "longitude": 77.219980,
  "interactionType": "OPENED",
  "interactionDelayMs": 2100
}
```

---

## Field Reference

| Field | Type | Nullable | Description |
|---|---|---|---|
| `id` | String | No | Unique key: `packageName\|eventId\|timestampMillis` |
| `packageName` | String | No | One of the four monitored ride-hailing apps |
| `title` | String | No | Notification title. Empty string if none |
| `text` | String | No | Notification body — typically trip details or message preview |
| `timestampMillis` | Int | No | Unix ms when the notification arrived on device |
| `hasRemoved` | Boolean | No | Always `true` — records are only sent after removal |
| `canReply` | Boolean | No | Whether the notification had an inline-reply action (passenger messages) |
| `haveExtraPicture` | Boolean | No | Whether the notification contained an image (e.g. passenger photo) |
| `speedKmph` | Float | **Yes** | Vehicle speed at time of arrival. `null` if GPS unavailable |
| `latitude` | Float | **Yes** | Device latitude at time of arrival. `null` if GPS unavailable |
| `longitude` | Float | **Yes** | Device longitude at time of arrival. `null` if GPS unavailable |
| `interactionType` | String | No | One of `OPENED`, `DISMISSED`, `REPLIED`, `IGNORED` |
| `interactionDelayMs` | Int | No | Milliseconds between notification arriving and driver acting |

---

## Interaction Types

| Value | How It Is Detected |
|---|---|
| `OPENED` | Driver tapped the notification and opened the app — detected via `UsageStatsManager` |
| `DISMISSED` | Driver swiped the notification away without opening the app |
| `REPLIED` | `canReply = true`, removed within 15 s, app did not open — inline reply to passenger |
| `IGNORED` | `interactionDelayMs > 300,000` (5 minutes) — driver did not act on the notification |

---

## Real-World Examples

### Uber — Driver opened a trip request at 38 km/h

```json
{
  "id": "com.ubercab.driver|101|1747612800000",
  "packageName": "com.ubercab.driver",
  "title": "New Trip Request",
  "text": "Pickup: Connaught Place → Drop: IGI Airport",
  "timestampMillis": 1747612800000,
  "hasRemoved": true,
  "canReply": false,
  "haveExtraPicture": false,
  "speedKmph": 38.5,
  "latitude": 28.632735,
  "longitude": 77.219980,
  "interactionType": "OPENED",
  "interactionDelayMs": 2100
}
```

### Ola — Driver dismissed a ride request while stationary

```json
{
  "id": "com.olacabs.captain|55|1747612860000",
  "packageName": "com.olacabs.captain",
  "title": "New Ride Request",
  "text": "3.2 km away — Sector 18, Noida",
  "timestampMillis": 1747612860000,
  "hasRemoved": true,
  "canReply": false,
  "haveExtraPicture": false,
  "speedKmph": 0.0,
  "latitude": 28.567432,
  "longitude": 77.321098,
  "interactionType": "DISMISSED",
  "interactionDelayMs": 8400
}
```

### Rapido — Driver replied to a passenger message at 52 km/h

```json
{
  "id": "com.rapido.captain|78|1747612920000",
  "packageName": "com.rapido.captain",
  "title": "Passenger",
  "text": "I am at the main gate",
  "timestampMillis": 1747612920000,
  "hasRemoved": true,
  "canReply": true,
  "haveExtraPicture": false,
  "speedKmph": 52.3,
  "latitude": 28.491823,
  "longitude": 77.088541,
  "interactionType": "REPLIED",
  "interactionDelayMs": 7600
}
```

### InDrive — Driver ignored a bid notification for over 6 minutes

```json
{
  "id": "com.sinet.indriver|34|1747612980000",
  "packageName": "com.sinet.indriver",
  "title": "New Ride Offer",
  "text": "₹280 — Dwarka Sec 21 → Gurgaon Cyber City",
  "timestampMillis": 1747612980000,
  "hasRemoved": true,
  "canReply": false,
  "haveExtraPicture": false,
  "speedKmph": null,
  "latitude": null,
  "longitude": null,
  "interactionType": "IGNORED",
  "interactionDelayMs": 381000
}
```

### Uber — Surge alert opened while driving at 67 km/h (high risk)

```json
{
  "id": "com.ubercab.driver|112|1747613100000",
  "packageName": "com.ubercab.driver",
  "title": "Surge Pricing Active",
  "text": "2.1x surge near Airport Terminal 3",
  "timestampMillis": 1747613100000,
  "hasRemoved": true,
  "canReply": false,
  "haveExtraPicture": false,
  "speedKmph": 67.4,
  "latitude": 28.556290,
  "longitude": 77.100281,
  "interactionType": "OPENED",
  "interactionDelayMs": 3200
}
```

---

## Notification Types by App

### Uber Driver (`com.ubercab.driver`)
| Notification | `canReply` | Risk Level |
|---|---|---|
| New trip request | No | High — driver typically opens app to accept |
| Surge alert | No | High — tempts driver to open app while moving |
| Rider message | Yes | High — inline reply while driving |
| Trip status update | No | Low — informational |
| Earnings summary | No | Low — end of trip |

### Ola Captain (`com.olacabs.captain`)
| Notification | `canReply` | Risk Level |
|---|---|---|
| New ride request | No | High — timed acceptance required |
| Passenger message | Yes | High — inline reply while driving |
| Trip update | No | Low — informational |
| Earnings alert | No | Low — background info |

### Rapido Captain (`com.rapido.captain`)
| Notification | `canReply` | Risk Level |
|---|---|---|
| New booking alert | No | High — short acceptance window |
| Rider chat message | Yes | High — inline reply while driving |
| Order notification | No | Medium — requires action |

### InDrive (`com.sinet.indriver`)
| Notification | `canReply` | Risk Level |
|---|---|---|
| New ride offer | No | High — bid-based, driver must act quickly |
| Passenger message | Yes | High — inline reply while driving |
| Bid accepted/rejected | No | Low — informational |

---

## What the Backend Can Derive

| Metric | Fields Used |
|---|---|
| Risk score per event | `speedKmph` × interaction type weight |
| App-level distraction rate | `packageName` grouped by `interactionType` at speed |
| Trip request response behaviour | `interactionDelayMs` for `OPENED` vs `DISMISSED` on trip requests |
| Distraction hotspots | `latitude`, `longitude` where `interactionType = OPENED` or `REPLIED` |
| Safe behaviour rate | Ratio of `IGNORED` + `DISMISSED` vs `OPENED` + `REPLIED` where `speedKmph > 30` |
| Passenger message risk | `canReply = true` + `REPLIED` + high `speedKmph` |
| Surge alert distraction | `title` contains surge/peak + `OPENED` at speed |
| Trip reconstruction | Group records by time gaps in `timestampMillis` |

---

## App Filter Configuration

The monitored package names are configured in `NotificationListenerController` using the allowlist pattern:

```dart
const Set<String> watchedPackages = {
  'com.ubercab.driver',    // Uber Driver
  'com.olacabs.captain',   // Ola Captain
  'com.rapido.captain',    // Rapido Captain
  'com.sinet.indriver',    // InDrive
};
```

Any notification from a package not in this set is silently dropped and never queued or uploaded.

---

## HTTP Request Format

```
POST https://your-api.example.com/notifications
Content-Type: application/json
Authorization: Bearer <token>

{ ...payload... }
```

A `2xx` response removes the record from the local queue. Any other status or network error retains it for retry every 30 seconds.
