/// Shims for Chrome MV3 `notifications` and `offscreen` namespaces missing in WebKit so password managers
/// (such as SafeInCloud) do not throw when reporting status messages or copying OTP codes to the clipboard.
extension ExtensionPageShim {
    static let chromeNotificationsAndOffscreen = Part(
        defect: """
            W16: WebKit does not implement `chrome.notifications` or `chrome.offscreen` (Chrome MV3 APIs). \
            SafeInCloud calls `chrome.notifications.getAll/clear/create` for status alerts and \
            `chrome.offscreen.createDocument` when copying one-time codes; without stubs those calls throw
            """,
        source: """
            if (!root.notifications) {
              let nextNotificationId = 1;
              const activeNotifications = new Map();
              put(root, "notifications", {
                create(idOrOptions, maybeOptions, maybeCallback) {
                  let id = typeof idOrOptions === "string" ? idOrOptions : "";
                  const options = typeof idOrOptions === "string" ? maybeOptions : idOrOptions;
                  const callback = typeof idOrOptions === "string" ? maybeCallback : maybeOptions;
                  if (!id) id = "sunset-notif-" + (nextNotificationId++);
                  activeNotifications.set(id, options || {});
                  if (typeof callback === "function") { callback(id); return; }
                  return Promise.resolve(id);
                },
                clear(id, callback) {
                  const had = activeNotifications.delete(id);
                  if (typeof callback === "function") { callback(had); return; }
                  return Promise.resolve(had);
                },
                getAll(callback) {
                  const shown = {};
                  for (const key of activeNotifications.keys()) shown[key] = true;
                  if (typeof callback === "function") { callback(shown); return; }
                  return Promise.resolve(shown);
                },
                onClicked: event(),
                onClosed: event(),
                onButtonClicked: event()
              });
            }
            if (!root.offscreen) {
              put(root, "offscreen", {
                Reason: {
                  TESTING: "TESTING", AUDIO_PLAYBACK: "AUDIO_PLAYBACK", IFRAME_SCRIPTING: "IFRAME_SCRIPTING",
                  DOM_SCRAPING: "DOM_SCRAPING", BLOBS: "BLOBS", DOM_PARSER: "DOM_PARSER",
                  USER_MEDIA: "USER_MEDIA", DISPLAY_MEDIA: "DISPLAY_MEDIA", WEB_RTC: "WEB_RTC",
                  CLIPBOARD: "CLIPBOARD", LOCAL_STORAGE: "LOCAL_STORAGE", WORKERS: "WORKERS",
                  BATTERY_STATUS: "BATTERY_STATUS", MATCH_MEDIA: "MATCH_MEDIA", GEOLOCATION: "GEOLOCATION"
                },
                async createDocument() {},
                async closeDocument() {},
                async hasDocument() { return false; }
              });
            }
            """
    )
}
