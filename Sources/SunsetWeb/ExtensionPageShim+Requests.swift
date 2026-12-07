/// What a background meets in `webRequest` where Firefox and Chrome differ (`ExtensionPageShim`).
extension ExtensionPageShim {
    static let requestFilters = Part(
        defect: """
            W13: a `webRequest` filter with a `ws://` or `wss://` pattern throws ("the scheme \\"ws\\" is invalid"); \
            Chrome and Firefox take them. Privacy Badger from Firefox registers them as it starts: its background \
            stopped there, and its popup, asking it for its data, drew nothing (2026-12-07). Here those patterns are \
            left out, and a filter of nothing else is not registered
            """,
        source: """
            const socket = /^wss?:/i;
            const requests = root.webRequest;
            if (requests && typeof requests === "object") {
              // The option enums Chrome and Firefox expose, which an extension reads before it registers: what WebKit takes.
              const blocking = { BLOCKING: "blocking" };
              put(requests, "OnBeforeRequestOptions", blocking);
              put(requests, "OnBeforeSendHeadersOptions", Object.assign({ REQUESTHEADERS: "requestHeaders" }, blocking));
              put(requests, "OnSendHeadersOptions", { REQUESTHEADERS: "requestHeaders" });
              put(requests, "OnHeadersReceivedOptions", Object.assign({ RESPONSEHEADERS: "responseHeaders" }, blocking));
              put(requests, "OnResponseStartedOptions", { RESPONSEHEADERS: "responseHeaders" });
              put(requests, "OnCompletedOptions", { RESPONSEHEADERS: "responseHeaders" });
              for (const name in requests) {
                let source;
                try { source = requests[name]; } catch { continue; }
                if (!source || typeof source.addListener !== "function" || source.__sunsetSocketsLeftOut) continue;
                kept.push(source);
                const add = source.addListener;
                const wrapped = function (listener, filter, ...rest) {
                  if (filter && Array.isArray(filter.urls)) {
                    const urls = filter.urls.filter((pattern) => !socket.test(String(pattern)));
                    if (urls.length === 0 && filter.urls.length > 0) return;
                    filter = Object.assign({}, filter, { urls });
                  }
                  return add.call(this, listener, filter, ...rest);
                };
                try {
                  Object.defineProperty(source, "addListener", { value: wrapped, configurable: true, writable: true });
                  Object.defineProperty(source, "__sunsetSocketsLeftOut", { value: true });
                } catch {}
              }
            }
            """
    )
}
