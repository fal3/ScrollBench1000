#import <UIKit/UIKit.h>

@interface ObjCUIKitBenchVC : UIViewController
- (instancetype)initWithOutDir:(NSString *)outDir;
@end

@interface WKWebViewBenchVC : UIViewController
- (instancetype)initWithOutDir:(NSString *)outDir;
@end

@interface BloodIOSBenchVC : UIViewController
- (instancetype)initWithOutDir:(NSString *)outDir;
@end

@interface SwiftUIBenchVC : UIViewController
- (instancetype)initWithOutDir:(NSString *)outDir useLazyVStack:(BOOL)useLazyVStack;
@end

static UIViewController *makeBenchRootViewController(void) {
    NSArray<NSString *> *args = [NSProcessInfo processInfo].arguments;
    NSString *mode = @"objc_uikit";
    NSString *outDir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"scrollbench_ios"];

    for (NSUInteger i = 1; i < args.count; i++) {
        if ([args[i] isEqualToString:@"-mode"] && i + 1 < args.count) {
            mode = args[++i];
        } else if ([args[i] isEqualToString:@"-out"] && i + 1 < args.count) {
            outDir = args[++i];
        }
    }

    if ([mode isEqualToString:@"objc_uikit"]) {
        return [[ObjCUIKitBenchVC alloc] initWithOutDir:outDir];
    } else if ([mode isEqualToString:@"swiftui_list"]) {
        return [[SwiftUIBenchVC alloc] initWithOutDir:outDir useLazyVStack:NO];
    } else if ([mode isEqualToString:@"swiftui_lazyvstack"]) {
        return [[SwiftUIBenchVC alloc] initWithOutDir:outDir useLazyVStack:YES];
    } else if ([mode isEqualToString:@"blood_uikit"]) {
        return [[BloodIOSBenchVC alloc] initWithOutDir:outDir];
    } else if ([mode isEqualToString:@"wkwebview"]) {
        return [[WKWebViewBenchVC alloc] initWithOutDir:outDir];
    }
    return [[ObjCUIKitBenchVC alloc] initWithOutDir:outDir];
}

@interface BenchSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation BenchSceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    UIWindowScene *ws = (UIWindowScene *)scene;
    self.window = [[UIWindow alloc] initWithWindowScene:ws];
    self.window.rootViewController = makeBenchRootViewController();
    [self.window makeKeyAndVisible];
}

@end

@interface BenchAppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation BenchAppDelegate

- (UISceneConfiguration *)application:(UIApplication *)application
configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession
                              options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *cfg = [[UISceneConfiguration alloc] initWithName:@"Default"
                                                               sessionRole:connectingSceneSession.role];
    cfg.delegateClass = [BenchSceneDelegate class];
    return cfg;
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([BenchAppDelegate class]));
    }
}
