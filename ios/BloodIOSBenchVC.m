#import <UIKit/UIKit.h>
#import <QuartzCore/CAMetalLayer.h>
#import "IOSMetrics.h"
#import "../build/ios/BloodIOSApp.h"
#import "ui_abi.h"

static UiMetal *gActiveMetal = NULL;

float blood_ui_measure_text(uint64_t h, const uint8_t *p, uint64_t n, float pt, uint64_t weight,
                            const uint8_t *family, uint64_t len) {
    (void)h;
    return gActiveMetal ? ui_metal_measure_text(gActiveMetal, p, n, pt, (uint32_t)weight, family, len) : (float)n * pt * 0.55f;
}

uint64_t blood_ui_font_metrics(uint64_t h, float size_pt, uint64_t face, float *out, uint64_t out_cap) {
    (void)h;
    if (!gActiveMetal || !out || out_cap < 4u) return 0;
    float m[4] = {0};
    if (!ui_metal_font_metrics(gActiveMetal, size_pt, (uint32_t)face, m)) return 0;
    memcpy(out, m, sizeof(m));
    return 4;
}

uint64_t blood_ui_image(uint64_t host, uint64_t image, const uint8_t *rgba, uint64_t rgba_len, uint64_t w, uint64_t h) {
    (void)host;
    if (!gActiveMetal) return 0;
    return ui_metal_upload_image(gActiveMetal, (uint32_t)image, rgba, rgba_len, (uint32_t)w, (uint32_t)h);
}

uint64_t blood_ui_present_frame(uint64_t h, const QuadInst *q, uint64_t nq, const TriInst *tri, uint64_t nt,
    const IconRun *icons, uint64_t ni, const TextRun *runs, uint64_t nr, const uint8_t *bytes, uint64_t nb,
    const StrokeInst *lines, uint64_t nl, const ImageInst *images, uint64_t nm, const ClipRect *clips, uint64_t nc,
    uint64_t flags, uint64_t sidebar) {
    (void)h; (void)flags; (void)sidebar;
    if (!gActiveMetal) return 0;
    static BOOL loggedOnce = NO;
    if (!loggedOnce) {
        loggedOnce = YES;
        NSLog(@"[blood_ios_diag] first frame: nq=%llu nr=%llu nm=%llu first_img=%u", nq, nr, nm, (nm > 0 && images) ? images[0].image : 0u);
    }
    return ui_metal_render_frame(gActiveMetal, q, (uint32_t)nq, tri, (uint32_t)nt, icons, (uint32_t)ni,
                                 runs, (uint32_t)nr, bytes, nb, lines, (uint32_t)nl, images, (uint32_t)nm,
                                 clips, (uint32_t)nc, 0, 0);
}

uint64_t blood_ui_a11y_update(uint64_t h, const UiA11yNode *nodes, uint64_t count,
    const uint64_t *removed, uint64_t removedCount, const uint8_t *p, uint64_t n, uint64_t focus, uint64_t focusChanged) {
    (void)h; (void)nodes; (void)count; (void)removed; (void)removedCount; (void)p; (void)n; (void)focus; (void)focusChanged;
    return 0;
}

@interface BloodMetalView : UIView
@end

@implementation BloodMetalView
+ (Class)layerClass { return [CAMetalLayer class]; }
@end

@interface BloodIOSBenchVC : UIViewController
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) BloodMetalView *metalView;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic) UiMetal *renderer;
@property (nonatomic) uint64_t boxHandle;
@property (nonatomic) CGFloat listHeight;
@property (nonatomic) NSInteger pollTick;
@property (nonatomic) int pollsCompleted;
@property (nonatomic) BOOL measuring;
@property (nonatomic) CFTimeInterval benchStart;
@property (nonatomic) CFTimeInterval lastFrame;
@property (nonatomic) double cpuStart;
@property (nonatomic) double peakRSS;
@property (nonatomic) double *dts;
@property (nonatomic) double *works;
@property (nonatomic) size_t frameCount;
@property (nonatomic) size_t frameCap;
@property (nonatomic) BOOL started;
- (instancetype)initWithOutDir:(NSString *)outDir;
@end

@implementation BloodIOSBenchVC

- (instancetype)initWithOutDir:(NSString *)outDir {
    self = [super init];
    _outDir = [outDir copy];
    _frameCap = 4096;
    _dts = (double *)calloc(_frameCap, sizeof(double));
    _works = (double *)calloc(_frameCap, sizeof(double));
    _session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]];
    return self;
}

- (void)dealloc {
    if (_boxHandle) blood_ios_destroy(_boxHandle);
    if (_renderer) ui_metal_destroy(_renderer);
    if (gActiveMetal == _renderer) gActiveMetal = NULL;
    free(_dts);
    free(_works);
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];
    _metalView = [[BloodMetalView alloc] initWithFrame:self.view.bounds];
    _metalView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_metalView];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.started) return;
    self.started = YES;

    blood_thread_enter();
    CGSize sz = self.metalView.bounds.size;
    CGFloat scale = [UIScreen mainScreen].scale;
    CAMetalLayer *layer = (CAMetalLayer *)self.metalView.layer;
    layer.contentsScale = scale;

    _renderer = ui_metal_create((__bridge void *)layer, (uint32_t)sz.width, (uint32_t)sz.height, (float)scale, false);
    gActiveMetal = _renderer;
    CGFloat topInset = self.view.safeAreaInsets.top > 0 ? self.view.safeAreaInsets.top : 54.0;
    _listHeight = sz.height - (topInset + 40.0);
    _boxHandle = blood_ios_create((float)sz.width, (float)sz.height, (float)topInset);
    [self loadInitial];
}

- (void)loadInitial {
    dispatch_group_t g = dispatch_group_create();
    __block NSData *feedData = nil;
    NSMutableArray<id> *pngDatas = [NSMutableArray arrayWithCapacity:64];
    for (int i = 0; i < 64; i++) [pngDatas addObject:[NSNull null]];

    dispatch_group_enter(g);
    [[self.session dataTaskWithURL:[NSURL URLWithString:@"http://127.0.0.1:8787/api/feed"]
                 completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (data && !e) feedData = data;
        dispatch_group_leave(g);
    }] resume];

    for (int i = 0; i < 64; i++) {
        dispatch_group_enter(g);
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:8787/api/avatar/%d.png", i]];
        [[self.session dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
            if (data && !e) {
                @synchronized (pngDatas) { pngDatas[i] = data; }
            }
            dispatch_group_leave(g);
        }] resume];
    }

    dispatch_group_notify(g, dispatch_get_main_queue(), ^{
        if (feedData) {
            blood_ios_load_feed(self.boxHandle, feedData.bytes, feedData.length, (float)self.listHeight);
        }
        for (int i = 0; i < 64; i++) {
            id obj = pngDatas[i];
            if ([obj isKindOfClass:[NSData class]]) {
                NSData *d = (NSData *)obj;
                int32_t up = blood_ios_upload_png(self.boxHandle, 1, (uint32_t)i, d.bytes, d.length);
                if (i == 0) NSLog(@"[blood_ios_diag] upload_png[0] bytes=%lu -> ret=%d trap=%d", (unsigned long)d.length, up, blood_last_trap_code());
            }
        }
        // Render initial frame
        blood_ios_render_frame(self.boxHandle, 1, 0.0f, 60);

        self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(pollAPI) userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:self.pollTimer forMode:NSRunLoopCommonModes];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kIOSWarmupSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            self.measuring = YES;
            self.benchStart = CACurrentMediaTime();
            self.lastFrame = self.benchStart;
            self.cpuStart = iosCPUTimeSeconds();
            self.peakRSS = iosPhysFootprintMiB();
            self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onTick:)];
            [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        });
    });
}

- (void)pollAPI {
    self.pollTick += 1;
    NSInteger tick = self.pollTick;
    NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:8787/api/poll?tick=%ld", (long)tick]];
    [[self.session dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (!data || e) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.boxHandle) {
                blood_ios_apply_poll(self.boxHandle, data.bytes, data.length);
                if (self.measuring) self.pollsCompleted += 1;
            }
        });
    }] resume];
}

- (void)onTick:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    double elapsed = now - self.benchStart;
    if (elapsed >= kIOSBenchSeconds) {
        [self.displayLink invalidate];
        [self.pollTimer invalidate];
        double cpuPct = ((iosCPUTimeSeconds() - self.cpuStart) / elapsed) * 100.0;
        double rss = fmax(self.peakRSS, iosPhysFootprintMiB());
        int maxFPS = (int)([UIScreen mainScreen].maximumFramesPerSecond ?: 60);
        writeIOSBenchResults(self.outDir, @"ios_blood_ui",
                             self.dts, self.works, self.frameCount, elapsed,
                             self.pollsCompleted, rss, cpuPct, maxFPS);
        exit(0);
    }

    double dtMs = (now - self.lastFrame) * 1000.0;
    self.lastFrame = now;

    double maxY = fmax(0.0, (double)kIOSRowCount * kIOSRowHeight - (double)self.listHeight);
    double y = iosScrollPositionForTime(elapsed, maxY);
    uint32_t fpsNow = elapsed > 0.1 ? (uint32_t)lround((double)self.frameCount / elapsed) : 60u;

    CFTimeInterval w0 = CACurrentMediaTime();
    blood_ios_render_frame(self.boxHandle, 1, (float)y, fpsNow);
    double workMs = (CACurrentMediaTime() - w0) * 1000.0;

    if (self.frameCount < self.frameCap) {
        self.dts[self.frameCount] = dtMs;
        self.works[self.frameCount] = workMs;
        self.frameCount++;
    }
    if ((self.frameCount % 30) == 0) {
        double rss = iosPhysFootprintMiB();
        if (rss > self.peakRSS) self.peakRSS = rss;
    }
}

@end
