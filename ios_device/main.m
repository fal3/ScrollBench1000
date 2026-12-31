#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <QuartzCore/CAMetalLayer.h>
#import "IOSDeviceMetrics.h"
#import "../build/ios_device/BloodIOSApp.h"
#import "ui_abi.h"

// MARK: - Blood Metal Bridge Symbols (5 symbols imported by libblood_ios_ui.a)

static UiMetal *gDevActiveMetal = NULL;

float blood_ui_measure_text(uint64_t h, const uint8_t *p, uint64_t n, float pt, uint64_t weight,
                            const uint8_t *family, uint64_t len) {
    (void)h;
    return gDevActiveMetal ? ui_metal_measure_text(gDevActiveMetal, p, n, pt, (uint32_t)weight, family, len) : (float)n * pt * 0.55f;
}

uint64_t blood_ui_font_metrics(uint64_t h, float size_pt, uint64_t face, float *out, uint64_t out_cap) {
    (void)h;
    if (!gDevActiveMetal || !out || out_cap < 4u) return 0;
    float m[4] = {0};
    if (!ui_metal_font_metrics(gDevActiveMetal, size_pt, (uint32_t)face, m)) return 0;
    memcpy(out, m, sizeof(m));
    return 4;
}

uint64_t blood_ui_image(uint64_t host, uint64_t image, const uint8_t *rgba, uint64_t rgba_len, uint64_t w, uint64_t h) {
    (void)host;
    if (!gDevActiveMetal) return 0;
    return ui_metal_upload_image(gDevActiveMetal, (uint32_t)image, rgba, rgba_len, (uint32_t)w, (uint32_t)h);
}

uint64_t blood_ui_present_frame(uint64_t h, const QuadInst *q, uint64_t nq, const TriInst *tri, uint64_t nt,
    const IconRun *icons, uint64_t ni, const TextRun *runs, uint64_t nr, const uint8_t *bytes, uint64_t nb,
    const StrokeInst *lines, uint64_t nl, const ImageInst *images, uint64_t nm, const ClipRect *clips, uint64_t nc,
    uint64_t flags, uint64_t sidebar) {
    (void)h; (void)flags; (void)sidebar;
    if (!gDevActiveMetal) return 0;
    return ui_metal_render_frame(gDevActiveMetal, q, (uint32_t)nq, tri, (uint32_t)nt, icons, (uint32_t)ni,
                                 runs, (uint32_t)nr, bytes, nb, lines, (uint32_t)nl, images, (uint32_t)nm,
                                 clips, (uint32_t)nc, 0, 0);
}

uint64_t blood_ui_a11y_update(uint64_t h, const UiA11yNode *nodes, uint64_t count,
    const uint64_t *removed, uint64_t removedCount, const uint8_t *p, uint64_t n, uint64_t focus, uint64_t focusChanged) {
    (void)h; (void)nodes; (void)count; (void)removed; (void)removedCount; (void)p; (void)n; (void)focus; (void)focusChanged;
    return 0;
}

static void configureProMotionLink(CADisplayLink *link) {
    if (@available(iOS 15.0, *)) {
        link.preferredFrameRateRange = CAFrameRateRangeMake(80.0f, 120.0f, 120.0f);
    }
}

// MARK: - 1. Obj-C UIKit (UITableView)

@interface DevFeedRow : NSObject
@property (nonatomic) NSInteger rowId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic) double price;
@property (nonatomic) double delta;
@property (nonatomic) NSInteger avatarId;
@end
@implementation DevFeedRow @end

@interface DevFeedCell : UITableViewCell
@property (nonatomic, strong) UIImageView *avatarView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *priceLabel;
@property (nonatomic, strong) UILabel *deltaBadge;
@property (nonatomic, strong) UIView *sep;
@end

@implementation DevFeedCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    UIColor *bg = [UIColor colorWithRed:18.0/255.0 green:28.0/255.0 blue:56.0/255.0 alpha:1.0];
    self.backgroundColor = bg;
    self.contentView.backgroundColor = bg;

    _avatarView = [[UIImageView alloc] initWithFrame:CGRectMake(14, 12, 48, 48)];
    _avatarView.contentMode = UIViewContentModeScaleAspectFill;
    _avatarView.layer.cornerRadius = 10.0;
    _avatarView.clipsToBounds = YES;
    [self.contentView addSubview:_avatarView];

    _titleLabel = [UILabel new];
    _titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:1.0 alpha:1.0];
    [self.contentView addSubview:_titleLabel];

    _subtitleLabel = [UILabel new];
    _subtitleLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    _subtitleLabel.textColor = [UIColor colorWithRed:176.0/255.0 green:193.0/255.0 blue:222.0/255.0 alpha:1.0];
    [self.contentView addSubview:_subtitleLabel];

    _priceLabel = [UILabel new];
    _priceLabel.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightBold];
    _priceLabel.textColor = [UIColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:1.0 alpha:1.0];
    _priceLabel.textAlignment = NSTextAlignmentRight;
    [self.contentView addSubview:_priceLabel];

    _deltaBadge = [UILabel new];
    _deltaBadge.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightBold];
    _deltaBadge.textAlignment = NSTextAlignmentCenter;
    _deltaBadge.layer.cornerRadius = 6.0;
    _deltaBadge.clipsToBounds = YES;
    [self.contentView addSubview:_deltaBadge];

    _sep = [UIView new];
    _sep.backgroundColor = [UIColor colorWithRed:53.0/255.0 green:69.0/255.0 blue:108.0/255.0 alpha:0.35];
    [self.contentView addSubview:_sep];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    _avatarView.frame = CGRectMake(14, 12, 48, 48);
    _titleLabel.frame = CGRectMake(74, 14, w - 186, 20);
    _subtitleLabel.frame = CGRectMake(74, 38, w - 186, 18);
    _priceLabel.frame = CGRectMake(w - 108, 14, 94, 20);
    _deltaBadge.frame = CGRectMake(w - 88, 38, 74, 20);
    _sep.frame = CGRectMake(74, 71, w - 88, 1);
}

- (void)configureWithRow:(DevFeedRow *)row image:(UIImage *)img {
    _avatarView.image = img;
    _titleLabel.text = row.title;
    _subtitleLabel.text = row.subtitle;
    _priceLabel.text = [NSString stringWithFormat:@"$%.2f", row.price];
    BOOL pos = row.delta >= 0.0;
    _deltaBadge.text = [NSString stringWithFormat:@"%+.2f%%", row.delta];
    _deltaBadge.textColor = pos
        ? [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:1.0]
        : [UIColor colorWithRed:1.0 green:82.0/255.0 blue:108.0/255.0 alpha:1.0];
    _deltaBadge.backgroundColor = pos
        ? [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:0.16]
        : [UIColor colorWithRed:1.0 green:82.0/255.0 blue:108.0/255.0 alpha:0.16];
}
@end

@interface DevObjCUIKitVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSString *baseURL;
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *hudMetaLabel;
@property (nonatomic, strong) NSMutableArray<DevFeedRow *> *rows;
@property (nonatomic, strong) NSMutableArray<UIImage *> *avatars;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic) NSInteger pollTick;
@property (nonatomic) int pollsCompleted;
@property (nonatomic) BOOL measuring;
@property (nonatomic) CFTimeInterval benchStart, lastFrame;
@property (nonatomic) double cpuStart, peakRSS;
@property (nonatomic) double *dts, *works;
@property (nonatomic) size_t frameCount, frameCap;
@property (nonatomic) BOOL started;
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir;
@end

@implementation DevObjCUIKitVC
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir {
    self = [super init];
    _baseURL = [baseURL copy];
    _outDir = [outDir copy];
    _rows = [NSMutableArray arrayWithCapacity:kDevRowCount];
    _avatars = [NSMutableArray arrayWithCapacity:64];
    _frameCap = 4096;
    _dts = (double *)calloc(_frameCap, sizeof(double));
    _works = (double *)calloc(_frameCap, sizeof(double));
    _session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]];
    return self;
}
- (void)dealloc { free(_dts); free(_works); }

- (void)viewDidLoad {
    [super viewDidLoad];
    UIColor *bg = [UIColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];
    self.view.backgroundColor = bg;
    CGFloat topInset = 54.0;
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, topInset + 40)];
    hdr.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hdr.backgroundColor = bg;
    UILabel *tag = [[UILabel alloc] initWithFrame:CGRectMake(14, topInset + 6, 220, 24)];
    tag.text = @"OBJ-C UIKIT · 120Hz";
    tag.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    tag.textColor = [UIColor colorWithRed:134.0/255.0 green:186.0/255.0 blue:1.0 alpha:1.0];
    [hdr addSubview:tag];
    _hudMetaLabel = [[UILabel alloc] initWithFrame:CGRectMake(self.view.bounds.size.width - 150, topInset + 6, 136, 24)];
    _hudMetaLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _hudMetaLabel.text = @"120 FPS · T#0";
    _hudMetaLabel.textAlignment = NSTextAlignmentRight;
    _hudMetaLabel.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightSemibold];
    _hudMetaLabel.textColor = [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:1.0];
    [hdr addSubview:_hudMetaLabel];

    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, topInset + 40, self.view.bounds.size.width, self.view.bounds.size.height - (topInset + 40)) style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = bg;
    _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tableView.rowHeight = kDevRowHeight;
    _tableView.estimatedRowHeight = 0;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [_tableView registerClass:[DevFeedCell class] forCellReuseIdentifier:@"Cell"];
    [self.view addSubview:_tableView];
    [self.view addSubview:hdr];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.started) return;
    self.started = YES;
    dispatch_group_t g = dispatch_group_create();
    UIImage *ph = [UIImage new];
    for (int i = 0; i < 64; i++) [self.avatars addObject:ph];

    dispatch_group_enter(g);
    [[self.session dataTaskWithURL:[NSURL URLWithString:[self.baseURL stringByAppendingString:@"/api/feed"]]
                 completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (data && !e) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSMutableArray *parsed = [NSMutableArray arrayWithCapacity:1000];
            for (NSDictionary *d in json[@"rows"]) {
                DevFeedRow *row = [DevFeedRow new];
                row.rowId = [d[@"id"] integerValue];
                row.title = d[@"title"];
                row.subtitle = d[@"subtitle"];
                row.price = [d[@"price"] doubleValue];
                row.delta = [d[@"delta"] doubleValue];
                row.avatarId = [d[@"avatar"] integerValue];
                [parsed addObject:row];
            }
            dispatch_async(dispatch_get_main_queue(), ^{ self.rows = parsed; });
        }
        dispatch_group_leave(g);
    }] resume];

    for (int i = 0; i < 64; i++) {
        dispatch_group_enter(g);
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"%@/api/avatar/%d.png", self.baseURL, i]];
        [[self.session dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
            if (data && !e) {
                UIImage *img = [UIImage imageWithData:data];
                if (img) dispatch_async(dispatch_get_main_queue(), ^{ self.avatars[i] = img; });
            }
            dispatch_group_leave(g);
        }] resume];
    }

    dispatch_group_notify(g, dispatch_get_main_queue(), ^{
        [self.tableView reloadData];
        self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(pollAPI) userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:self.pollTimer forMode:NSRunLoopCommonModes];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kDevWarmupSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            self.measuring = YES;
            self.benchStart = CACurrentMediaTime();
            self.lastFrame = self.benchStart;
            self.cpuStart = devCPUTimeSeconds();
            self.peakRSS = devPhysFootprintMiB();
            self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onTick:)];
            configureProMotionLink(self.displayLink);
            [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        });
    });
}

- (void)pollAPI {
    self.pollTick += 1;
    NSInteger tick = self.pollTick;
    NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"%@/api/poll?tick=%ld", self.baseURL, (long)tick]];
    [[self.session dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (!data || e) return;
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *updates = json[@"updates"];
        if (!updates) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSMutableSet<NSNumber *> *changed = [NSMutableSet set];
            for (NSDictionary *upd in updates) {
                NSInteger idx = [upd[@"id"] integerValue];
                if (idx >= 0 && idx < (NSInteger)self.rows.count) {
                    DevFeedRow *row = self.rows[idx];
                    row.price = [upd[@"price"] doubleValue];
                    row.delta = [upd[@"delta"] doubleValue];
                    row.subtitle = upd[@"subtitle"];
                    [changed addObject:@(idx)];
                }
            }
            if (self.measuring) self.pollsCompleted += 1;
            NSMutableArray<NSIndexPath *> *vis = [NSMutableArray array];
            for (NSIndexPath *ip in self.tableView.indexPathsForVisibleRows) {
                if ([changed containsObject:@(ip.row)]) [vis addObject:ip];
            }
            if (vis.count > 0) {
                [UIView performWithoutAnimation:^{
                    [self.tableView reloadRowsAtIndexPaths:vis withRowAnimation:UITableViewRowAnimationNone];
                }];
            }
        });
    }] resume];
}

- (void)onTick:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    double elapsed = now - self.benchStart;
    if (elapsed >= kDevBenchSeconds) {
        [self.displayLink invalidate];
        [self.pollTimer invalidate];
        double cpuPct = ((devCPUTimeSeconds() - self.cpuStart) / elapsed) * 100.0;
        double rss = fmax(self.peakRSS, devPhysFootprintMiB());
        int maxFPS = (int)([UIScreen mainScreen].maximumFramesPerSecond ?: 120);
        writeDevBenchResults(self.outDir, @"ios_dev_objc_uikit", self.dts, self.works, self.frameCount, elapsed, self.pollsCompleted, rss, cpuPct, maxFPS);
        exit(0);
    }
    double dtMs = (now - self.lastFrame) * 1000.0;
    self.lastFrame = now;
    CFTimeInterval w0 = CACurrentMediaTime();
    double maxY = fmax(0.0, self.tableView.contentSize.height - self.tableView.bounds.size.height);
    [self.tableView setContentOffset:CGPointMake(0.0, devScrollPositionForTime(elapsed, maxY)) animated:NO];
    [self.tableView layoutIfNeeded];
    double workMs = (CACurrentMediaTime() - w0) * 1000.0;
    if (self.frameCount < self.frameCap) { self.dts[self.frameCount] = dtMs; self.works[self.frameCount] = workMs; self.frameCount++; }
    if ((self.frameCount % 20) == 0) {
        double fps = elapsed > 0.1 ? ((double)self.frameCount / elapsed) : 120.0;
        self.hudMetaLabel.text = [NSString stringWithFormat:@"%.0f FPS · T#%ld", fps, (long)self.pollTick];
        self.peakRSS = fmax(self.peakRSS, devPhysFootprintMiB());
    }
}

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return (NSInteger)self.rows.count; }
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    DevFeedCell *cell = [tv dequeueReusableCellWithIdentifier:@"Cell" forIndexPath:ip];
    DevFeedRow *row = self.rows[ip.row];
    [cell configureWithRow:row image:self.avatars[row.avatarId % 64]];
    return cell;
}
@end

// MARK: - 2. Blood Native UI (Metal GPU)

@interface DevBloodMetalView : UIView @end
@implementation DevBloodMetalView + (Class)layerClass { return [CAMetalLayer class]; } @end

@interface DevBloodVC : UIViewController
@property (nonatomic, copy) NSString *baseURL;
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) DevBloodMetalView *metalView;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic) UiMetal *renderer;
@property (nonatomic) uint64_t boxHandle;
@property (nonatomic) CGFloat listHeight;
@property (nonatomic) NSInteger pollTick;
@property (nonatomic) int pollsCompleted;
@property (nonatomic) BOOL measuring, started;
@property (nonatomic) CFTimeInterval benchStart, lastFrame;
@property (nonatomic) double cpuStart, peakRSS;
@property (nonatomic) double *dts, *works;
@property (nonatomic) size_t frameCount, frameCap;
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir;
@end

@implementation DevBloodVC
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir {
    self = [super init];
    _baseURL = [baseURL copy];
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
    if (gDevActiveMetal == _renderer) gDevActiveMetal = NULL;
    free(_dts); free(_works);
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];
    _metalView = [[DevBloodMetalView alloc] initWithFrame:self.view.bounds];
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
    ((CAMetalLayer *)self.metalView.layer).contentsScale = scale;
    _renderer = ui_metal_create((__bridge void *)self.metalView.layer, (uint32_t)sz.width, (uint32_t)sz.height, (float)scale, false);
    gDevActiveMetal = _renderer;
    CGFloat topInset = self.view.safeAreaInsets.top > 0 ? self.view.safeAreaInsets.top : 54.0;
    _listHeight = sz.height - (topInset + 40.0);
    _boxHandle = blood_ios_create((float)sz.width, (float)sz.height, (float)topInset);

    dispatch_group_t g = dispatch_group_create();
    __block NSData *feedData = nil;
    NSMutableArray *pngs = [NSMutableArray arrayWithCapacity:64];
    for (int i = 0; i < 64; i++) [pngs addObject:[NSNull null]];

    dispatch_group_enter(g);
    [[self.session dataTaskWithURL:[NSURL URLWithString:[self.baseURL stringByAppendingString:@"/api/feed"]]
                 completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (data && !e) feedData = data;
        dispatch_group_leave(g);
    }] resume];
    for (int i = 0; i < 64; i++) {
        dispatch_group_enter(g);
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"%@/api/avatar/%d.png", self.baseURL, i]];
        [[self.session dataTaskWithURL:u completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
            if (data && !e) @synchronized (pngs) { pngs[i] = data; }
            dispatch_group_leave(g);
        }] resume];
    }
    dispatch_group_notify(g, dispatch_get_main_queue(), ^{
        if (feedData) blood_ios_load_feed(self.boxHandle, feedData.bytes, feedData.length, (float)self.listHeight);
        for (int i = 0; i < 64; i++) {
            if ([pngs[i] isKindOfClass:[NSData class]]) {
                NSData *d = pngs[i];
                blood_ios_upload_png(self.boxHandle, 1, (uint32_t)i, d.bytes, d.length);
            }
        }
        blood_ios_render_frame(self.boxHandle, 1, 0.0f, 120);
        self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 target:self selector:@selector(pollAPI) userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:self.pollTimer forMode:NSRunLoopCommonModes];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kDevWarmupSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            self.measuring = YES;
            self.benchStart = CACurrentMediaTime();
            self.lastFrame = self.benchStart;
            self.cpuStart = devCPUTimeSeconds();
            self.peakRSS = devPhysFootprintMiB();
            self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(onTick:)];
            configureProMotionLink(self.displayLink);
            [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
        });
    });
}
- (void)pollAPI {
    self.pollTick += 1;
    NSInteger tick = self.pollTick;
    NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"%@/api/poll?tick=%ld", self.baseURL, (long)tick]];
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
    if (elapsed >= kDevBenchSeconds) {
        [self.displayLink invalidate];
        [self.pollTimer invalidate];
        double cpuPct = ((devCPUTimeSeconds() - self.cpuStart) / elapsed) * 100.0;
        double rss = fmax(self.peakRSS, devPhysFootprintMiB());
        int maxFPS = (int)([UIScreen mainScreen].maximumFramesPerSecond ?: 120);
        writeDevBenchResults(self.outDir, @"ios_dev_blood_ui", self.dts, self.works, self.frameCount, elapsed, self.pollsCompleted, rss, cpuPct, maxFPS);
        exit(0);
    }
    double dtMs = (now - self.lastFrame) * 1000.0;
    self.lastFrame = now;
    double maxY = fmax(0.0, (double)kDevRowCount * kDevRowHeight - (double)self.listHeight);
    uint32_t fpsNow = elapsed > 0.1 ? (uint32_t)lround((double)self.frameCount / elapsed) : 120u;
    CFTimeInterval w0 = CACurrentMediaTime();
    blood_ios_render_frame(self.boxHandle, 1, (float)devScrollPositionForTime(elapsed, maxY), fpsNow);
    double workMs = (CACurrentMediaTime() - w0) * 1000.0;
    if (self.frameCount < self.frameCap) { self.dts[self.frameCount] = dtMs; self.works[self.frameCount] = workMs; self.frameCount++; }
    if ((self.frameCount % 30) == 0) self.peakRSS = fmax(self.peakRSS, devPhysFootprintMiB());
}
@end

// MARK: - 3. WKWebView (HTML DOM)

@interface DevWKWebViewVC : UIViewController <WKScriptMessageHandler>
@property (nonatomic, copy) NSString *baseURL;
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSTimer *rssTimer;
@property (nonatomic) double cpuStart, peakRSS;
@property (nonatomic) BOOL started;
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir;
@end

@implementation DevWKWebViewVC
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir {
    self = [super init];
    _baseURL = [baseURL copy];
    _outDir = [outDir copy];
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    UIColor *bg = [UIColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];
    self.view.backgroundColor = bg;
    WKWebViewConfiguration *cfg = [WKWebViewConfiguration new];
    [cfg.userContentController addScriptMessageHandler:self name:@"benchStart"];
    [cfg.userContentController addScriptMessageHandler:self name:@"benchDone"];
    _webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:cfg];
    _webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _webView.opaque = NO;
    _webView.backgroundColor = bg;
    [self.view addSubview:_webView];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.started) return;
    self.started = YES;
    self.rssTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) {
        self.peakRSS = fmax(self.peakRSS, devPhysFootprintMiB());
    }];
    NSString *html = [NSString stringWithFormat:
        @"<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1,viewport-fit=cover'><style>"
        "*{box-sizing:border-box;margin:0;padding:0;}"
        "html,body{width:100%%;height:100%%;overflow:hidden;background:#0d152b;color:#f5f8ff;font-family:-apple-system,sans-serif;}"
        "#hdr{position:fixed;top:0;left:0;right:0;height:94px;padding:60px 14px 10px;background:#0d152b;border-bottom:1px solid rgba(53,69,108,0.5);display:flex;align-items:center;justify-content:space-between;z-index:10;}"
        "#tag{font-size:13px;font-weight:700;color:#ffb054;}#meta{font-size:12px;font-family:ui-monospace,monospace;font-weight:600;color:#69f5d1;}"
        "#list{position:fixed;top:94px;left:0;right:0;bottom:0;overflow-y:scroll;}"
        ".row{display:flex;align-items:center;height:72px;padding:0 14px;background:#121c38;border-bottom:1px solid rgba(53,69,108,0.35);contain:layout style paint;}"
        ".avatar{width:48px;height:48px;border-radius:10px;flex-shrink:0;margin-right:12px;}.meta{flex:1;min-width:0;}"
        ".title{font-size:14px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".sub{font-size:11px;font-family:ui-monospace,monospace;color:#b0c1de;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".right{text-align:right;margin-left:10px;flex-shrink:0;width:96px;}.price{font-size:14px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".delta{display:inline-block;margin-top:4px;padding:2px 8px;border-radius:6px;font-size:11px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".pos{color:#69f5d1;background:rgba(105,245,209,0.16);}.neg{color:#ff526c;background:rgba(255,82,108,0.16);}"
        "</style></head><body><div id='hdr'><span id='tag'>WKWEBVIEW · HTML DOM</span><span id='meta'>60 FPS · T#0</span></div><div id='list'></div><script>"
        "const BASE='%@';const list=document.getElementById('list');const meta=document.getElementById('meta');const nodes=new Array(1000);"
        "let tick=0,pollsCompleted=0,measuring=false;"
        "async function start(){const res=await fetch(BASE+'/api/feed');const feed=await res.json();const frag=document.createDocumentFragment();"
        "for(const r of feed.rows){const el=document.createElement('div');el.className='row';"
        "const img=document.createElement('img');img.className='avatar';img.src=BASE+'/api/avatar/'+r.avatar+'.png';img.decoding='async';"
        "const m=document.createElement('div');m.className='meta';const title=document.createElement('div');title.className='title';title.textContent=r.title;"
        "const sub=document.createElement('div');sub.className='sub';sub.textContent=r.subtitle;m.append(title,sub);"
        "const right=document.createElement('div');right.className='right';const price=document.createElement('div');price.className='price';price.textContent='$'+r.price.toFixed(2);"
        "const delta=document.createElement('div');delta.className='delta '+(r.delta>=0?'pos':'neg');delta.textContent=(r.delta>=0?'+':'')+r.delta.toFixed(2)+'%%';"
        "right.append(price,delta);el.append(img,m,right);frag.appendChild(el);nodes[r.id]={sub,price,delta};}list.appendChild(frag);"
        "const pollId=setInterval(async()=>{tick++;try{const pr=await fetch(BASE+'/api/poll?tick='+tick);const pd=await pr.json();"
        "for(const u of pd.updates){const n=nodes[u.id];if(!n)continue;n.sub.textContent=u.subtitle;n.price.textContent='$'+u.price.toFixed(2);"
        "n.delta.textContent=(u.delta>=0?'+':'')+u.delta.toFixed(2)+'%%';n.delta.className='delta '+(u.delta>=0?'pos':'neg');}"
        "if(measuring)pollsCompleted++;}catch(e){}},250);"
        "setTimeout(()=>{measuring=true;window.webkit.messageHandlers.benchStart.postMessage({});"
        "const maxY=Math.max(0,list.scrollHeight-list.clientHeight);const dts=[],works=[];let startT=performance.now(),lastT=startT;"
        "function step(now){const elapsed=(now-startT)/1000.0;if(elapsed>=8.0){clearInterval(pollId);"
        "window.webkit.messageHandlers.benchDone.postMessage({dts,works,durationS:elapsed,pollsCompleted});return;}"
        "const dt=now-lastT;lastT=now;const w0=performance.now();list.scrollTop=maxY*(0.5-0.5*Math.cos(elapsed*1.15));const w1=performance.now();"
        "dts.push(dt);works.push(w1-w0);if(dts.length%%20===0&&elapsed>0.1)meta.textContent=Math.round(dts.length/elapsed)+' FPS · T#'+tick;requestAnimationFrame(step);}"
        "requestAnimationFrame(step);},1000);}start();</script></body></html>", self.baseURL];
    [self.webView loadHTMLString:html baseURL:[NSURL URLWithString:[self.baseURL stringByAppendingString:@"/"]]];
}
- (void)userContentController:(WKUserContentController *)ucc didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:@"benchStart"]) { self.cpuStart = devCPUTimeSeconds(); return; }
    [self.rssTimer invalidate];
    NSDictionary *body = message.body;
    NSArray<NSNumber *> *dtsArr = body[@"dts"];
    NSArray<NSNumber *> *worksArr = body[@"works"];
    double durationS = [body[@"durationS"] doubleValue];
    int pollsCompleted = [body[@"pollsCompleted"] intValue];
    size_t n = dtsArr.count;
    double *dts = (double *)calloc(n > 0 ? n : 1, sizeof(double));
    double *works = (double *)calloc(n > 0 ? n : 1, sizeof(double));
    for (size_t i = 0; i < n; i++) { dts[i] = [dtsArr[i] doubleValue]; works[i] = [worksArr[i] doubleValue]; }
    double rss = fmax(self.peakRSS, devPhysFootprintMiB());
    double cpuPct = ((devCPUTimeSeconds() - self.cpuStart) / fmax(durationS, 0.1)) * 100.0;
    int maxFPS = (int)([UIScreen mainScreen].maximumFramesPerSecond ?: 120);
    writeDevBenchResults(self.outDir, @"ios_dev_wkwebview", dts, works, n, durationS, pollsCompleted, rss, cpuPct, maxFPS);
    free(dts); free(works);
    exit(0);
}
@end

// MARK: - Scene & Main

@interface DevSwiftUIBenchVC : UIViewController
- (instancetype)initWithBaseURL:(NSString *)baseURL outDir:(NSString *)outDir useLazyVStack:(BOOL)useLazyVStack;
@end

static UIViewController *makeDevRootVC(void) {
    NSArray<NSString *> *args = [NSProcessInfo processInfo].arguments;
    NSString *mode = @"objc_uikit";
    NSString *baseURL = @"http://127.0.0.1:8787";
    NSString *outDir = devDefaultOutDir();
    for (NSUInteger i = 1; i < args.count; i++) {
        if ([args[i] isEqualToString:@"-mode"] && i + 1 < args.count) mode = args[++i];
        else if ([args[i] isEqualToString:@"-host"] && i + 1 < args.count) baseURL = args[++i];
        else if ([args[i] isEqualToString:@"-out"] && i + 1 < args.count) {
            NSString *val = args[++i];
            outDir = [val hasPrefix:@"/"] ? val : [devDefaultOutDir() stringByAppendingPathComponent:val];
        }
    }
    if ([mode isEqualToString:@"objc_uikit"]) return [[DevObjCUIKitVC alloc] initWithBaseURL:baseURL outDir:outDir];
    if ([mode isEqualToString:@"swiftui_list"]) return [[DevSwiftUIBenchVC alloc] initWithBaseURL:baseURL outDir:outDir useLazyVStack:NO];
    if ([mode isEqualToString:@"swiftui_lazyvstack"]) return [[DevSwiftUIBenchVC alloc] initWithBaseURL:baseURL outDir:outDir useLazyVStack:YES];
    if ([mode isEqualToString:@"blood_uikit"]) return [[DevBloodVC alloc] initWithBaseURL:baseURL outDir:outDir];
    if ([mode isEqualToString:@"wkwebview"]) return [[DevWKWebViewVC alloc] initWithBaseURL:baseURL outDir:outDir];
    return [[DevObjCUIKitVC alloc] initWithBaseURL:baseURL outDir:outDir];
}

@interface DevSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@end
@implementation DevSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)opts {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = makeDevRootVC();
    [self.window makeKeyAndVisible];
}
@end

@interface DevAppDelegate : UIResponder <UIApplicationDelegate> @end
@implementation DevAppDelegate
- (UISceneConfiguration *)application:(UIApplication *)app configurationForConnectingSceneSession:(UISceneSession *)s options:(UISceneConnectionOptions *)o {
    UISceneConfiguration *cfg = [[UISceneConfiguration alloc] initWithName:@"Default" sessionRole:s.role];
    cfg.delegateClass = [DevSceneDelegate class];
    return cfg;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass([DevAppDelegate class])); }
}
