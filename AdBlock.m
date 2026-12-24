#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// ---------- 1) حجب طلبات الإعلانات ----------
static BOOL ABIsAdHost(NSString *host) {
    if (!host) return NO;
    host = host.lowercaseString;
    NSArray<NSString *> *domains = @[
        @"doubleclick.net", @"googlesyndication.com", @"googleadservices.com",
        @"applovin.com", @"applvn.com", @"unityads.unity3d.com",
        @"vungle.com", @"adcolony.com", @"supersonicads.com",
        @"inmobi.com", @"mopub.com", @"chartboost.com"
    ];
    for (NSString *d in domains) {
        if ([host isEqualToString:d] || [host hasSuffix:[@"." stringByAppendingString:d]])
            return YES;
    }
    return NO;
}

@interface ABBlocker : NSURLProtocol
@end

@implementation ABBlocker
+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return ABIsAdHost(request.URL.host);
}
+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}
- (void)startLoading {
    NSError *error = [NSError errorWithDomain:NSURLErrorDomain
                                         code:NSURLErrorCannotConnectToHost
                                     userInfo:nil];
    [self.client URLProtocol:self didFailWithError:error];
}
- (void)stopLoading {}
@end

static void ABAddBlocker(NSURLSessionConfiguration *config) {
    NSMutableArray *classes = [NSMutableArray arrayWithObject:[ABBlocker class]];
    if (config.protocolClasses) [classes addObjectsFromArray:config.protocolClasses];
    config.protocolClasses = classes;
}

@implementation NSURLSessionConfiguration (AdBlock)
+ (NSURLSessionConfiguration *)ab_defaultConfig {
    NSURLSessionConfiguration *c = [self ab_defaultConfig]; // الأصلية بعد التبديل
    ABAddBlocker(c);
    return c;
}
+ (NSURLSessionConfiguration *)ab_ephemeralConfig {
    NSURLSessionConfiguration *c = [self ab_ephemeralConfig];
    ABAddBlocker(c);
    return c;
}
@end

// ---------- 2) إخفاء واجهات الإعلانات ----------
@implementation UIView (AdBlock)
- (void)ab_didMoveToWindow {
    [self ab_didMoveToWindow];
    for (NSString *name in @[@"GADBannerView", @"GADNativeAdView", @"MAAdView",
                             @"FBAdView", @"ISBannerView", @"UADSBannerView"]) {
        Class cls = NSClassFromString(name);
        if (cls && [self isKindOfClass:cls]) {
            self.hidden = YES;
            self.alpha = 0;
            self.userInteractionEnabled = NO;
            break;
        }
    }
}
@end

// ---------- 3) رسالة ترحيبية ----------
static UIViewController *ABTopVC(void) {
    UIWindow *win = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]] &&
            s.activationState == UISceneActivationStateForegroundActive) {
            for (UIWindow *w in ((UIWindowScene *)s).windows) {
                if (w.isKeyWindow) { win = w; break; }
            }
        }
        if (win) break;
    }
    UIViewController *vc = win.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

static void ABShowWelcome(void) {
    UIViewController *vc = ABTopVC();
    if (!vc) return;
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"🛡️ مانع الإعلانات"
                                            message:@"تم تفعيل مانع الإعلانات ✅\n\n"
                                                    @"━━━━━━━━━━━━\n"
                                                    @"tele:QQ_2_Q"
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"تم"
                                              style:UIAlertActionStyleDefault
                                            handler:nil]];
    [vc presentViewController:alert animated:YES completion:nil];
}

// ---------- التشغيل عند تحميل المكتبة ----------
__attribute__((constructor))
static void ABInit(void) {
    [NSURLProtocol registerClass:[ABBlocker class]];

    Class config = [NSURLSessionConfiguration class];
    method_exchangeImplementations(
        class_getClassMethod(config, @selector(defaultSessionConfiguration)),
        class_getClassMethod(config, @selector(ab_defaultConfig)));
    method_exchangeImplementations(
        class_getClassMethod(config, @selector(ephemeralSessionConfiguration)),
        class_getClassMethod(config, @selector(ab_ephemeralConfig)));

    method_exchangeImplementations(
        class_getInstanceMethod([UIView class], @selector(didMoveToWindow)),
        class_getInstanceMethod([UIView class], @selector(ab_didMoveToWindow)));

    __block id token = [[NSNotificationCenter defaultCenter]
        addObserverForName:UIApplicationDidBecomeActiveNotification
                    object:nil
                     queue:[NSOperationQueue mainQueue]
                usingBlock:^(NSNotification *n) {
        [[NSNotificationCenter defaultCenter] removeObserver:token];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ ABShowWelcome(); });
    }];
}
