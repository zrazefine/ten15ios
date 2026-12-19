# ZrazeWebFix 0.1 (experimental)

Initial compatibility prototype for iOS 15+ WKWebView-based apps. The source is independent of the existing ten15ios project. It injects a local document-start JavaScript script into the main HTTP(S) frame, adding selected missing APIs only when absent. It does not replace WebKit.

- Three-finger triple tap: menu with enable/disable, exact-host exclusions, capability test, diagnostic count in the JavaScript console, language and reset.
- Settings are per app; fully restart the app to apply.
- No remote scripts, credentials, cookies, external proxy or native JavaScript bridge. Does not disable TLS, origin isolation or authentication.
- Not yet device-tested. Browser-specific patches, site-specific fixes, CSS/multimedia fixes, user-agent selection, automatic recovery and verified patch updates are not implemented. A site may still fail because unsupported syntax, CSS, networking or native media features cannot be restored by these helpers.
- Build with the dedicated GitHub Actions workflow on macOS using the iPhoneOS SDK; output is an ad-hoc-signed experimental dylib for arm64/arm64e. Host application support and signing/injection must be validated on the actual device.

Smoke tests: `node ZrazeWebFix/test.cjs`. These test helpers, not WebKit integration.
