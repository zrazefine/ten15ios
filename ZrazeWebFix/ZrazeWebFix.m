#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#import "ZWScript.h"

static NSString *const EnabledKey = @"org.zrazefine.webfix.enabled";
static NSString *const BlockedKey = @"org.zrazefine.webfix.blocked";
static NSString *const DiagnosticsKey = @"org.zrazefine.webfix.diagnostics";
static NSString *const ChatStreamsKey=@"org.zrazefine.webfix.chatStreams";
static NSString *const DisabledProfilesKey = @"org.zrazefine.webfix.disabledProfiles";
static NSString *const DisabledGroupsKey = @"org.zrazefine.webfix.disabledGroups";
static NSString *const SiteModesKey = @"org.zrazefine.webfix.siteModes";
static NSString *const PolicyStateKey = @"org.zrazefine.webfix.policyState";
static NSString *const AutoUpdatesKey = @"org.zrazefine.webfix.autoUpdates";
static NSString *const LastCheckKey = @"org.zrazefine.webfix.lastPolicyCheck";
static NSString *const RecoveryKey = @"org.zrazefine.webfix.recovery";
static NSString *const LanguageKey = @"org.zrazefine.webfix.language";
static char GestureKey, ScriptKey, ModeHookKey, SetupBusyKey, ResponseHookKey, ResponseStatusKey;
static NSString *const ZWVersion=@"0.5.18";
static NSUserDefaults *Defaults(void) { return NSUserDefaults.standardUserDefaults; }
static NSDictionary *Recovery(void) {
    id raw=[Defaults() objectForKey:RecoveryKey];
    return [raw isKindOfClass:NSDictionary.class]?raw:@{};
}
static NSInteger RecoveryNumber(id value){return [value isKindOfClass:NSNumber.class]?[value integerValue]:0;}
static BOOL RecoveryActive(void){return RecoveryNumber(Recovery()[@"safe"])!=0;}
static BOOL Enabled(void) {
    return !RecoveryActive()&&([Defaults() objectForKey:EnabledKey]==nil||[Defaults() boolForKey:EnabledKey]);
}
static void SaveRecovery(BOOL pending,NSInteger failures,BOOL safe) {
    [Defaults() setObject:@{@"pending":@(pending),@"failures":@(MAX(0,MIN(2,failures))),@"safe":@(safe)} forKey:RecoveryKey];
}
// Best-effort interrupted-initialization detection, not a general app crash detector.
// Only mark the small synchronous section that installs our user script.
static BOOL RecoveryInitialized=NO;
static void PrepareRecovery(void){
    if(RecoveryInitialized)return;
    RecoveryInitialized=YES;
    NSDictionary *r=Recovery();
    NSInteger failures=MAX(0,MIN(2,RecoveryNumber(r[@"failures"])));
    if(RecoveryNumber(r[@"pending"]))failures=MIN(2,failures+1);
    SaveRecovery(NO,failures,RecoveryNumber(r[@"safe"])||failures>=2);
}
static BOOL BeginInstallation(void){
    PrepareRecovery();
    if(!Enabled())return NO;
    SaveRecovery(YES,RecoveryNumber(Recovery()[@"failures"]),NO);
    return YES;
}
static void EndInstallation(BOOL success){
    NSInteger failures=success?0:MIN(2,RecoveryNumber(Recovery()[@"failures"])+1);
    SaveRecovery(NO,failures,failures>=2);
}
static void ClearRecovery(void){SaveRecovery(NO,0,NO);}
static NSArray<NSString *> *StringList(id raw) {
    if(![raw isKindOfClass:NSArray.class])return @[];
    NSMutableOrderedSet *result=[NSMutableOrderedSet orderedSet];
    for(id item in raw){
        if(result.count>=512)break;
        if([item isKindOfClass:NSString.class]&&[item length]>0&&[item length]<=253)[result addObject:item];
    }
    return result.array;
}
static NSArray<NSString *> *Blocked(void){return StringList([Defaults() objectForKey:BlockedKey]);}
static NSArray<NSString *> *DisabledProfiles(void){return StringList([Defaults() objectForKey:DisabledProfilesKey]);}
static NSArray<NSString *> *DisabledGroups(void){return StringList([Defaults() objectForKey:DisabledGroupsKey]);}
static NSDictionary<NSString *,NSString *> *SiteModes(void) {
    id raw=[Defaults() objectForKey:SiteModesKey];
    return [raw isKindOfClass:NSDictionary.class]?raw:@{};
}
static NSString *SiteMode(NSString *host) {
    id mode=host.length?SiteModes()[host]:nil;
    if([mode isEqual:@"desktop"]||[mode isEqual:@"mobile"])return mode;
    return @"auto";
}
static void SetSiteMode(NSString *host,NSString *mode) {
    if(!host.length)return;
    NSMutableDictionary *m=[SiteModes() mutableCopy];
    if([mode isEqualToString:@"desktop"]||[mode isEqualToString:@"mobile"])m[host]=mode;
    else [m removeObjectForKey:host];
    [Defaults() setObject:m forKey:SiteModesKey];
}
// Scope mode changes to ordinary browsing on exact known hosts. No OS/version spoof,
// request/header rewriting, security policy overrides or authentication changes.
static BOOL ModeHostAllowed(NSString *host) {
    if(!host.length)return NO;
    return [@[@"google.com",@"www.google.com",@"google.ru",@"www.google.ru",
        @"google.nl",@"www.google.nl",@"google.co.uk",@"www.google.co.uk",
        @"google.de",@"www.google.de",@"google.fr",@"www.google.fr",
        @"google.jp",@"www.google.jp",@"google.co.jp",@"www.google.co.jp",
        @"github.com",@"www.github.com",@"docs.github.com",
        @"chatgpt.com",@"chat.openai.com",@"youtube.com",@"www.youtube.com",@"m.youtube.com",
        @"discord.com",@"www.discord.com",@"reddit.com",@"www.reddit.com",@"old.reddit.com"] containsObject:host];
}
static BOOL OrdinaryNavigation(WKNavigationAction *action) {
    NSURL *url=action.request.URL;
    if(!action.targetFrame.isMainFrame||![url.scheme.lowercaseString isEqualToString:@"https"]||
       !ModeHostAllowed(url.host.lowercaseString)||url.user.length||url.password.length||
       (url.port&&url.port.integerValue!=443)||
       ![action.request.HTTPMethod.uppercaseString isEqualToString:@"GET"])return NO;
    NSString *path=url.path.lowercaseString ?: @"/";
    if([url.host.lowercaseString containsString:@"google."]&&
       ![@[@"/",@"",@"/search"] containsObject:path])return NO;
    for(NSString *part in path.pathComponents){
        if([@[@"login",@"logout",@"signin",@"signout",@"signup",@"sign-in",@"sign-out",@"sign-up",
              @"auth",@"oauth",@"oauth2",@"authorize",@"account",@"accounts",@"session",@"sessions",
              @"sso",@"verify",@"verification",@"age-verification",@"checkout",@"payment",@"payments",
              @"billing",@"settings",@"security"] containsObject:part])return NO;
    }
    return YES;
}
static void ApplySiteMode(WKWebView *view,WKNavigationAction *action,WKNavigationActionPolicy policy,WKWebpagePreferences *preferences) {
    if(policy!=WKNavigationActionPolicyAllow||!preferences||!Enabled()||
       !objc_getAssociatedObject(view,&GestureKey)||!OrdinaryNavigation(action))return;
    NSString *host=action.request.URL.host.lowercaseString;
    if([Blocked() containsObject:host])return;
    NSString *mode=SiteMode(host);
    if([mode isEqualToString:@"desktop"])preferences.preferredContentMode=WKContentModeDesktop;
    else if([mode isEqualToString:@"mobile"])preferences.preferredContentMode=WKContentModeMobile;
}
// Only wrap an existing modern navigation-policy method. Preserve the host delegate,
// its original decision, authentication handlers, and all other callbacks.
typedef void (*ZWPolicyIMP)(id,SEL,WKWebView *,WKNavigationAction *,WKWebpagePreferences *,void (^)(WKNavigationActionPolicy,WKWebpagePreferences *));
static void InstallModeHook(id delegate) {
    if(!delegate||!Enabled()||!SiteModes().count)return;
    Class cls=object_getClass(delegate);
    SEL sel=@selector(webView:decidePolicyForNavigationAction:preferences:decisionHandler:);
    @synchronized(WKWebView.class){
        if(objc_getAssociatedObject(cls,&ModeHookKey))return;
        Method method=class_getInstanceMethod(cls,sel);
        if(!method||!method_getTypeEncoding(method))return;
        IMP imp=method_getImplementation(method);
        if(!imp)return;
        // An inherited implementation may already be wrapped.
        Class parent=class_getSuperclass(cls);
        while(parent){
            Method inherited=class_getInstanceMethod(parent,sel);
            if(inherited&&method_getImplementation(inherited)==imp&&objc_getAssociatedObject(parent,&ModeHookKey))return;
            parent=class_getSuperclass(parent);
        }
        ZWPolicyIMP original=(ZWPolicyIMP)imp;
        IMP wrapper=imp_implementationWithBlock(^(id target,WKWebView *view,WKNavigationAction *action,WKWebpagePreferences *prefs,void (^decision)(WKNavigationActionPolicy,WKWebpagePreferences *)){
            if(!decision){original(target,sel,view,action,prefs,decision);return;}
            original(target,sel,view,action,prefs,^(WKNavigationActionPolicy policy,WKWebpagePreferences *actual){
                ApplySiteMode(view,action,policy,actual);
                decision(policy,actual);
            });
        });
        if(!wrapper)return;
        if(!class_addMethod(cls,sel,wrapper,method_getTypeEncoding(method)))method_setImplementation(method,wrapper);
        objc_setAssociatedObject(cls,&ModeHookKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
// Observe only existing public delegate callbacks. Never modify responses, policy,
// cookies, request headers, or authentication; no delegate proxy is installed.
typedef void (*ZWResponseIMP)(id,SEL,WKWebView *,WKNavigationResponse *,void (^)(WKNavigationResponsePolicy));
static void InstallResponseHook(id delegate){
    if(!delegate)return;
    Class cls=object_getClass(delegate);
    SEL sel=@selector(webView:decidePolicyForNavigationResponse:decisionHandler:);
    @synchronized(WKWebView.class){
        if(objc_getAssociatedObject(cls,&ResponseHookKey))return;
        Method method=class_getInstanceMethod(cls,sel);
        if(!method||!method_getTypeEncoding(method))return;
        IMP imp=method_getImplementation(method);
        if(!imp)return;
        for(Class parent=class_getSuperclass(cls);parent;parent=class_getSuperclass(parent)){
            Method inherited=class_getInstanceMethod(parent,sel);
            if(inherited&&method_getImplementation(inherited)==imp&&objc_getAssociatedObject(parent,&ResponseHookKey))return;
        }
        ZWResponseIMP original=(ZWResponseIMP)imp;
        IMP wrapper=imp_implementationWithBlock(^(id target,WKWebView *view,WKNavigationResponse *response,void (^decision)(WKNavigationResponsePolicy)){
            if(objc_getAssociatedObject(view,&GestureKey)&&response.isForMainFrame){
                NSHTTPURLResponse *http=[response.response isKindOfClass:NSHTTPURLResponse.class]?(NSHTTPURLResponse *)response.response:nil;
                NSNumber *status=http?@(http.statusCode):nil;
                objc_setAssociatedObject(view,&ResponseStatusKey,status,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
            original(target,sel,view,response,decision);
        });
        if(!wrapper)return;
        if(!class_addMethod(cls,sel,wrapper,method_getTypeEncoding(method)))method_setImplementation(method,wrapper);
        objc_setAssociatedObject(cls,&ResponseHookKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
static BOOL Russian(void) {
    NSString *lang = [Defaults() stringForKey:LanguageKey];
    if ([lang isEqualToString:@"ru"]) return YES;
    if ([lang isEqualToString:@"en"]) return NO;
    return [[NSLocale preferredLanguages].firstObject hasPrefix:@"ru"];
}
static NSString *L(NSString *ru, NSString *en) { return Russian() ? ru : en; }
// The only remotely updateable data is a bounded list of built-in features to disable.
// No executable code, URLs, credentials, or security configuration is accepted.
static NSString *const PolicyURL=@"https://raw.githubusercontent.com/zrazefine/ten15ios/zrazewebfix/ZrazeWebFix/patch-policy.json";
static const NSUInteger PolicyLimit=16384;
static NSUInteger PolicyEpoch=0;
static NSArray *KnownGroups(void){return @[@"javascript",@"webapi",@"css",@"profiles"];}
static BOOL PolicyInteger(id value,NSInteger min,NSInteger max){
    if(![value isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID())return NO;
    double d=[value doubleValue];NSInteger n=[value integerValue];
    return n>=min&&n<=max&&d==(double)n;
}
static BOOL ValidCoreVersion(id value){
    if(![value isKindOfClass:NSString.class]||[value length]>11)return NO;
    NSArray *parts=[value componentsSeparatedByString:@"."];
    if(parts.count!=3)return NO;
    NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    for(NSString *part in parts){
        if(!part.length||part.length>3||[part rangeOfCharacterFromSet:invalid].location!=NSNotFound||
           (part.length>1&&[part hasPrefix:@"0"]))return NO;
    }
    return YES;
}
static NSDictionary *ValidatePolicy(id raw){
    if(![raw isKindOfClass:NSDictionary.class]||([raw count]!=4&&[raw count]!=5))return nil;
    NSDictionary *d=raw;
    NSSet *allowed=[NSSet setWithArray:@[@"schema",@"revision",@"disabledGroups",@"disabledProfiles",@"latestCore"]];
    for(id key in d)if(![allowed containsObject:key])return nil;
    id latest=d[@"latestCore"];
    if(latest&&!ValidCoreVersion(latest))return nil;
    if(!PolicyInteger(d[@"schema"],1,1)||!PolicyInteger(d[@"revision"],0,1000000000))return nil;
    NSArray *groups=d[@"disabledGroups"],*hosts=d[@"disabledProfiles"];
    if(![groups isKindOfClass:NSArray.class]||groups.count>4||
       ![hosts isKindOfClass:NSArray.class]||hosts.count>64)return nil;
    NSMutableSet *seen=[NSMutableSet set];
    for(id group in groups){
        if(![group isKindOfClass:NSString.class]||![KnownGroups() containsObject:group]||[seen containsObject:group])return nil;
        [seen addObject:group];
    }
    [seen removeAllObjects];
    for(id host in hosts){
        if(![host isKindOfClass:NSString.class]||!ModeHostAllowed(host)||[seen containsObject:host])return nil;
        [seen addObject:host];
    }
    return @{@"schema":@1,@"revision":d[@"revision"],@"disabledGroups":[groups copy],@"disabledProfiles":[hosts copy],@"latestCore":latest?:@"0.0.0"};
}
static NSDictionary *BundledPolicy(void){return @{@"schema":@1,@"revision":@0,@"disabledGroups":@[],@"disabledProfiles":@[],@"latestCore":@"0.0.0"};}
static NSDictionary *PolicyState(void){
    id d=[Defaults() objectForKey:PolicyStateKey];
    return [d isKindOfClass:NSDictionary.class]?d:@{};
}
static NSDictionary *ActivePolicy(void){return ValidatePolicy(PolicyState()[@"active"])?:BundledPolicy();}
static NSString *AvailableCore(void){
    NSString *latest=ActivePolicy()[@"latestCore"];
    return [latest compare:ZWVersion options:NSNumericSearch]==NSOrderedDescending?latest:nil;
}
static NSInteger HighestPolicy(void){
    id n=PolicyState()[@"highest"];
    NSInteger high=PolicyInteger(n,0,1000000000)?[n integerValue]:0;
    return MAX(high,[ActivePolicy()[@"revision"] integerValue]);
}
static BOOL HasRollback(void){return ValidatePolicy(PolicyState()[@"previous"])!=nil;}
static NSString *AcceptPolicy(NSData *data){
    if(!data.length||data.length>PolicyLimit)return @"invalid";
    id json=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    NSDictionary *p=ValidatePolicy(json);
    if(!p||[p[@"revision"] integerValue]==0)return @"invalid";
    NSInteger revision=[p[@"revision"] integerValue];
    if(revision<=HighestPolicy())return @"current";
    // Store both snapshots and the anti-replay revision in one preference value.
    [Defaults() setObject:@{@"active":p,@"previous":ActivePolicy(),@"highest":@(revision)} forKey:PolicyStateKey];
    return @"updated";
}
static BOOL RollbackPolicy(void){
    NSDictionary *previous=ValidatePolicy(PolicyState()[@"previous"]);
    if(!previous)return NO;
    PolicyEpoch++;
    [Defaults() setObject:@{@"active":previous,@"highest":@(HighestPolicy())} forKey:PolicyStateKey];
    return YES;
}
static void ResetPolicy(void){
    PolicyEpoch++;
    [Defaults() setObject:@{@"active":BundledPolicy(),@"highest":@(HighestPolicy())} forKey:PolicyStateKey];
}
static NSArray *MergeDisabled(NSArray *local,NSArray *remote){
    NSMutableOrderedSet *set=[NSMutableOrderedSet orderedSetWithArray:local];
    [set addObjectsFromArray:remote];return set.array;
}
@interface ZWPolicyFetch : NSObject <NSURLSessionDataDelegate>
@property(nonatomic,strong) NSMutableData *data;
@property(nonatomic,copy) void (^finish)(NSString *);
@property(nonatomic) BOOL validResponse;
@property(nonatomic) NSUInteger epoch;
@end
@implementation ZWPolicyFetch
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler {
    completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    NSHTTPURLResponse *http=[response isKindOfClass:NSHTTPURLResponse.class]?(NSHTTPURLResponse *)response:nil;
    self.validResponse=http&&http.statusCode==200&&[http.URL.absoluteString isEqualToString:PolicyURL]&&
        (http.expectedContentLength<0||http.expectedContentLength<=(int64_t)PolicyLimit);
    completionHandler(self.validResponse?NSURLSessionResponseAllow:NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    if(data.length>PolicyLimit-self.data.length){self.validResponse=NO;[task cancel];return;}
    [self.data appendData:data];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    NSString *status=self.epoch!=PolicyEpoch?@"discarded":((!error&&self.validResponse)?AcceptPolicy(self.data):@"network");
    void (^done)(NSString *)=self.finish;self.finish=nil;
    [session finishTasksAndInvalidate];
    if(done)done(status);
}
@end
static BOOL PolicyChecking=NO;
static void CheckPolicy(BOOL manual,void (^done)(NSString *)){
    // All callers and delegate callbacks are serialized on the main queue.
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{CheckPolicy(manual,done);});return;}
    if(PolicyChecking){if(done)done(@"busy");return;}
    if(!manual){
        if(!Enabled()||![Defaults() boolForKey:AutoUpdatesKey])return;
        NSTimeInterval last=[Defaults() doubleForKey:LastCheckKey];
        NSTimeInterval now=NSDate.date.timeIntervalSince1970;
        if(last>0&&now>=last&&now-last<86400)return;
    }
    PolicyChecking=YES;
    [Defaults() setDouble:NSDate.date.timeIntervalSince1970 forKey:LastCheckKey];
    NSURLSessionConfiguration *c=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    c.HTTPShouldSetCookies=NO;c.HTTPCookieStorage=nil;c.URLCredentialStorage=nil;c.URLCache=nil;
    c.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
    c.timeoutIntervalForRequest=12;c.timeoutIntervalForResource=20;
    ZWPolicyFetch *delegate=[ZWPolicyFetch new];delegate.data=[NSMutableData data];delegate.epoch=PolicyEpoch;
    delegate.finish=^(NSString *status){PolicyChecking=NO;if(done)done(status);};
    NSURLSession *session=[NSURLSession sessionWithConfiguration:c delegate:delegate delegateQueue:NSOperationQueue.mainQueue];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:[NSURL URLWithString:PolicyURL]];
    request.HTTPMethod=@"GET";[request setValue:[@"ZrazeWebFix/" stringByAppendingString:ZWVersion] forHTTPHeaderField:@"User-Agent"];
    [[session dataTaskWithRequest:request] resume];
}
static NSString *ScriptSource(void) {
    NSDictionary *config = @{@"enabled":@(Enabled()), @"blocked":Blocked(),
        @"diagnostics":@([Defaults() boolForKey:DiagnosticsKey]),
        @"chatStreams":@([Defaults() boolForKey:ChatStreamsKey]), @"disabledProfiles":MergeDisabled(DisabledProfiles(),ActivePolicy()[@"disabledProfiles"]), @"disabledGroups":MergeDisabled(DisabledGroups(),ActivePolicy()[@"disabledGroups"])};
    NSData *json = [NSJSONSerialization dataWithJSONObject:config options:0 error:nil];
    NSString *settings = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    NSString *script = [[NSString alloc] initWithBytes:zw_script_bytes length:zw_script_length encoding:NSUTF8StringEncoding];
    NSString *githubUI = [[NSString alloc] initWithBytes:zw_github_ui_bytes length:zw_github_ui_length encoding:NSUTF8StringEncoding];
    if (!settings || !script || !githubUI) return nil;
    return [NSString stringWithFormat:@"(function(){var ZW_CONFIG=%@;\nvar ZW_GITHUB_UI=function(){\n%@\n};\n%@\n})();",settings,githubUI,script];
}
static UIViewController *Presenter(UIView *view) {
    UIViewController *c = view.window.rootViewController;
    if (!c) return nil;
    for (NSInteger i=0;i<20;i++) {
        if (c.presentedViewController) c=c.presentedViewController;
        else if ([c isKindOfClass:UINavigationController.class] && ((UINavigationController *)c).visibleViewController)
            c=((UINavigationController *)c).visibleViewController;
        else if ([c isKindOfClass:UITabBarController.class] && ((UITabBarController *)c).selectedViewController)
            c=((UITabBarController *)c).selectedViewController;
        else break;
    }
    return c;
}
static void SetMember(NSString *key, NSString *value, BOOL member) {
    if (!value.length) return;
    id raw=[Defaults() objectForKey:key];
    NSMutableArray *values=[StringList(raw) mutableCopy];
    [values removeObject:value];
    if (member && values.count<512 && value.length<=253) [values addObject:value];
    [Defaults() setObject:values forKey:key];
}
// Use the existing live web view: no second browser, new data store, or
// alteration of host navigation, authentication or content policy.
static char ZWFullscreenKey, ZWAutoSeenKey;
static NSString *const ZWAutoFullscreenKey=@"org.zrazefine.webfix.autoFullscreenHosts";
static BOOL ZWGoogleApp(void){return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.google.GoogleMobile"];}
static NSArray *ZWAutoHosts(void){return StringList([Defaults() objectForKey:ZWAutoFullscreenKey]);}
static BOOL ZWWebURL(NSURL *url){
    NSString *scheme=url.scheme.lowercaseString;
    return url.host.length&&!url.user.length&&!url.password.length&&
        ([scheme isEqualToString:@"https"]||[scheme isEqualToString:@"http"]);
}
static NSURL *ZWHomeURL(NSURL *url){
    if(!ZWWebURL(url))return nil;
    // Do not export session tokens, search terms or account-specific paths.
    NSURLComponents *parts=[NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    parts.path=@"/";parts.query=nil;parts.fragment=nil;parts.user=nil;parts.password=nil;
    return parts.URL;
}
static UIView *ZWConstraintView(id item){
    if([item isKindOfClass:UIView.class])return item;
    if([item isKindOfClass:UILayoutGuide.class])return ((UILayoutGuide *)item).owningView;
    return nil;
}
static BOOL ZWInsideView(id item, UIView *root){
    UIView *v=ZWConstraintView(item);
    return v&&(v==root||[v isDescendantOfView:root]);
}
static BOOL ZWCanExpand(WKWebView *web){
    if(!web||!web.window||!web.superview||!ZWWebURL(web.URL))return NO;
    if(web.hidden||web.alpha<0.01||CGRectIsEmpty(web.bounds))return NO;
    if([web.nextResponder isKindOfClass:UIViewController.class])return NO;
    for(UIView *v=web.superview;v;v=v.superview){
        if(v.hidden||v.alpha<0.01)return NO;
        // Don't detach a managed arranged subview from its stack.
        if([v isKindOfClass:UIStackView.class]&&[((UIStackView *)v).arrangedSubviews containsObject:web])return NO;
    }
    return YES;
}
@interface ZWFullscreen : UIViewController
@property(nonatomic,strong) WKWebView *web;
@property(nonatomic,weak) UIView *originalParent;
@property(nonatomic,copy) NSArray<NSLayoutConstraint *> *originalConstraints;
@property(nonatomic) NSUInteger originalIndex;
@property(nonatomic) CGRect originalFrame;
@property(nonatomic) UIViewAutoresizing originalAutoresizing;
@property(nonatomic) BOOL originalTranslates;
@property(nonatomic) UIScrollViewContentInsetAdjustmentBehavior originalInsetBehavior;
@property(nonatomic) BOOL attached;
@property(nonatomic,strong) NSTimer *backgroundTimer;
@property(nonatomic,strong) UIView *viewport;
@property(nonatomic,copy) NSArray<NSLayoutConstraint *> *viewportConstraints;
@property(nonatomic) BOOL originalClips;
@property(nonatomic) BOOL originalScrollClips;
- (void)closeFullscreen;
- (void)restoreWeb;
@end
@implementation ZWFullscreen
- (void)viewDidLoad{
    [super viewDidLoad];
    self.view.backgroundColor=self.web.underPageBackgroundColor ?: UIColor.systemBackgroundColor;
    self.modalInPresentation=YES;
    self.view.clipsToBounds=YES;
    self.viewport=[UIView new];
    self.viewport.clipsToBounds=YES;
    self.viewport.backgroundColor=self.view.backgroundColor;
    [self.view addSubview:self.viewport];
}
- (BOOL)prefersStatusBarHidden{return YES;}
- (BOOL)accessibilityPerformEscape{
    [self closeFullscreen];return YES;
}
- (void)updateBackground{
    UIColor *color=self.web.underPageBackgroundColor ?: UIColor.systemBackgroundColor;
    if(![self.view.backgroundColor isEqual:color])self.view.backgroundColor=color;
    if(![self.viewport.backgroundColor isEqual:color])self.viewport.backgroundColor=color;
}
- (CGRect)webFrame{
    // Keep web controls out of the notch and side cutouts while the native
    // backdrop matches WebKit's page background. No browser overlay.
    UIEdgeInsets safe=self.view.safeAreaInsets;
    UIEdgeInsets windowSafe=self.view.window.safeAreaInsets;
    CGFloat top=MAX(12.0,MAX(safe.top,windowSafe.top));
    CGFloat left=MAX(safe.left,windowSafe.left);
    CGFloat right=MAX(safe.right,windowSafe.right);
    CGFloat bottom=MAX(safe.bottom,windowSafe.bottom);
    // Avoid placing links or text underneath the home indicator.
    return UIEdgeInsetsInsetRect(self.view.bounds,UIEdgeInsetsMake(top,left,bottom,right));
}
- (void)viewDidAppear:(BOOL)animated{
    [super viewDidAppear:animated];
    if(self.attached)return;
    WKWebView *web=self.web;
    if(!ZWCanExpand(web)){
        [self dismissViewControllerAnimated:YES completion:nil];return;
    }
    UIView *parent=web.superview;
    self.originalParent=parent;
    self.originalIndex=[parent.subviews indexOfObjectIdenticalTo:web];
    self.originalFrame=web.frame;self.originalAutoresizing=web.autoresizingMask;
    self.originalTranslates=web.translatesAutoresizingMaskIntoConstraints;
    self.originalInsetBehavior=web.scrollView.contentInsetAdjustmentBehavior;
    self.originalClips=web.clipsToBounds;
    self.originalScrollClips=web.scrollView.clipsToBounds;
    // Use native geometry only. Keep page styles and browser policies intact.
    web.clipsToBounds=YES;
    web.scrollView.clipsToBounds=YES;
    web.scrollView.contentInsetAdjustmentBehavior=UIScrollViewContentInsetAdjustmentNever;
    NSMutableArray *constraints=[NSMutableArray array];
    // UIKit removes ancestor constraints when detaching a view. Keep only the
    // active ones touching this subtree, then restore them to the same parent.
    for(UIView *v=parent;v;v=v.superview){
        for(NSLayoutConstraint *constraint in v.constraints){
            if(constraint.active&&(ZWInsideView(constraint.firstItem,web)||ZWInsideView(constraint.secondItem,web)))
                [constraints addObject:constraint];
        }
    }
    self.originalConstraints=[constraints copy];
    [NSLayoutConstraint deactivateConstraints:self.originalConstraints];
    self.attached=YES;
    [web removeFromSuperview];
    self.viewport.frame=[self webFrame];
    web.translatesAutoresizingMaskIntoConstraints=NO;
    [self.viewport addSubview:web];
    self.viewportConstraints=@[
        [web.topAnchor constraintEqualToAnchor:self.viewport.topAnchor],
        [web.bottomAnchor constraintEqualToAnchor:self.viewport.bottomAnchor],
        [web.leadingAnchor constraintEqualToAnchor:self.viewport.leadingAnchor],
        [web.trailingAnchor constraintEqualToAnchor:self.viewport.trailingAnchor]
    ];
    [NSLayoutConstraint activateConstraints:self.viewportConstraints];
    [self.viewport layoutIfNeeded];
    objc_setAssociatedObject(web,&ZWFullscreenKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [self updateBackground];
    __weak typeof(self) weakSelf=self;
    self.backgroundTimer=[NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(__unused NSTimer *timer){
        ZWFullscreen *strongSelf=weakSelf;
        if(!strongSelf.attached)return;
        if(strongSelf.web.superview!=strongSelf.viewport){
            // A host-owned replacement of the page must not leave a blank modal.
            if(!strongSelf.presentedViewController)[strongSelf closeFullscreen];
            return;
        }
        [strongSelf updateBackground];
        [strongSelf layoutViewport];
    }];
}
- (void)layoutViewport{
    if(!self.attached||self.web.superview!=self.viewport)return;
    CGRect frame=[self webFrame];
    if(!CGRectEqualToRect(self.viewport.frame,frame))self.viewport.frame=frame;
    [self.viewport setNeedsLayout];
}
- (void)viewDidLayoutSubviews{
    [super viewDidLayoutSubviews];
    [self layoutViewport];
}
- (void)viewSafeAreaInsetsDidChange{
    [super viewSafeAreaInsetsDidChange];
    [self layoutViewport];
}
- (void)restoreWeb{
    [self.backgroundTimer invalidate];self.backgroundTimer=nil;
    if(!self.attached)return;
    self.attached=NO;
    WKWebView *web=self.web;
    objc_setAssociatedObject(web,&ZWFullscreenKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *parent=self.originalParent;
    [NSLayoutConstraint deactivateConstraints:self.viewportConstraints];
    self.viewportConstraints=nil;
    // If the host already moved its web view, do not fight its lifecycle.
    if(web.superview!=self.viewport){self.originalConstraints=nil;return;}
    [web removeFromSuperview];
    web.translatesAutoresizingMaskIntoConstraints=self.originalTranslates;
    web.autoresizingMask=self.originalAutoresizing;
    web.scrollView.contentInsetAdjustmentBehavior=self.originalInsetBehavior;
    web.clipsToBounds=self.originalClips;
    web.scrollView.clipsToBounds=self.originalScrollClips;
    web.frame=self.originalFrame;
    if(parent){
        [parent insertSubview:web atIndex:MIN(self.originalIndex,parent.subviews.count)];
        NSMutableArray *valid=[NSMutableArray array];
        for(NSLayoutConstraint *constraint in self.originalConstraints){
            UIView *a=ZWConstraintView(constraint.firstItem),*b=ZWConstraintView(constraint.secondItem);
            if(!a)continue;
            if(!b){[valid addObject:constraint];continue;}
            // Reactivate only constraints that still have a common ancestor.
            for(UIView *v=a;v;v=v.superview){
                if(b==v||[b isDescendantOfView:v]){[valid addObject:constraint];break;}
            }
        }
        [NSLayoutConstraint activateConstraints:valid];
        [parent setNeedsLayout];
    }
    self.originalConstraints=nil;
}
- (void)closeFullscreen{
    [self restoreWeb];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillDisappear:(BOOL)animated{
    [super viewWillDisappear:animated];
    if(self.isBeingDismissed||self.presentingViewController.isBeingDismissed)[self restoreWeb];
}
- (void)viewDidDisappear:(BOOL)animated{
    [super viewDidDisappear:animated];
    if(!self.presentingViewController)[self restoreWeb];
}
- (void)dealloc{[_backgroundTimer invalidate];}
@end
// Optional auto fullscreen for explicitly selected exact hosts in Google.
// Weak references only, no browsing history, no URL or credential collection.
static NSHashTable<WKWebView *> *ZWAutoViews;
static NSTimer *ZWAutoTimer;
static BOOL ZWAutoEligible(NSURL *url){
    if(!ZWWebURL(url)||![url.scheme.lowercaseString isEqualToString:@"https"])return NO;
    NSString *host=url.host.lowercaseString;
    if([host hasPrefix:@"auth."]||[host hasPrefix:@"accounts."]||[host hasPrefix:@"login."]||
       [host hasPrefix:@"pay."]||[host hasPrefix:@"checkout."]||[host hasPrefix:@"id."])return NO;
    for(NSString *part in url.path.lowercaseString.pathComponents){
        if([@[@"auth",@"oauth",@"oauth2",@"authorize",@"login",@"signin",@"sign-in",@"signup",@"sign-up",
              @"account",@"accounts",@"session",@"sessions",@"sso",@"verify",@"verification",@"age-verification",
              @"checkout",@"payment",@"payments",@"billing",@"security"] containsObject:part])return NO;
    }
    return YES;
}
static void ZWAutoTick(void){
    if(!Enabled()||!ZWGoogleApp()||!ZWAutoHosts().count||UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    for(WKWebView *web in ZWAutoViews.allObjects){
        NSString *host=web.URL.host.lowercaseString?:@"";
        NSString *seen=objc_getAssociatedObject(web,&ZWAutoSeenKey);
        if(seen&&![seen isEqualToString:host])objc_setAssociatedObject(web,&ZWAutoSeenKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(objc_getAssociatedObject(web,&ZWFullscreenKey)||[seen isEqualToString:host]||
           ![ZWAutoHosts() containsObject:host]||[Blocked() containsObject:host]||!ZWAutoEligible(web.URL)||
           web.loading||!web.window.isKeyWindow||!ZWCanExpand(web))continue;
        UIViewController *p=Presenter(web);
        if(!p||p.presentedViewController||p.isBeingDismissed||p.isBeingPresented||
           ![web isDescendantOfView:p.view]||[p isKindOfClass:UIAlertController.class]||
           [p isKindOfClass:ZWFullscreen.class]||[p isKindOfClass:UINavigationController.class])continue;
        // Only the visible foreground page, never a preloaded hidden tab.
        CGPoint pt=[web convertPoint:CGPointMake(CGRectGetMidX(web.bounds),CGRectGetMidY(web.bounds)) toView:web.window];
        UIView *hit=[web.window hitTest:pt withEvent:nil];
        if(!(hit==web||[hit isDescendantOfView:web]))continue;
        if(!CGRectContainsPoint(web.window.bounds,pt))continue;
        objc_setAssociatedObject(web,&ZWAutoSeenKey,host,OBJC_ASSOCIATION_COPY_NONATOMIC);
        ZWFullscreen *full=[ZWFullscreen new];full.web=web;
        full.modalPresentationStyle=UIModalPresentationOverFullScreen;
        full.modalPresentationCapturesStatusBarAppearance=YES;
        [p presentViewController:full animated:YES completion:nil];
        break;
    }
}
static void ZWRegisterAutoView(WKWebView *web){
    if(!ZWGoogleApp()||!NSThread.isMainThread||!web)return;
    if(!ZWAutoViews)ZWAutoViews=[NSHashTable weakObjectsHashTable];
    [ZWAutoViews addObject:web];
    if(!ZWAutoTimer)ZWAutoTimer=[NSTimer scheduledTimerWithTimeInterval:0.7 repeats:YES block:^(__unused NSTimer *t){ZWAutoTick();}];
}
static NSDictionary *ZWRow(NSString *identifier, NSString *title, NSString *detail, NSString *kind, BOOL on) {
    return @{@"id":identifier,@"title":title,@"detail":detail ?: @"",@"kind":kind,@"on":@(on)};
}
@interface ZWSettings : UIViewController <UITableViewDataSource,UITableViewDelegate>
@property(nonatomic,weak) WKWebView *webView;
@property(nonatomic,copy) NSString *host;
@property(nonatomic,strong) UISegmentedControl *segments;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UILabel *footer;
@property(nonatomic,copy) NSArray<NSDictionary *> *rows;
@property(nonatomic) BOOL changed;
@end
@implementation ZWSettings
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title=@"ZrazeWebFix";
    self.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    self.view.backgroundColor=UIColor.blackColor;
    self.view.tintColor=UIColor.whiteColor;
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:L(@"Готово",@"Done") style:UIBarButtonItemStyleDone target:self action:@selector(close)];
    self.segments=[[UISegmentedControl alloc] initWithItems:@[L(@"Общие",@"General"),L(@"Сайты",@"Sites"),L(@"Тесты",@"Tests"),L(@"Инфо",@"About")]];
    self.segments.selectedSegmentIndex=objc_getAssociatedObject(self.webView,&ZWFullscreenKey)?1:0;
    self.segments.selectedSegmentTintColor=[UIColor colorWithWhite:0.25 alpha:1];
    [self.segments addTarget:self action:@selector(refresh) forControlEvents:UIControlEventValueChanged];
    self.table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.table.backgroundColor=UIColor.blackColor;
    self.table.separatorColor=[UIColor colorWithWhite:0.22 alpha:1];
    self.table.dataSource=self; self.table.delegate=self;
    self.table.rowHeight=UITableViewAutomaticDimension;
    self.table.estimatedRowHeight=58;
    self.footer=[UILabel new];
    self.footer.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.footer.adjustsFontForContentSizeCategory=YES;
    self.footer.textColor=[UIColor colorWithWhite:0.7 alpha:1];
    self.footer.numberOfLines=0;
    self.footer.textAlignment=NSTextAlignmentCenter;
    for(UIView *v in @[self.segments,self.table,self.footer]) {
        v.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:v];
    }
    UILayoutGuide *g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.segments.topAnchor constraintEqualToAnchor:g.topAnchor constant:8],
        [self.segments.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:16],
        [self.segments.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-16],
        [self.table.topAnchor constraintEqualToAnchor:self.segments.bottomAnchor constant:4],
        [self.table.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:g.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.footer.topAnchor constant:-8],
        [self.footer.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:16],
        [self.footer.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-16],
        [self.footer.bottomAnchor constraintEqualToAnchor:g.bottomAnchor constant:-12]
    ]];
    [self refresh];
    __weak typeof(self) weakSelf=self;
    CheckPolicy(NO,^(NSString *status){if([status isEqualToString:@"updated"]){weakSelf.changed=YES;[weakSelf refresh];}});
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)toggleFullscreen{
    WKWebView *web=self.webView;
    if(objc_getAssociatedObject(web,&ZWFullscreenKey)){
        UIViewController *p=self.navigationController.presentingViewController;
        if(![p isKindOfClass:ZWFullscreen.class]){
            [self showMessage:L(@"На весь экран",@"Fullscreen") message:L(@"Для выхода откройте меню тройным тапом тремя пальцами.",@"Open the menu with a three-finger triple tap to exit.")];return;
        }
        ZWFullscreen *full=(ZWFullscreen *)p;
        [self dismissViewControllerAnimated:YES completion:^{[full closeFullscreen];}];return;
    }
    if(!ZWCanExpand(web)){
        [self showMessage:L(@"На весь экран",@"Fullscreen") message:L(@"Это приложение или страница не поддерживает перенос веб-окна.",@"This app or page does not support moving the web view.")];return;
    }
    UIViewController *host=self.navigationController.presentingViewController;
    if(!host||!host.view.window)return;
    objc_setAssociatedObject(web,&ZWAutoSeenKey,web.URL.host.lowercaseString,OBJC_ASSOCIATION_COPY_NONATOMIC);
    [self dismissViewControllerAnimated:YES completion:^{
        if(!ZWCanExpand(web)||!host.view.window||host.presentedViewController)return;
        ZWFullscreen *full=[ZWFullscreen new];full.web=web;
        full.modalPresentationStyle=UIModalPresentationOverFullScreen;
        full.modalPresentationCapturesStatusBarAppearance=YES;
        [host presentViewController:full animated:YES completion:nil];
    }];
}
- (void)homeScreenHelp{
    NSURL *url=ZWHomeURL(self.webView.URL);
    if(!url){[self showMessage:L(@"Экран «Домой»",@"Home Screen") message:L(@"Адрес сайта недоступен.",@"Website address unavailable.")];return;}
    if(ZWGoogleApp()){
        if(!ZWAutoEligible(url)||!ZWAutoEligible(self.webView.URL)||[Blocked() containsObject:self.host]||!Enabled()){
            [self showMessage:L(@"Создать ярлык",@"Create shortcut") message:L(@"Для автоматического полноэкранного запуска откройте обычную HTTPS-страницу с включёнными исправлениями.",@"For automatic fullscreen, open an ordinary HTTPS page with compatibility enabled.")];return;
        }
        NSURLComponents *link=[NSURLComponents new];link.scheme=@"google";link.host=@"open-url";
        link.queryItems=@[[NSURLQueryItem queryItemWithName:@"url" value:url.absoluteString]];
        NSString *command=link.URL.absoluteString;
        if(!command.length)return;
        // User explicitly initiates setup. The only copied data is the
        // site's origin, encoded into the experimental Google URL scheme.
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Создать ярлык",@"Create shortcut")
            message:L(@"Ссылка скопируется, автофуллскрин включится для сайта и откроется редактор Команд. Добавьте действие «Открыть URL», вставьте ссылку, проверьте запуск и выберите «На экран Домой». Схема Google экспериментальная и может не работать в вашей версии приложения.",
                      @"The link will be copied, auto fullscreen enabled for this site, and the Shortcuts editor opened. Add Open URLs, paste the link, test it, and select Add to Home Screen. The experimental Google URL scheme may not work in your app version.")
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Создать",@"Create") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
            SetMember(ZWAutoFullscreenKey,url.host.lowercaseString,YES);
            // Do not immediately re-enter fullscreen on returning from the editor.
            objc_setAssociatedObject(self.webView,&ZWAutoSeenKey,url.host.lowercaseString,OBJC_ASSOCIATION_COPY_NONATOMIC);
            [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text":command}] options:@{UIPasteboardOptionLocalOnly:@YES,UIPasteboardOptionExpirationDate:[NSDate dateWithTimeIntervalSinceNow:900]}];
            [self refresh];
            [UIApplication.sharedApplication openURL:[NSURL URLWithString:@"shortcuts://create-shortcut"] options:@{} completionHandler:^(BOOL success){
                if(!success)dispatch_async(dispatch_get_main_queue(),^{[self showMessage:L(@"Ссылка скопирована",@"Link copied") message:L(@"Откройте «Команды» вручную и создайте действие «Открыть URL».",@"Open Shortcuts manually and create an Open URLs action.")];});
            }];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"На экран «Домой»",@"Add to Home Screen")
        message:L(@"Скопируйте адрес, откройте его в Safari, затем «Поделиться» → «На экран Домой». На iOS 15 отдельное полноэкранное окно зависит от поддержки веб-приложения самим сайтом. Твик не переносится в Safari или ярлык автоматически.",
                  @"Copy the address, open it in Safari, then Share → Add to Home Screen. On iOS 15 a standalone fullscreen window depends on website support. The tweak is not automatically transferred to Safari or the shortcut.")
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Скопировать адрес сайта",@"Copy site address") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text":url.absoluteString}] options:@{UIPasteboardOptionLocalOnly:@YES,UIPasteboardOptionExpirationDate:[NSDate dateWithTimeIntervalSinceNow:600]}];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Закрыть",@"Close") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)refresh {
    NSMutableArray *r=[NSMutableArray array];
    NSInteger page=self.segments.selectedSegmentIndex;
    if(page==0){
        [r addObject:ZWRow(@"enabled",L(@"Исправления",@"Compatibility"),RecoveryActive()?L(@"Защитный режим после незавершённых установок",@"Recovery mode after interrupted installations"):L(@"Отключение — безопасный режим",@"Off = safe mode"),@"switch",Enabled())];
        if(RecoveryActive())[r addObject:ZWRow(@"recover",L(@"Восстановить исправления",@"Restore compatibility"),L(@"Сброс защиты после проверки",@"Reset recovery after review"),@"action",NO)];
        [r addObject:ZWRow(@"chatStreams",L(@"Потоки ChatGPT — эксперимент",@"ChatGPT streams — experimental"),L(@"По умолчанию выключено; не влияет на вход",@"Off by default; does not affect login"),@"switch",[Defaults() boolForKey:ChatStreamsKey])];
        NSArray *groups=@[
            @[@"javascript",@"JavaScript",L(@"Современные функции языка",@"Modern language methods")],
            @[@"webapi",@"Web API",L(@"Работа с URL, файлами и ответами",@"URL, files and response helpers")],
            @[@"css",@"CSS",L(@"Совместимые свойства оформления",@"Compatible style properties")],
            @[@"profiles",L(@"Профили сайтов",@"Site profiles"),L(@"Экспериментальные исправления",@"Experimental workarounds")]
        ];
        for(NSArray *a in groups){
            BOOL remote=[ActivePolicy()[@"disabledGroups"] containsObject:a[0]];
            [r addObject:ZWRow(a[0],a[1],remote?L(@"Отключено правилами обновления",@"Disabled by patch policy"):a[2],remote?@"info":@"switch",!remote&&![DisabledGroups() containsObject:a[0]])];
        }
    }else if(page==1){
        [r addObject:ZWRow(@"host",L(@"Текущий сайт",@"Current site"),self.host.length?self.host:L(@"Нет веб-страницы",@"No web page"),@"info",NO)];
        if(self.host.length){
            BOOL expanded=objc_getAssociatedObject(self.webView,&ZWFullscreenKey)!=nil;
            [r addObject:ZWRow(@"fullscreen",expanded?L(@"Выйти из полноэкранного режима",@"Exit fullscreen"):L(@"На весь экран",@"Fullscreen"),expanded?L(@"Вернуться к обычному браузеру",@"Return to normal browser"):L(@"Текущая страница без панелей браузера",@"Current page without browser bars"),@"action",NO)];
            if(ZWGoogleApp()&&ZWAutoEligible(self.webView.URL))
                [r addObject:ZWRow(@"autoFullscreen",L(@"Авто на весь экран",@"Auto fullscreen"),L(@"Только текущий сайт в Google",@"This exact host in Google only"),@"switch",[ZWAutoHosts() containsObject:self.host])];
            [r addObject:ZWRow(@"homeScreen",ZWGoogleApp()?L(@"Создать ярлык",@"Create shortcut"):L(@"На экран «Домой»",@"Add to Home Screen"),ZWGoogleApp()?L(@"Автофуллскрин и переход в Команды",@"Auto fullscreen and open Shortcuts"):L(@"Ярлык сайта через Safari",@"Website shortcut through Safari"),@"action",NO)];
            [r addObject:ZWRow(@"site",L(@"Исправления сайта",@"Site compatibility"),L(@"Только текущий домен",@"Current exact host only"),@"switch",![Blocked() containsObject:self.host])];
            BOOL remote=[ActivePolicy()[@"disabledProfiles"] containsObject:self.host];
            [r addObject:ZWRow(@"profile",L(@"Профиль сайта",@"Site profile"),remote?L(@"Отключено правилами обновления",@"Disabled by patch policy"):L(@"Общие исправления не затрагиваются",@"Universal fixes remain unchanged"),remote?@"info":@"switch",!remote&&![DisabledProfiles() containsObject:self.host])];
            if(ModeHostAllowed(self.host)){
                NSString *mode=SiteMode(self.host);
                NSString *name=[mode isEqualToString:@"desktop"]?L(@"Настольная",@"Desktop"):[mode isEqualToString:@"mobile"]?L(@"Мобильная",@"Mobile"):L(@"Как в приложении",@"App default");
                BOOL supported=[self.webView.navigationDelegate respondsToSelector:@selector(webView:decidePolicyForNavigationAction:preferences:decisionHandler:)];
                if(!supported)name=L(@"Не поддерживается приложением",@"Not supported by host app");
                [r addObject:ZWRow(@"contentMode",L(@"Версия сайта",@"Website mode"),name,supported?@"action":@"info",NO)];
            }
            [r addObject:ZWRow(@"resetSite",L(@"Сбросить текущий сайт",@"Reset current site"),@"",@"action",NO)];
        }
        [r addObject:ZWRow(@"excluded",L(@"Исключённые сайты",@"Excluded sites"),[NSString stringWithFormat:@"%lu",(unsigned long)Blocked().count],@"action",NO)];
    }else if(page==2){
        [r addObject:ZWRow(@"httpStatus",L(@"HTTP-ответ",@"HTTP response"),L(@"Последний доступный ответ главной страницы",@"Last observed main-page response"),@"action",NO)];
        [r addObject:ZWRow(@"streams",L(@"Проверка потоков ChatGPT",@"ChatGPT stream test"),L(@"Локальная проверка без сетевых запросов",@"Local test without network requests"),@"action",NO)];
        [r addObject:ZWRow(@"injection",L(@"Проверка внедрения",@"Injection check"),L(@"Проверка исполнения скрипта в странице",@"Check script execution in the page"),@"action",NO)];
        [r addObject:ZWRow(@"test",L(@"Проверка возможностей",@"Capability test"),L(@"Доступные функции текущей страницы",@"Available features on this page"),@"action",NO)];
        [r addObject:ZWRow(@"report",L(@"Применённые исправления",@"Applied patches"),L(@"Локальный отчёт текущей страницы",@"Local report for the current page"),@"action",NO)];
        [r addObject:ZWRow(@"log",L(@"Журнал в консоли",@"Console diagnostics"),L(@"Названия исправлений и счётчики ошибок",@"Patch names and error counts"),@"switch",[Defaults() boolForKey:DiagnosticsKey])];
        [r addObject:ZWRow(@"recoveryStatus",L(@"Состояние защиты",@"Recovery status"),RecoveryActive()?L(@"Активна",@"Active"):L(@"Обычный режим",@"Normal mode"),@"info",NO)];
        [r addObject:ZWRow(@"device",L(@"Устройство",@"Device"),[NSString stringWithFormat:@"%@ · iOS %@",UIDevice.currentDevice.model,UIDevice.currentDevice.systemVersion],@"info",NO)];
    }else{
        [r addObject:ZWRow(@"version",L(@"Версия",@"Version"),[NSString stringWithFormat:@"%@ · Beta",ZWVersion],@"info",NO)];
        if(AvailableCore())[r addObject:ZWRow(@"newCore",L(@"Доступна новая версия",@"New version announced"),AvailableCore(),@"info",NO)];
        [r addObject:ZWRow(@"app",L(@"Приложение",@"Application"),NSBundle.mainBundle.bundleIdentifier ?: @"—",@"info",NO)];
        NSString *lang=[Defaults() stringForKey:LanguageKey] ?: @"auto";
        [r addObject:ZWRow(@"language",L(@"Язык",@"Language"),[lang isEqualToString:@"ru"]?@"Русский":[lang isEqualToString:@"en"]?@"English":L(@"Автоматически",@"Automatic"),@"action",NO)];
        [r addObject:ZWRow(@"policy",L(@"Версия патчей",@"Patch policy"),[NSString stringWithFormat:@"%@",ActivePolicy()[@"revision"]],@"info",NO)];
        [r addObject:ZWRow(@"autoUpdates",L(@"Автообновление",@"Auto-update"),L(@"Проверка GitHub раз в сутки при использовании",@"Daily GitHub check while using the app"),@"switch",[Defaults() boolForKey:AutoUpdatesKey])];
        [r addObject:ZWRow(@"checkUpdates",L(@"Проверить обновления",@"Check for updates"),L(@"Только правила встроенных исправлений",@"Built-in patch rules only"),@"action",NO)];
        if([ActivePolicy()[@"revision"] integerValue]>0)[r addObject:ZWRow(@"bundledPolicy",L(@"Встроенные правила",@"Built-in rules"),L(@"Вернуть исходные правила",@"Restore bundled rules"),@"action",NO)];
        if(HasRollback())[r addObject:ZWRow(@"rollback",L(@"Откатить патчи",@"Roll back patches"),L(@"Предыдущий локальный набор правил",@"Previous local policy"),@"action",NO)];
        [r addObject:ZWRow(@"reset",L(@"Сбросить все настройки",@"Reset all settings"),@"",@"action",NO)];
    }
    self.rows=r;
    self.footer.text=self.changed?L(@"Изменения сохранены. Перезапустите приложение, чтобы применить исправления.",@"Changes saved. Restart the app to apply fixes."):L(@"Настройки сохраняются отдельно для каждого приложения.",@"Settings are saved separately for each app.");
    [self.table reloadData];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {return self.rows.count;}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *r=self.rows[indexPath.row];
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor=[UIColor colorWithWhite:0.095 alpha:1];
    cell.textLabel.text=r[@"title"];cell.textLabel.textColor=UIColor.whiteColor;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;cell.textLabel.numberOfLines=0;
    cell.detailTextLabel.text=r[@"detail"];cell.detailTextLabel.textColor=[UIColor colorWithWhite:0.65 alpha:1];
    cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    cell.detailTextLabel.adjustsFontForContentSizeCategory=YES;cell.detailTextLabel.numberOfLines=0;
    NSString *kind=r[@"kind"];
    cell.selectionStyle=[kind isEqualToString:@"action"]?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
    if([kind isEqualToString:@"switch"]){
        UISwitch *s=[UISwitch new];s.onTintColor=[UIColor colorWithWhite:0.65 alpha:1];
        s.on=[r[@"on"] boolValue];s.tag=indexPath.row;
        s.accessibilityLabel=r[@"title"];
        [s addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=s;
    }else if([kind isEqualToString:@"action"])cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)toggle:(UISwitch *)sender {
    if(sender.tag<0||sender.tag>=self.rows.count)return;
    NSString *key=self.rows[sender.tag][@"id"];
    if([key isEqualToString:@"enabled"]){if(sender.on&&RecoveryActive())ClearRecovery();[Defaults() setBool:sender.on forKey:EnabledKey];if(!sender.on)PolicyEpoch++;}
    else if([key isEqualToString:@"autoUpdates"]){
        [Defaults() setBool:sender.on forKey:AutoUpdatesKey];if(!sender.on)PolicyEpoch++;
        __weak typeof(self) weakSelf=self;
        if(sender.on)CheckPolicy(NO,^(NSString *status){if([status isEqualToString:@"updated"]){weakSelf.changed=YES;[weakSelf refresh];}});
    }
    else if([key isEqualToString:@"autoFullscreen"]){
        SetMember(ZWAutoFullscreenKey,self.host,sender.on);
        if(sender.on)objc_setAssociatedObject(self.webView,&ZWAutoSeenKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    else if([key isEqualToString:@"chatStreams"])[Defaults() setBool:sender.on forKey:ChatStreamsKey];
    else if([key isEqualToString:@"log"])[Defaults() setBool:sender.on forKey:DiagnosticsKey];
    else if([key isEqualToString:@"site"])SetMember(BlockedKey,self.host,!sender.on);
    else if([key isEqualToString:@"profile"])SetMember(DisabledProfilesKey,self.host,!sender.on);
    else if([@[@"javascript",@"webapi",@"css",@"profiles"] containsObject:key])SetMember(DisabledGroupsKey,key,!sender.on);
    else return;
    self.changed=YES;[self refresh];
}
- (void)showMessage:(NSString *)title message:(NSString *)message {
    if(!self.view.window||self.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Закрыть",@"Close") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)report {
    WKWebView *view=self.webView;
    if(!view){[self showMessage:L(@"Отчёт",@"Report") message:L(@"Страница недоступна.",@"Page unavailable.")];return;}
    // The page can forge its own values. Treat results as untrusted display-only data.
    NSString *js=@"(function(){try{var f=window.__ZrazeWebFixLocalReportV1;if(typeof f!=='function')return null;var r=f();if(!r||r.version!==1)return null;return {version:1,profile:typeof r.profile==='string'?r.profile.slice(0,32):'',patches:Array.isArray(r.patches)?r.patches.slice(0,128).filter(function(x){return typeof x==='string';}).map(function(x){return x.slice(0,80);}):[],errors:{script:Number(r.errors&&r.errors.script)||0,resource:Number(r.errors&&r.errors.resource)||0,rejection:Number(r.errors&&r.errors.rejection)||0}};}catch(e){return null;}})()";
    __weak typeof(self) weakSelf=self;
    [view evaluateJavaScript:js completionHandler:^(id result,NSError *error){
        if(error||![result isKindOfClass:NSDictionary.class]){
            [weakSelf showMessage:L(@"Отчёт",@"Report") message:L(@"Отчёт недоступен. Включите диагностику и перезапустите приложение.",@"No report available. Enable diagnostics and restart the app.")];return;
        }
        NSDictionary *r=result;
        NSMutableArray<NSString *> *patches=[NSMutableArray array];
        NSArray *raw=[r[@"patches"] isKindOfClass:NSArray.class]?r[@"patches"]:@[];
        NSCharacterSet *invalid=[[NSCharacterSet characterSetWithCharactersInString:@"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-"] invertedSet];
        for(id item in raw){
            if(patches.count>=128)break;
            if([item isKindOfClass:NSString.class]&&[item length]<=80&&[item length]>0&&[item rangeOfCharacterFromSet:invalid].location==NSNotFound)[patches addObject:item];
        }
        NSString *profile=[r[@"profile"] isKindOfClass:NSString.class]?r[@"profile"]:@"";
        if(![@[@"Google",@"GitHub",@"ChatGPT",@"YouTube",@"Discord",@"Reddit"] containsObject:profile])profile=@"—";
        NSDictionary *errors=[r[@"errors"] isKindOfClass:NSDictionary.class]?r[@"errors"]:@{};
        NSMutableArray *counts=[NSMutableArray array];
        for(NSString *k in @[@"script",@"resource",@"rejection"]){
            id value=errors[k];
            NSInteger n=[value isKindOfClass:NSNumber.class]?MAX(0,MIN(9999,[value integerValue])):0;
            [counts addObject:@(n)];
        }
        NSString *message=[NSString stringWithFormat:@"%@: %@\n%@: %lu\n%@: %@\n%@: %@\n%@: %@\n\n%@\n\n%@",
            L(@"Профиль",@"Profile"),profile,L(@"Исправления",@"Patches"),(unsigned long)patches.count,
            L(@"Ошибки скриптов",@"Script errors"),counts[0],L(@"Ошибки ресурсов",@"Resource errors"),counts[1],
            L(@"Необработанные Promise",@"Unhandled promises"),counts[2],
            patches.count?[patches componentsJoinedByString:@"\n"]:L(@"Нет применённых исправлений",@"No applied patches"),
            L(@"Данные страницы, не доказательство неисправности твика.",@"Page-reported data; not proof of a tweak fault.")];
        [weakSelf showMessage:L(@"Локальная диагностика",@"Local diagnostics") message:message];
    }];
}
- (void)httpStatus {
    WKWebView *view=self.webView;
    NSNumber *nativeStatus=objc_getAssociatedObject(view,&ResponseStatusKey);
    if(!view){[self showMessage:L(@"HTTP-ответ",@"HTTP response") message:L(@"Страница недоступна.",@"Page unavailable.")];return;}
    __weak typeof(self) weakSelf=self;
    NSString *js=@"(function(){try{var p=performance.getEntriesByType('navigation')[0];return p&&typeof p.responseStatus==='number'?p.responseStatus:0;}catch(e){return 0;}})()";
    [view evaluateJavaScript:js completionHandler:^(id result,NSError *error){
        NSInteger status=(!error&&[result isKindOfClass:NSNumber.class])?[result integerValue]:0;
        BOOL fromPage=status>=100&&status<=599;
        if(!fromPage)status=nativeStatus.integerValue;
        NSString *message;
        if(status>=100&&status<=599){
            NSString *detail=status>=500?L(@"Сервер вернул ошибку. Полифиллы не могут исправить HTTP 5xx.",@"Server returned an error. Polyfills cannot fix HTTP 5xx."):L(@"Код ответа не подтверждает совместимость JavaScript.",@"Response status does not establish JavaScript compatibility.");
            message=[NSString stringWithFormat:@"HTTP %ld\n%@\n%@",(long)status,fromPage?L(@"Текущая навигация",@"Current navigation"):L(@"Последний наблюдавшийся ответ; может относиться к предыдущей навигации.",@"Last observed response; may belong to a prior navigation."),detail];
        }else message=L(@"Код ответа недоступен в этом приложении. Нельзя определить HTTP-ошибку по внешнему виду страницы.",@"Response status is unavailable in this app. Page appearance alone cannot establish an HTTP error.");
        [weakSelf showMessage:L(@"HTTP-ответ",@"HTTP response") message:message];
    }];
}
- (void)streamCheck {
    WKWebView *view=self.webView;
    if(!view){[self showMessage:L(@"Потоки",@"Streams") message:L(@"Страница недоступна.",@"Page unavailable.")];return;}
    NSString *js=@"var checks=[];function add(n,v){checks.push((v?'✓ ':'— ')+n);}add('ReadableStream',typeof ReadableStream==='function');add('TransformStream',typeof TransformStream==='function');add('TextEncoderStream',typeof TextEncoderStream==='function');add('TextDecoderStream',typeof TextDecoderStream==='function');add('Stream iterator',typeof ReadableStream==='function'&&typeof ReadableStream.prototype[Symbol.asyncIterator]==='function');try{var s=new ReadableStream({start:function(c){c.enqueue(new Uint8Array([0x41,0xF0,0x9F]));c.enqueue(new Uint8Array([0x98,0x80]));c.close();}});var r=s.pipeThrough(new TextDecoderStream()).getReader(),out='';while(true){var p=await r.read();if(p.done)break;out+=p.value;}add('UTF-8 stream',out==='A\\uD83D\\uDE00');}catch(e){add('UTF-8 stream',false);}return checks.join('\\n');";
    __weak typeof(self) weakSelf=self;
    [view callAsyncJavaScript:js arguments:@{} inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id result,NSError *error){
        NSString *message=(!error&&[result isKindOfClass:NSString.class])?result:L(@"Локальная проверка не выполнена.",@"Local test did not complete.");
        [weakSelf showMessage:L(@"Потоки",@"Streams") message:message];
    }];
}
- (void)injectionCheck {
    WKWebView *view=self.webView;
    if(!view){[self showMessage:L(@"Внедрение",@"Injection") message:L(@"Страница недоступна.",@"Page unavailable.")];return;}
    __weak typeof(self) weakSelf=self;
    NSString *js=@"(function(){try{var f=window.__ZrazeWebFixStateV2;if(typeof f!=='function')return 'missing';var s=f();return s&&s.complete?'complete':'partial';}catch(e){return 'missing';}})()";
    [view evaluateJavaScript:js completionHandler:^(id result,NSError *error){
        NSString *message;
        if(!Enabled())message=L(@"Исправления отключены.",@"Compatibility is disabled.");
        else if(!error&&[result isEqual:@"complete"])message=L(@"Скрипт выполнился в текущей странице. Это не гарантирует работу сайта.",@"Script executed in this page. This does not guarantee website compatibility.");
        else if(!error&&[result isEqual:@"partial"])message=L(@"Скрипт запустился, но не завершился.",@"Script started but did not complete.");
        else message=L(@"Выполнение не подтверждено. Перезагрузите страницу. Некоторые страницы не поддерживаются.",@"Execution not confirmed. Reload the page. Some pages are unsupported.");
        [weakSelf showMessage:L(@"Внедрение",@"Injection") message:message];
    }];
}
- (void)test {
    WKWebView *view=self.webView;
    if(!view){[self showMessage:L(@"Диагностика",@"Diagnostics") message:L(@"Страница недоступна.",@"Page unavailable.")];return;}
    NSString *js=@"(function(){var t={'Object.hasOwn':typeof Object.hasOwn==='function','Array.at':typeof Array.prototype.at==='function','Array.findLast':typeof Array.prototype.findLast==='function','Array.toSorted':typeof Array.prototype.toSorted==='function','Promise.withResolvers':typeof Promise.withResolvers==='function','URL.canParse':typeof URL.canParse==='function','Object.groupBy':typeof Object.groupBy==='function','requestIdleCallback':typeof window.requestIdleCallback==='function','CSS :has':typeof CSS!=='undefined'&&CSS.supports('selector(:has(*))'),'CSS container queries':typeof CSS!=='undefined'&&CSS.supports('container-type:inline-size'),'CSS subgrid':typeof CSS!=='undefined'&&CSS.supports('grid-template-columns:subgrid')};return Object.keys(t).map(function(k){return (t[k]?'✓ ':'— ')+k;}).join('\\n');})()";
    __weak typeof(self) weakSelf=self;
    [view evaluateJavaScript:js completionHandler:^(id result,NSError *error){
        NSString *report=([result isKindOfClass:NSString.class]&&!error)?result:L(@"Не удалось проверить эту страницу.",@"This page could not be tested.");
        [weakSelf showMessage:L(@"Диагностика",@"Diagnostics") message:report];
    }];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *key=self.rows[indexPath.row][@"id"];
    if([key isEqualToString:@"fullscreen"]){[self toggleFullscreen];return;}
    if([key isEqualToString:@"homeScreen"]){[self homeScreenHelp];return;}
    if([key isEqualToString:@"httpStatus"]){[self httpStatus];return;}
    if([key isEqualToString:@"streams"]){[self streamCheck];return;}
    if([key isEqualToString:@"injection"]){[self injectionCheck];return;}
    if([key isEqualToString:@"test"]){[self test];return;}
    if([key isEqualToString:@"recover"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Восстановить исправления?",@"Restore compatibility?") message:L(@"Защита сработала после повторных незавершённых установок. Это не обязательно означает сбой твика. Перезапустите приложение после восстановления.",@"Recovery was triggered after repeated interrupted installations. This does not necessarily mean the tweak caused a crash. Restart the app after restoring.") preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Восстановить",@"Restore") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){ClearRecovery();[Defaults() setBool:YES forKey:EnabledKey];self.changed=YES;[self refresh];}]];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    if([key isEqualToString:@"report"]){[self report];return;}
    if([key isEqualToString:@"checkUpdates"]){
        __weak typeof(self) weakSelf=self;
        CheckPolicy(YES,^(NSString *status){
            ZWSettings *strongSelf=weakSelf;
            if(!strongSelf)return;
            NSString *message;
            if([status isEqualToString:@"updated"]){strongSelf.changed=YES;message=L(@"Новые правила сохранены. Перезапустите приложение.",@"New policy saved. Restart the app.");}
            else if([status isEqualToString:@"current"])message=L(@"Новых правил нет. Откат не будет автоматически отменён.",@"No newer policy. Rollback will not be automatically undone.");
            else if([status isEqualToString:@"invalid"])message=L(@"Некорректный формат правил. Текущие настройки сохранены.",@"Invalid policy format. Current settings preserved.");
            else if([status isEqualToString:@"busy"])message=L(@"Проверка уже выполняется.",@"A check is already running.");
            else message=L(@"Не удалось получить правила. Текущие настройки сохранены.",@"Could not retrieve policy. Current settings preserved.");
            NSString *newCore=AvailableCore();
            if(newCore)message=[message stringByAppendingFormat:@"\n\n%@: %@. %@",L(@"Объявлена версия",@"Version announced"),newCore,L(@"Нужна новая библиотека dylib.",@"A new dylib is required.")];
            [strongSelf refresh];[strongSelf showMessage:L(@"Обновления",@"Updates") message:message];
        });return;
    }
    if([key isEqualToString:@"bundledPolicy"]){ResetPolicy();self.changed=YES;[self refresh];return;}
    if([key isEqualToString:@"rollback"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Откатить патчи?",@"Roll back patches?") message:L(@"Будет восстановлен предыдущий набор правил.",@"Restore the previous policy.") preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Откатить",@"Roll back") style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x){if(RollbackPolicy()){self.changed=YES;[self refresh];}}]];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    if([key isEqualToString:@"contentMode"]){
        if(![self.webView.navigationDelegate respondsToSelector:@selector(webView:decidePolicyForNavigationAction:preferences:decisionHandler:)])return;
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Версия сайта",@"Website mode") message:L(@"Режим WebKit для обычных страниц текущего домена. Работает только в приложениях с совместимым обработчиком навигации. Версия iOS не подменяется.",@"WebKit content mode for ordinary pages on this host. Requires a compatible app navigation delegate. Does not spoof the iOS version.") preferredStyle:UIAlertControllerStyleAlert];
        for(NSArray *pair in @[@[@"auto",L(@"Как в приложении",@"App default")],@[@"desktop",L(@"Настольная",@"Desktop")],@[@"mobile",L(@"Мобильная",@"Mobile")]]){
            [a addAction:[UIAlertAction actionWithTitle:pair[1] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
                SetSiteMode(self.host,pair[0]);InstallModeHook(self.webView.navigationDelegate);
                self.changed=YES;[self refresh];
            }]];
        }
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    if([key isEqualToString:@"resetSite"]){
        SetMember(BlockedKey,self.host,NO);SetMember(DisabledProfilesKey,self.host,NO);SetMember(ZWAutoFullscreenKey,self.host,NO);SetSiteMode(self.host,@"auto");
        self.changed=YES;[self refresh];return;
    }
    if([key isEqualToString:@"excluded"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Исключённые сайты",@"Excluded sites") message:Blocked().count?[Blocked() componentsJoinedByString:@"\n"]:L(@"Список пуст",@"List is empty") preferredStyle:UIAlertControllerStyleAlert];
        if(Blocked().count)[a addAction:[UIAlertAction actionWithTitle:L(@"Очистить список",@"Clear list") style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x){[Defaults() removeObjectForKey:BlockedKey];self.changed=YES;[self refresh];}]];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Закрыть",@"Close") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    if([key isEqualToString:@"language"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Язык",@"Language") message:nil preferredStyle:UIAlertControllerStyleAlert];
        for(NSArray *pair in @[@[@"auto",L(@"Автоматически",@"Automatic")],@[@"ru",@"Русский"],@[@"en",@"English"]]){
            [a addAction:[UIAlertAction actionWithTitle:pair[1] style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
                [Defaults() setObject:pair[0] forKey:LanguageKey];
                NSArray *titles=@[L(@"Общие",@"General"),L(@"Сайты",@"Sites"),L(@"Тесты",@"Tests"),L(@"Инфо",@"About")];
                for(NSUInteger i=0;i<titles.count;i++)[self.segments setTitle:titles[i] forSegmentAtIndex:i];
                self.navigationItem.rightBarButtonItem.title=L(@"Готово",@"Done");[self refresh];
            }]];
        }
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];return;
    }
    if([key isEqualToString:@"reset"]){
        UIAlertController *a=[UIAlertController alertControllerWithTitle:L(@"Сбросить настройки?",@"Reset settings?") message:L(@"Все исключения и переключатели будут сброшены.",@"All exclusions and switches will be reset.") preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Сбросить",@"Reset") style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *x){
            for(NSString *k in @[EnabledKey,BlockedKey,DiagnosticsKey,LanguageKey,DisabledProfilesKey,DisabledGroupsKey,SiteModesKey,AutoUpdatesKey,LastCheckKey,ChatStreamsKey,ZWAutoFullscreenKey])[Defaults() removeObjectForKey:k];
            ResetPolicy();ClearRecovery();
            self.changed=YES;
            NSArray *titles=@[L(@"Общие",@"General"),L(@"Сайты",@"Sites"),L(@"Тесты",@"Tests"),L(@"Инфо",@"About")];
            for(NSUInteger i=0;i<titles.count;i++)[self.segments setTitle:titles[i] forSegmentAtIndex:i];
            self.navigationItem.rightBarButtonItem.title=L(@"Готово",@"Done");[self refresh];
        }]];
        [a addAction:[UIAlertAction actionWithTitle:L(@"Отмена",@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }
}
@end
@interface ZWMenu : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)open:(UITapGestureRecognizer *)gesture;
@end
@implementation ZWMenu
+ (instancetype)shared {
    static ZWMenu *m;static dispatch_once_t once;
    dispatch_once(&once,^{m=[ZWMenu new];});return m;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {return YES;}
- (void)open:(UITapGestureRecognizer *)gesture {
    if(gesture.state!=UIGestureRecognizerStateRecognized||![gesture.view isKindOfClass:WKWebView.class])return;
    WKWebView *view=(WKWebView *)gesture.view;
    UIViewController *p=Presenter(view);
    if(!p||!p.view.window||[p isKindOfClass:UIAlertController.class]||[p isKindOfClass:ZWSettings.class])return;
    ZWSettings *settings=[ZWSettings new];settings.webView=view;settings.host=view.URL.host.lowercaseString ?: @"";
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:settings];
    nav.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    nav.view.tintColor=UIColor.whiteColor;
    UINavigationBarAppearance *appearance=[UINavigationBarAppearance new];
    [appearance configureWithOpaqueBackground];appearance.backgroundColor=UIColor.blackColor;
    appearance.titleTextAttributes=@{NSForegroundColorAttributeName:UIColor.whiteColor};
    nav.navigationBar.standardAppearance=appearance;nav.navigationBar.scrollEdgeAppearance=appearance;
    nav.modalPresentationStyle=UIModalPresentationFormSheet;
    [p presentViewController:nav animated:YES completion:nil];
}
@end
static void InstallScript(WKUserContentController *controller) {
    if(!controller||!NSThread.isMainThread||!Enabled())return;
    WKUserScript *existing=objc_getAssociatedObject(controller,&ScriptKey);
    if(existing){
        for(WKUserScript *registered in controller.userScripts){
            if(registered==existing||[registered.source isEqualToString:existing.source])return;
        }
    }
    if(!BeginInstallation())return;
    BOOL success=NO;
    @try {
        NSString *source=ScriptSource();
        if(source){
            WKUserScript *script=[[WKUserScript alloc] initWithSource:source injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES inContentWorld:WKContentWorld.pageWorld];
            [controller addUserScript:script];
            objc_setAssociatedObject(controller,&ScriptKey,script,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            success=YES;
        }
    } @catch (__unused NSException *exception) {
    } @finally {
        EndInstallation(success);
    }
}
static void Setup(WKWebView *view) {
    if (!view) return;
    if(!NSThread.isMainThread){
        __weak WKWebView *weakView=view;
        dispatch_async(dispatch_get_main_queue(),^{Setup(weakView);});return;
    }
    if(objc_getAssociatedObject(view,&SetupBusyKey))return;
    objc_setAssociatedObject(view,&SetupBusyKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    @try {
    PrepareRecovery();
    ZWRegisterAutoView(view);
    // Keep recovery settings accessible even when all web patches are disabled.
    if (!objc_getAssociatedObject(view,&GestureKey)) {
        UITapGestureRecognizer *g=[[UITapGestureRecognizer alloc] initWithTarget:ZWMenu.shared action:@selector(open:)];
        g.numberOfTouchesRequired=3;g.numberOfTapsRequired=3;
        g.cancelsTouchesInView=NO;g.delaysTouchesBegan=NO;g.delaysTouchesEnded=NO;
        g.delegate=ZWMenu.shared;
        [view addGestureRecognizer:g];
        objc_setAssociatedObject(view,&GestureKey,g,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if(!Enabled())return;
    CheckPolicy(NO,nil);
    InstallScript(view.configuration.userContentController);
    if(Enabled()){InstallModeHook(view.navigationDelegate);InstallResponseHook(view.navigationDelegate);}
    } @finally {
        objc_setAssociatedObject(view,&SetupBusyKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
@interface WKWebView (ZWCompat)
- (instancetype)zw_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration __attribute__((objc_method_family(init)));
- (instancetype)zw_initWithCoder:(NSCoder *)coder __attribute__((objc_method_family(init)));
- (void)zw_setNavigationDelegate:(id<WKNavigationDelegate>)delegate;
- (void)zw_didMoveToWindow;
- (WKNavigation *)zw_loadRequest:(NSURLRequest *)request;
@end
@implementation WKWebView (ZWCompat)
- (WKNavigation *)zw_loadRequest:(NSURLRequest *)request {
    objc_setAssociatedObject(self,&ResponseStatusKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(NSThread.isMainThread&&Enabled())InstallScript(self.configuration.userContentController);
    return [self zw_loadRequest:request];
}
- (void)zw_didMoveToWindow {
    [self zw_didMoveToWindow];
    if(self.window&&!objc_getAssociatedObject(self,&GestureKey))Setup(self);
}
- (void)zw_setNavigationDelegate:(id<WKNavigationDelegate>)delegate {
    if(NSThread.isMainThread&&objc_getAssociatedObject(self,&GestureKey)&&Enabled()){InstallModeHook(delegate);InstallResponseHook(delegate);}
    [self zw_setNavigationDelegate:delegate];
}
- (instancetype)zw_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration {
    if(NSThread.isMainThread){PrepareRecovery();InstallScript(configuration.userContentController);}
    self=[self zw_initWithFrame:frame configuration:configuration]; if(self)Setup(self);return self;
}
- (instancetype)zw_initWithCoder:(NSCoder *)coder {
    self=[self zw_initWithCoder:coder];if(self)Setup(self);return self;
}
@end
static void Swap(SEL original,SEL replacement) {
    Class cls=WKWebView.class;
    Method a=class_getInstanceMethod(cls,original),b=class_getInstanceMethod(cls,replacement);
    if(!a||!b)return;
    if(class_addMethod(cls,original,method_getImplementation(b),method_getTypeEncoding(b)))
        class_replaceMethod(cls,replacement,method_getImplementation(a),method_getTypeEncoding(a));
    else method_exchangeImplementations(a,b);
}
__attribute__((constructor)) static void ZWStart(void) {
    @autoreleasepool {
        if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion<15) return;
        if(![NSBundle.mainBundle.bundlePath.pathExtension isEqualToString:@"app"])return;
        Swap(@selector(initWithFrame:configuration:),@selector(zw_initWithFrame:configuration:));
        Swap(@selector(initWithCoder:),@selector(zw_initWithCoder:));
        Swap(@selector(setNavigationDelegate:),@selector(zw_setNavigationDelegate:));
        Swap(@selector(didMoveToWindow),@selector(zw_didMoveToWindow));
        Swap(@selector(loadRequest:),@selector(zw_loadRequest:));
    }
}
