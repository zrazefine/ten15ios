#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#import "ZWScript.h"

static NSString *const EnabledKey = @"org.zrazefine.webfix.enabled";
static NSString *const BlockedKey = @"org.zrazefine.webfix.blocked";
static NSString *const DiagnosticsKey = @"org.zrazefine.webfix.diagnostics";
static NSString *const DisabledProfilesKey = @"org.zrazefine.webfix.disabledProfiles";
static NSString *const LanguageKey = @"org.zrazefine.webfix.language";
static char GestureKey, ScriptKey;
static NSUserDefaults *Defaults(void) { return NSUserDefaults.standardUserDefaults; }
static BOOL Enabled(void) { return [Defaults() objectForKey:EnabledKey] == nil || [Defaults() boolForKey:EnabledKey]; }
static NSArray<NSString *> *Blocked(void) {
    id a = [Defaults() objectForKey:BlockedKey];
    return [a isKindOfClass:NSArray.class] ? a : @[];
}
static NSArray<NSString *> *DisabledProfiles(void) {
    id a=[Defaults() objectForKey:DisabledProfilesKey];
    return [a isKindOfClass:NSArray.class] ? a : @[];
}
static BOOL Russian(void) {
    NSString *lang = [Defaults() stringForKey:LanguageKey];
    if ([lang isEqualToString:@"ru"]) return YES;
    if ([lang isEqualToString:@"en"]) return NO;
    return [[NSLocale preferredLanguages].firstObject hasPrefix:@"ru"];
}
static NSString *L(NSString *ru, NSString *en) { return Russian() ? ru : en; }
static NSString *ScriptSource(void) {
    NSDictionary *config = @{@"enabled":@(Enabled()), @"blocked":Blocked(),
        @"diagnostics":@([Defaults() boolForKey:DiagnosticsKey]), @"disabledProfiles":DisabledProfiles()};
    NSData *json = [NSJSONSerialization dataWithJSONObject:config options:0 error:nil];
    NSString *settings = [[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding];
    NSString *script = [[NSString alloc] initWithBytes:zw_script_bytes length:zw_script_length encoding:NSUTF8StringEncoding];
    if (!settings || !script) return nil;
    return [NSString stringWithFormat:@"(function(){var ZW_CONFIG=%@;\n%@\n})();",settings,script];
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
static void Notice(WKWebView *view, NSString *title, NSString *message) {
    UIViewController *p = Presenter(view);
    if (!p || !p.view.window || [p isKindOfClass:UIAlertController.class]) return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    a.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    [a addAction:[UIAlertAction actionWithTitle:L(@"Закрыть",@"Close") style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
static void RestartNotice(WKWebView *view) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.45*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        Notice(view,@"ZrazeWebFix",L(@"Настройки сохранены. Полностью закройте и снова откройте приложение, чтобы применить изменения.",@"Settings saved. Fully quit and reopen the app to apply changes."));
    });
}
@interface ZWMenu : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)open:(UITapGestureRecognizer *)gesture;
@end
@implementation ZWMenu
+ (instancetype)shared {
    static ZWMenu *m; static dispatch_once_t once;
    dispatch_once(&once,^{m=[ZWMenu new];});return m;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {return YES;}
- (void)open:(UITapGestureRecognizer *)gesture {
    if (gesture.state != UIGestureRecognizerStateRecognized || ![gesture.view isKindOfClass:WKWebView.class]) return;
    WKWebView *view=(WKWebView *)gesture.view;
    UIViewController *p=Presenter(view);
    if (!p || !p.view.window || [p isKindOfClass:UIAlertController.class]) return;
    NSString *host=view.URL.host.lowercaseString;
    BOOL isBlocked=host.length && [Blocked() containsObject:host];
    NSString *message=[NSString stringWithFormat:@"%@ · iOS %@\n%@\n%@",NSBundle.mainBundle.bundleIdentifier ?: @"",UIDevice.currentDevice.systemVersion,
        Enabled()?L(@"Исправления включены",@"Compatibility enabled"):L(@"Исправления отключены",@"Compatibility disabled"),
        L(@"Изменения применяются после перезапуска приложения.",@"Changes apply after restarting the app.")];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"ZrazeWebFix 0.1" message:message preferredStyle:UIAlertControllerStyleAlert];
    a.overrideUserInterfaceStyle=UIUserInterfaceStyleDark;
    [a addAction:[UIAlertAction actionWithTitle:Enabled()?L(@"Отключить / безопасный режим",@"Disable / safe mode"):L(@"Включить исправления",@"Enable fixes") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        [Defaults() setBool:!Enabled() forKey:EnabledKey];RestartNotice(view);
    }]];
    if (host.length) {
        [a addAction:[UIAlertAction actionWithTitle:isBlocked?L(@"Разрешить текущий сайт",@"Enable this site"):L(@"Исключить текущий сайт",@"Exclude this site") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
            NSMutableArray *hosts=[Blocked() mutableCopy];
            if ([hosts containsObject:host]) [hosts removeObject:host]; else [hosts addObject:host];
            [Defaults() setObject:hosts forKey:BlockedKey];RestartNotice(view);
        }]];
    }
    if (host.length) {
        BOOL profileOff=[DisabledProfiles() containsObject:host];
        [a addAction:[UIAlertAction actionWithTitle:profileOff?L(@"Включить профиль сайта",@"Enable site profile"):L(@"Отключить профиль сайта",@"Disable site profile") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
            NSMutableArray *hosts=[DisabledProfiles() mutableCopy];
            if ([hosts containsObject:host]) [hosts removeObject:host]; else [hosts addObject:host];
            [Defaults() setObject:hosts forKey:DisabledProfilesKey];RestartNotice(view);
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:L(@"Проверка возможностей",@"Capability test") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        NSString *js=@"(function(){var t={'Object.hasOwn':typeof Object.hasOwn==='function','Array.at':typeof Array.prototype.at==='function','Array.findLast':typeof Array.prototype.findLast==='function','Array.toSorted':typeof Array.prototype.toSorted==='function','Promise.withResolvers':typeof Promise.withResolvers==='function','URL.canParse':typeof URL.canParse==='function','Object.groupBy':typeof Object.groupBy==='function','requestIdleCallback':typeof window.requestIdleCallback==='function','cancelIdleCallback':typeof window.cancelIdleCallback==='function','CSS :has':CSS.supports('selector(:has(*))'),'CSS container queries':CSS.supports('container-type:inline-size'),'CSS subgrid':CSS.supports('grid-template-columns:subgrid')};return Object.keys(t).map(function(k){return (t[k]?'✓ ':'— ')+k;}).join('\\n');})()";
        [view evaluateJavaScript:js completionHandler:^(id result,NSError *error){
            NSString *report=([result isKindOfClass:NSString.class] && !error)?result:L(@"Не удалось проверить эту страницу.",@"This page could not be tested.");
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(0.45*NSEC_PER_SEC)),dispatch_get_main_queue(),^{Notice(view,L(@"Диагностика",@"Diagnostics"),report);});
        }];
    }]];
    BOOL log=[Defaults() boolForKey:DiagnosticsKey];
    [a addAction:[UIAlertAction actionWithTitle:log?L(@"Выключить журнал JS",@"Disable JS log"):L(@"Включить журнал JS",@"Enable JS log") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        [Defaults() setBool:!log forKey:DiagnosticsKey];RestartNotice(view);
    }]];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Язык: русский / English / авто",@"Language: English / Русский / Auto") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        NSString *lang=[Defaults() stringForKey:LanguageKey];
        NSString *next=[lang isEqualToString:@"en"]?@"ru":[lang isEqualToString:@"ru"]?@"auto":@"en";
        [Defaults() setObject:next forKey:LanguageKey];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Сбросить настройки",@"Reset settings") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *x){
        for (NSString *key in @[EnabledKey,BlockedKey,DiagnosticsKey,LanguageKey,DisabledProfilesKey]) [Defaults() removeObjectForKey:key];
        RestartNotice(view);
    }]];
    [a addAction:[UIAlertAction actionWithTitle:L(@"Закрыть",@"Close") style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
@end
static void Setup(WKWebView *view) {
    if (!view) return;
    WKUserContentController *controller=view.configuration.userContentController;
    if (controller && !objc_getAssociatedObject(controller,&ScriptKey)) {
        NSString *source=ScriptSource();
        if (source) {
            WKUserScript *script=[[WKUserScript alloc] initWithSource:source injectionTime:WKUserScriptInjectionTimeAtDocumentStart forMainFrameOnly:YES];
            [controller addUserScript:script];
            objc_setAssociatedObject(controller,&ScriptKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    if (!objc_getAssociatedObject(view,&GestureKey)) {
        UITapGestureRecognizer *g=[[UITapGestureRecognizer alloc] initWithTarget:ZWMenu.shared action:@selector(open:)];
        g.numberOfTouchesRequired=3;g.numberOfTapsRequired=3;
        g.cancelsTouchesInView=NO;g.delaysTouchesBegan=NO;g.delaysTouchesEnded=NO;
        g.delegate=ZWMenu.shared;
        [view addGestureRecognizer:g];
        objc_setAssociatedObject(view,&GestureKey,g,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}
@interface WKWebView (ZWCompat)
- (instancetype)zw_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration __attribute__((objc_method_family(init)));
- (instancetype)zw_initWithCoder:(NSCoder *)coder __attribute__((objc_method_family(init)));
@end
@implementation WKWebView (ZWCompat)
- (instancetype)zw_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration {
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
        Swap(@selector(initWithFrame:configuration:),@selector(zw_initWithFrame:configuration:));
        Swap(@selector(initWithCoder:),@selector(zw_initWithCoder:));
    }
}
