# ZrazeWebFix 0.5.18 Beta

Experimental compatibility library for iOS 15+ WKWebView-based apps. The source is independent of the existing ten15ios project. It injects a local document-start JavaScript script into the main HTTP(S) frame, adding selected missing APIs only when absent. It does not replace WebKit.

- Three-finger triple tap: monochrome native settings sheet with four sections (General, Sites, Tests, About). Independent toggles for JavaScript, Web API, CSS and site profiles; exact-host exclusions, site reset, capability test, console diagnostics, and immediate RU/EN/automatic language selection.
- Settings are per app; fully restart the app to apply.
- Opt-in diagnostics show the applied patch names, active profile and bounded counts of script/resource errors and unhandled Promise rejections for the current page. No raw error messages, stack traces, URLs, credentials or DOM contents are retained. The report is page-reported, untrusted display-only data, not a basis for automatically blaming or disabling a patch.
- No remote executable scripts, credentials, cookies, external proxy or native JavaScript bridge. Does not disable TLS, origin isolation or authentication.
- Local JavaScript coverage includes modern array, set, string, URL and Promise methods. Web API coverage includes native-backed body bytes readers, URLSearchParams.size, AbortSignal.throwIfAborted (only when native abort reasons exist), and CSS.escape. CSSOM aliases are conditional and only affect direct JavaScript style properties where a native prefixed equivalent is available; authored stylesheets are not rewritten.
- Initial domain profiles: Google (selected regional domains), GitHub, ChatGPT, YouTube, Discord and Reddit. Profiles match domain boundaries, exclude common authentication/payment subdomains, and can be disabled per exact host independently of universal helpers. The current candidate workaround is a timer-backed requestIdleCallback/cancelIdleCallback pair, installed only when both native functions are missing. It is an approximation, not actual browser idle scheduling; no live-site repair has been demonstrated.
- Website mode: optional per-exact-host native WebKit desktop/mobile preferences on supported apps with an existing modern navigation-policy delegate. Defaults to the host app's preference; does not spoof OS/browser versions, rewrite headers, or override navigation decisions. Applies to eligible top-frame HTTPS GET navigation only, excludes known sign-in/payment/security paths, and is inactive when global fixes or the site are disabled. The setting is experimental and may not affect host apps using a custom user-agent or another navigation delegate implementation.
- Not yet device-tested. Browser-specific patches, verified individual fixes for live websites, broader CSS/multimedia fixes, general crash recovery and cryptographically signed patch updates are not implemented. A site may still fail because unsupported syntax, CSS, networking or native media features cannot be restored by these helpers.
- Build with the dedicated GitHub Actions workflow on macOS using the iPhoneOS SDK; output is an ad-hoc-signed experimental dylib for arm64/arm64e. Host application support and signing/injection must be validated on the actual device.

Smoke tests: `node ZrazeWebFix/test.cjs`. These test helpers, including mock Web APIs, CSSOM, site profile scheduling, independent settings groups and local diagnostics, not WebKit integration. The workflow is gated: normal source commits do not trigger it. An explicit commit to ZrazeWebFix/BUILD_REQUEST on the zrazewebfix branch triggers the first beta build, or workflow_dispatch can be used if the workflow is available on the default branch.

## Native content mode validation (pending actual iOS build)

- iOS 15.5 and 16.6.1: verify app-default, desktop and mobile modes for Google Search and GitHub, including switching back to default and restarting the host app.
- Check unaffected hosts, disabled sites, global safe mode, subframes, POST, non-HTTPS navigation, authentication and payment routes, and host navigation cancellation. Host policy, TLS and authentication must remain intact.
- Verify original delegate callback is invoked once and original policy remains unchanged; test delegates using the modern callback, legacy callback only, and no delegate. Unsupported applications must retain their normal behavior.
- Check Google, Chrome and embedded WKWebView apps separately; custom user-agent settings and native search UI may prevent any visible change.

## Declarative patch policy updates

- Fixed HTTPS URL in this public branch: `ZrazeWebFix/patch-policy.json`. Manual check in About; optional automatic check no more than once per day during app use. Automatic checks are off by default and do not run in safe mode.
- The ephemeral session does not use browser cookies, credential storage, redirects or cache. It sends a fixed update request, not the current browsing URL. GitHub still receives normal connection metadata, including IP address.
- Maximum 16 KiB, HTTP 200, exact URL, schema 1, integer revision 1–1,000,000,000. Only known disabled feature groups, exact allowlisted hosts and an optional validated numeric latestCore version are permitted. A newer announced core version is displayed in About; the library never downloads or installs a dylib. Unknown keys, duplicate list entries and executable payloads are rejected. HTTPS and schema validation are not an independent digital signature.
- Updates can only disable already built-in compatibility groups or site profiles; adding code requires a new dylib. Policy and local preferences are combined so remote rules cannot enable locally disabled features. Apply after restarting host app.
- Active and previous snapshots are persisted together. Rollback or restore bundled rules preserves the highest accepted revision so an old policy cannot automatically reapply. Pending responses are discarded after rollback/reset.
- Native device validation pending: valid update, invalid JSON, unknown keys, non-integer revision, duplicate group/host, oversized response, redirect, TLS error, stale revision, rollback during request, reset during request, offline use, and auto-update opt-in. Test actual native validator and transport on iOS; do not infer success from JSON inspection alone.

## Stability and recovery

- WKWebView UI setup is performed on the main queue. A shared content controller receives one bundled user script; a document-local guard prevents executing the same patch script twice. The library skips non-app bundles and iOS versions earlier than 15.
- A small recovery state tracks consecutive failed or interrupted native script installations. After two detected failures it leaves compatibility fixes disabled, while keeping the settings gesture available. The user can restore compatibility explicitly and restart the host app. This is best-effort: persistence during abrupt process termination is not guaranteed, and it does not detect general app or WebKit process crashes, nor establish that a patch caused a failure.
- Safe mode prevents new script installation and automatic policy checks; an app restart is required to remove already registered scripts. Existing host content scripts are not removed.
- Validation: repeat document injection, malformed config, disabled mode, shared controller, forced native installation errors, interrupted initialization, recovery reset, and restart on actual iOS. The JS cases have mock-environment tests; native cases still require compilation and device testing.

## First beta release gate

Status: source candidate prepared, not compiled or tested on a device. No binary or release is claimed. The build workflow runs Node 22 syntax and full fixture tests, compiles for the iOS 15 deployment target, signs the dylib, checks both architectures and records its SHA-256. A successful build is necessary but not sufficient for device support.

Device acceptance checklist:
- Confirm app launch without regressions, gesture and menu layout on iPhone and iPad.
- Confirm document-start scripts actually run on supported WKWebView pages; compare diagnostics with each group enabled and disabled and verify exclusions after app restart.
- Compare Google Search, GitHub, ChatGPT, YouTube, Discord and Reddit with/without the library; record specific failed features. Verify ordinary authentication, downloads and media without changing native protection.
- Test browser mode, policy updates/rollback and recovery using the cases above. Verify original host behavior when safe mode is active after restart.
- Explicitly record unsupported native UI and browser implementations. No guarantee of restoring unsupported WebKit syntax, CSS engine features, codecs or full site functionality. Independent patch signature verification is not implemented; policy is restricted to declarative data over HTTPS.

## 0.5.1 compatibility changes

Register document-start page-world scripts before WKWebView initialization and verify registration before explicit request loads. Add execution indicator, Array.fromAsync, RegExp.escape, and native-controller-backed AbortSignal.any and timeout fallbacks. Timeout is timer-based, not exact active-time behavior. These are candidate fixes for missing APIs reported after the December GitHub frontend update, not proof of a live-site fix. Actual iOS device tests remain pending.

## 0.5.2 compatibility changes

The device screenshots confirm document execution and 22 applied patches in 0.5.1 but do not establish the cause of the GitHub error screen. Add a geometry-based Element.checkVisibility fallback and a GitHub-scoped Popover API fallback (OddBird @oddbird/popover-polyfill 0.7.2, embedded at build time, license included). The official GitHub support table documents these APIs. No JavaScript is fetched by visited pages. Add main-page HTTP status diagnostics using Navigation Timing when available or an existing public delegate callback, with unknown/possibly stale states shown explicitly. This is diagnostic only; it does not alter HTTP responses, session state, security, or navigation policy. Real-device compatibility remains unverified. New code requires replacing the dylib; policy updates cannot deliver executable patches.

## 0.5.3

Official OpenAI/Google authentication hosts and ChatGPT /auth routes are excluded from JavaScript patch injection. Region eligibility remains a server decision.

## 0.5.4

Adds ChatGPT-scoped native-backed TextDecoderStream, TextEncoderStream, and ReadableStream iteration helpers when missing. Requires native stream primitives. New local diagnostics exercise UTF-8 streaming without network requests. These compatibility improvements are independent of authentication, which remains untouched. They do not fix or override unsupported_country or establish that a live ChatGPT page works on iOS 15.5. GitHub compatibility is retained.

## 0.5.5 compatibility changes

Rebase core compatibility on 0.5.2, retain login exclusions, and keep ChatGPT stream experiments opt-in and off by default. Existing user settings are preserved.

## 0.5.14

Removes experimental search page styling, its settings, diagnostics and rendering fixtures entirely. All other compatibility helpers, site profiles, and authentication exclusions remain unchanged. Actual device behavior should be checked after replacing the library and restarting the host app.

## 0.5.15

Adds an experimental fullscreen action for the currently visible HTTP(S) WKWebView, preserving the existing view, data store, history and navigation delegate. A small exit control shows the current origin; the original parent and compatible constraints are restored when exiting. Unsupported host layouts are rejected. The Home Screen action copies only the site origin locally, without query, fragment or private path, and explains Safari's supported shortcut flow. On iOS 15, standalone launch requires website support and does not automatically inherit this tweak. Existing JavaScript compatibility is unchanged. Device acceptance: enter and exit, rotate, follow links, open and close host dialogs, verify session and back history, and test restoration on iPhone and iPad. No device test is claimed.

## 0.5.16

The existing web view now fills the controller bounds, including the former top and bottom safe-area strips. Original automatic scroll inset behavior is restored on exit; the exit control remains in the safe area and displays the page origin. Optional exact-host automatic fullscreen is available only in the Google app, for a visible foreground HTTPS view, excluding known authentication/payment routes. An experimental Google deep-link shortcut can be copied into Apple's Shortcuts app; Google does not document this scheme and it may not work on some app versions. No URL is read from the clipboard or collected automatically. Test edge layout, rotation, keyboard, navigation, host dialogs, exit restoration, per-host opt-in, and shortcut support on actual iOS before relying on the feature. Compatibility JavaScript unchanged.

## 0.5.17

Removes the floating origin/close overlay from fullscreen. The three-finger triple-tap opens the Sites tab directly, where the current host and exit action are available. VoiceOver escape is also supported. Fullscreen uses the native top and horizontal safe areas, a minimum 12-point top margin, and WebKit's page background color rather than fixed black bars. The Google shortcut action explicitly enables auto fullscreen for an eligible host, copies the experimental origin-only Google link, and opens Apple's shortcut editor. Adding Open URLs, pasting the link, testing it and confirming Home Screen addition remain manual. Google deep-link support is not guaranteed. No changes to authentication, security policies or JavaScript compatibility. Actual iOS device testing pending.

## 0.5.18

Uses a separate clipped native viewport with four edge constraints for the live WKWebView. Native safe areas are recalculated on layout, rotation and periodically while presented, including the bottom home-indicator area. The surrounding surface follows WebKit's page background. Original clipping, scroll inset behavior and layout constraints are restored on exit. If the host moves the web view away, the fullscreen controller closes rather than leaving a blank overlay. No website CSS, authentication, compatibility helpers or shortcut behavior are changed. This does not guarantee every site's sticky elements or every host's private layout behavior; real-device verification remains required.
