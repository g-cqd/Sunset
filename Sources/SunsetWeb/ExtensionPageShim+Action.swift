/// What a background meets in `action` where Chrome and WebKit differ (`ExtensionPageShim`).
extension ExtensionPageShim {
    static let badgeTextColor = Part(
        defect: """
            W14: `action.setBadgeTextColor` and `getBadgeTextColor` are missing (Chrome has them since 110). Privacy Badger \
            from the Chrome Web Store calls it as it starts: the call threw, its start stopped there, and its popup said \
            nothing (2026-12-07). Here they do nothing, as setting a colour WebKit's badge does not take changes nothing; \
            the getter answers white
            """,
        source: """
            for (const name of ["action", "browserAction"]) {
              const target = root[name];
              if (!target || typeof target !== "object") continue;
              if (typeof target.setBadgeTextColor !== "function") {
                put(target, "setBadgeTextColor", function (details, callback) {
                  if (typeof callback === "function") { callback(); return; }
                  return Promise.resolve();
                });
              }
              if (typeof target.getBadgeTextColor !== "function") {
                put(target, "getBadgeTextColor", function (details, callback) {
                  const white = [255, 255, 255, 255];
                  if (typeof callback === "function") { callback(white); return; }
                  return Promise.resolve(white);
                });
              }
            }
            """
    )
}
