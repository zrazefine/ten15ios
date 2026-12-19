# ZrazeWebFix 0.5.5 (beta candidate)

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

Optional cosmetic refresh for classic Google web search results on exact Google domains, scoped to /search and known result containers. Disable the site profile or CSS group to restore the previous appearance after restarting. Native Google app interface and server-selected search layout are not replaced. Official OpenAI/Google authentication hosts and ChatGPT /auth routes are excluded from JavaScript patch injection. Region eligibility remains a server decision; no country, identity, network or authentication checks are altered. Device appearance and ChatGPT compatibility remain unverified.

## 0.5.4

Adds ChatGPT-scoped native-backed TextDecoderStream, TextEncoderStream, and ReadableStream iteration helpers when missing. Requires native stream primitives. New local diagnostics exercise UTF-8 streaming without network requests. These compatibility improvements are independent of authentication, which remains untouched. They do not fix or override unsupported_country or establish that a live ChatGPT page works on iOS 15.5. Google appearance and GitHub compatibility from previous versions are retained.

## 0.5.5 regression recovery candidate

Rebase core compatibility on 0.5.2, retain login exclusions, make ChatGPT stream experiments opt-in and off by default, and provide separate Google appearance controls. Broaden Google legacy result selectors, insert the stylesheet independently of whether matching nodes exist at document start, and report matched nodes on demand. These changes do not prove the cause of the reported GitHub failure; live-device tests remain necessary. Google native UI and server-provided layouts cannot be replaced by this stylesheet. Authentication and region checks remain untouched. Existing user settings are preserved; use the existing reset settings action if desired, followed by app restart.

## 0.5.6

Adds Google search structure diagnostics to identify unsupported legacy markup: bounded counts of fixed selectors, linked headings, frame count, parent/grandparent tag categories, document and stylesheet status. No page text, search queries, URLs or arbitrary attributes are collected. Existing site compatibility and styling rules are unchanged. The report is local and is opened manually in the Tests tab.

## 0.5.7

Minimal card appearance based on concept 1, using modern Google .MjjYud and .g wrappers in #rso, #main and #search. Styles existing linked heading containers only, avoids nested card duplication, handles dynamically inserted results, preserves original colors, content, ordering, links and advertising labels. The diagnostic now shows styled blocks / candidate blocks. GitHub and ChatGPT helpers unchanged. Native browser chrome cannot be restyled through this feature; device appearance is unverified.

## 0.5.8

Unifies large plain Google result surfaces using their existing computed background colors and removes duplicate outer padding. Keeps small and interactive backgrounds, media, links, and labels intact. Adds side spacing and consistent rounding. Changes only Google appearance; device rendering remains to be verified.

## 0.5.9

Google cards now clip protruding rectangular corners in their normal state and suppress duplicate borders on full-size structural wrappers. Focused controls and open menu/dialog containers retain overflow visibility. Partial-height separators and other site profiles remain unchanged. Actual device rendering and interactive menus must still be checked.

## 0.5.10

Google appearance uses a single native rounded result panel rather than painting a second background and border around it. Native layout measurements are taken before applying card styles. Outer wrappers with a detected native panel are transparent and do not clip interactive content. Actual rendering on device is not yet verified. Other site profiles are unchanged.

## 0.5.11

Google special result modules (related questions and overview-like cards) receive the same corner treatment as ordinary results. Clip native panel and wrapper corners when no popup is visibly open. Ordinary expanded questions retain rounding, while actual opened menus are allowed overflow. Adds a synthetic WebKit screenshot pixel test and interaction checks; this is not a test of live Google on an iOS device. Other site profiles remain unchanged.

## 0.5.12

Google cards use one sampled native background across the complete card, including the bottom edge of shorter nested content panels. Structural backgrounds are flattened selectively, with no synthetic translucent fallback and no additional border. Consistent result spacing. Regression fixtures now reproduce mismatched shell colors and test corner and top/bottom pixel colors. Device rendering is not yet verified. Other site profiles unchanged.

## 0.5.13

Restores 10px spacing above the first Google search card. Handles custom structural elements and passive tabindex=-1 surfaces, and samples nearly full-height content panels to unify the colors at card edges. Inline lists no longer disable corner clipping. Adds screenshot-inspired WebKit regression fixtures for first-card spacing, native custom elements, mismatched colors and inline lists. Live Google rendering on iOS remains unverified. Other site profiles unchanged.
