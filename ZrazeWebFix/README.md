# ZrazeWebFix 0.1 (experimental)

Initial compatibility prototype for iOS 15+ WKWebView-based apps. The source is independent of the existing ten15ios project. It injects a local document-start JavaScript script into the main HTTP(S) frame, adding selected missing APIs only when absent. It does not replace WebKit.

- Three-finger triple tap: menu with enable/disable, exact-host exclusions, capability test, diagnostic count in the JavaScript console, language and reset.
- Settings are per app; fully restart the app to apply.
- No remote scripts, credentials, cookies, external proxy or native JavaScript bridge. Does not disable TLS, origin isolation or authentication.
- Local JavaScript coverage includes modern array, set, string, URL and Promise methods. Web API coverage includes native-backed body bytes readers, URLSearchParams.size, AbortSignal.throwIfAborted (only when native abort reasons exist), and CSS.escape. CSSOM aliases are conditional and only affect direct JavaScript style properties where a native prefixed equivalent is available; authored stylesheets are not rewritten.
- Initial domain profiles: Google (selected regional domains), GitHub, ChatGPT, YouTube, Discord and Reddit. Profiles match domain boundaries, exclude common authentication/payment subdomains, and can be disabled per exact host independently of universal helpers. The current candidate workaround is a timer-backed requestIdleCallback/cancelIdleCallback pair, installed only when both native functions are missing. It is an approximation, not actual browser idle scheduling; no live-site repair has been demonstrated.
- Not yet device-tested. Browser-specific patches, verified individual fixes for live websites, broader CSS/multimedia fixes, user-agent selection, automatic recovery and verified patch updates are not implemented. A site may still fail because unsupported syntax, CSS, networking or native media features cannot be restored by these helpers.
- Build with the dedicated GitHub Actions workflow on macOS using the iPhoneOS SDK; output is an ad-hoc-signed experimental dylib for arm64/arm64e. Host application support and signing/injection must be validated on the actual device.

Smoke tests: `node ZrazeWebFix/test.cjs`. These test helpers, including mock Web APIs, CSSOM and site profile scheduling, not WebKit integration. The workflow is intentionally manual-only during development; do not start a build until the implementation is ready.
