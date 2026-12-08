/// What a background meets in `declarativeNetRequest` where Chrome and WebKit differ (`ExtensionPageShim`).
extension ExtensionPageShim {
    static let invalidRules = Part(
        defect: """
            W15: `updateDynamicRules` and `updateSessionRules` refuse a whole update for one rule WebKit cannot take (a \
            `regexFilter` beyond its engine), and throw where Chrome calls back. Privacy Badger from the Chrome Web Store \
            adds its 3,000 seed rules in one update and waits for the call back: one regex refused them all, nothing \
            called back, its start never ended and its popup said nothing (2026-12-07). Here each rule WebKit names as \
            invalid is left out and the rest added; the call back comes either way, with `runtime.lastError` when \
            nothing could be
            """,
        source: """
            const rules = root.declarativeNetRequest;
            if (rules && typeof rules === "object" && !rules.__sunsetSkipsInvalidRules) {
              const refused = (error) => {
                const found = /rule at index (\\d+)/.exec(String(error && (error.message || error)));
                return found ? Number(found[1]) : -1;
              };
              for (const name of ["updateDynamicRules", "updateSessionRules"]) {
                const update = rules[name];
                if (typeof update !== "function") continue;
                const attempt = async (options) => {
                  let added = options && Array.isArray(options.addRules) ? options.addRules.slice() : null;
                  for (;;) {
                    try {
                      return await update.call(rules, added ? Object.assign({}, options, { addRules: added }) : options);
                    } catch (error) {
                      const index = refused(error);
                      if (!added || index < 0 || index >= added.length) throw error;
                      added.splice(index, 1);
                    }
                  }
                };
                replace(rules, name, function (options, callback) {
                  const done = attempt(options);
                  if (typeof callback !== "function") return done;
                  done.then(() => callback(), (error) => {
                    const runtime = root.runtime;
                    try { Object.defineProperty(runtime, "lastError", { value: { message: String(error && error.message || error) }, configurable: true }); } catch {}
                    try { callback(); } finally { try { delete runtime.lastError; } catch {} }
                  });
                });
              }
              try { Object.defineProperty(rules, "__sunsetSkipsInvalidRules", { value: true }); } catch {}
            }
            """
    )
}
