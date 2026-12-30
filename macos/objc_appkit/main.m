#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#import "../common/bench_metrics.h"

@interface FeedRow : NSObject
@property (nonatomic) NSInteger rowId;
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic) double price;
@property (nonatomic) double delta;
@property (nonatomic) NSInteger avatarId;
@end

@implementation FeedRow
@end

@interface FeedRowCellView : NSTableCellView
@property (nonatomic, strong) NSImageView *avatarView;
@property (nonatomic, strong) NSTextField *titleLabel;
@property (nonatomic, strong) NSTextField *subtitleLabel;
@property (nonatomic, strong) NSTextField *priceLabel;
@property (nonatomic, strong) NSTextField *deltaBadge;
@end

@implementation FeedRowCellView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (!self) return nil;
    self.wantsLayer = YES;
    self.layer.backgroundColor = [NSColor colorWithRed:18.0/255.0 green:28.0/255.0 blue:56.0/255.0 alpha:1.0].CGColor;

    _avatarView = [[NSImageView alloc] initWithFrame:NSMakeRect(14, 12, 48, 48)];
    _avatarView.imageScaling = NSImageScaleAxesIndependently;
    _avatarView.wantsLayer = YES;
    _avatarView.layer.cornerRadius = 10.0;
    _avatarView.layer.masksToBounds = YES;
    [self addSubview:_avatarView];

    _titleLabel = [NSTextField labelWithString:@""];
    _titleLabel.frame = NSMakeRect(74, 38, 220, 20);
    _titleLabel.font = [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold];
    _titleLabel.textColor = [NSColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:255.0/255.0 alpha:1.0];
    _titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_titleLabel];

    _subtitleLabel = [NSTextField labelWithString:@""];
    _subtitleLabel.frame = NSMakeRect(74, 16, 225, 18);
    _subtitleLabel.font = [NSFont monospacedSystemFontOfSize:11 weight:NSFontWeightRegular];
    _subtitleLabel.textColor = [NSColor colorWithRed:176.0/255.0 green:193.0/255.0 blue:222.0/255.0 alpha:1.0];
    _subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [self addSubview:_subtitleLabel];

    _priceLabel = [NSTextField labelWithString:@""];
    _priceLabel.frame = NSMakeRect(306, 38, 108, 20);
    _priceLabel.alignment = NSTextAlignmentRight;
    _priceLabel.font = [NSFont monospacedDigitSystemFontOfSize:14 weight:NSFontWeightBold];
    _priceLabel.textColor = [NSColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:255.0/255.0 alpha:1.0];
    [self addSubview:_priceLabel];

    _deltaBadge = [NSTextField labelWithString:@""];
    _deltaBadge.frame = NSMakeRect(334, 14, 80, 20);
    _deltaBadge.alignment = NSTextAlignmentCenter;
    _deltaBadge.font = [NSFont monospacedDigitSystemFontOfSize:11 weight:NSFontWeightBold];
    _deltaBadge.wantsLayer = YES;
    _deltaBadge.layer.cornerRadius = 6.0;
    _deltaBadge.layer.masksToBounds = YES;
    [self addSubview:_deltaBadge];

    NSView *sep = [[NSView alloc] initWithFrame:NSMakeRect(74, 0, frameRect.size.width - 88, 1)];
    sep.wantsLayer = YES;
    sep.layer.backgroundColor = [NSColor colorWithRed:53.0/255.0 green:69.0/255.0 blue:108.0/255.0 alpha:0.35].CGColor;
    [self addSubview:sep];

    return self;
}

- (void)configureWithRow:(FeedRow *)row image:(NSImage *)img {
    self.avatarView.image = img;
    self.titleLabel.stringValue = row.title;
    self.subtitleLabel.stringValue = row.subtitle;
    self.priceLabel.stringValue = [NSString stringWithFormat:@"$%.2f", row.price];
    BOOL pos = row.delta >= 0.0;
    self.deltaBadge.stringValue = [NSString stringWithFormat:@"%+.2f%%", row.delta];
    if (pos) {
        self.deltaBadge.textColor = [NSColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:1.0];
        self.deltaBadge.layer.backgroundColor = [NSColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:0.16].CGColor;
    } else {
        self.deltaBadge.textColor = [NSColor colorWithRed:255.0/255.0 green:82.0/255.0 blue:108.0/255.0 alpha:1.0];
        self.deltaBadge.layer.backgroundColor = [NSColor colorWithRed:255.0/255.0 green:82.0/255.0 blue:108.0/255.0 alpha:0.16].CGColor;
    }
}

@end

@interface ObjCAppKitBenchDelegate : NSObject <NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate>
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) NSScrollView *scrollView;
@property (nonatomic, strong) NSTableView *tableView;
@property (nonatomic, strong) NSMutableArray<FeedRow *> *rows;
@property (nonatomic, strong) NSMutableArray<NSImage *> *avatars;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) NSTimer *pollTimer;
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic) NSInteger pollTick;
@property (nonatomic) int pollsCompleted;
@property (nonatomic) BOOL measuring;
@property (nonatomic) CFTimeInterval benchStart;
@property (nonatomic) CFTimeInterval lastFrameTime;
@property (nonatomic) double cpuStart;
@property (nonatomic) double peakRSS;
@property (nonatomic) double *dts;
@property (nonatomic) double *works;
@property (nonatomic) size_t frameCount;
@property (nonatomic) size_t frameCap;
@property (nonatomic) int displayMaxFPS;
@end

@implementation ObjCAppKitBenchDelegate

- (instancetype)initWithOutDir:(NSString *)outDir {
    self = [super init];
    _outDir = [outDir copy];
    _rows = [NSMutableArray arrayWithCapacity:kRowCount];
    _avatars = [NSMutableArray arrayWithCapacity:64];
    _frameCap = 4096;
    _dts = (double *)calloc(_frameCap, sizeof(double));
    _works = (double *)calloc(_frameCap, sizeof(double));
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    _session = [NSURLSession sessionWithConfiguration:cfg];
    return self;
}

- (void)dealloc {
    free(_dts);
    free(_works);
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    self.displayMaxFPS = (int)([NSScreen mainScreen].maximumFramesPerSecond ?: 60);

    NSRect frame = NSMakeRect(120, 120, kViewportW, kViewportH);
    self.window = [[NSWindow alloc] initWithContentRect:frame
                                              styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable)
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = @"Obj-C AppKit NSTableView · 1,000 Rows";
    self.window.backgroundColor = [NSColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];

    self.scrollView = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, kViewportW, kViewportH)];
    self.scrollView.hasVerticalScroller = YES;
    self.scrollView.drawsBackground = YES;
    self.scrollView.backgroundColor = self.window.backgroundColor;

    self.tableView = [[NSTableView alloc] initWithFrame:self.scrollView.bounds];
    self.tableView.headerView = nil;
    self.tableView.rowHeight = kRowHeight;
    self.tableView.intercellSpacing = NSMakeSize(0, 0);
    self.tableView.backgroundColor = self.window.backgroundColor;
    self.tableView.selectionHighlightStyle = NSTableViewSelectionHighlightStyleNone;
    self.tableView.usesAutomaticRowHeights = NO;

    NSTableColumn *col = [[NSTableColumn alloc] initWithIdentifier:@"row"];
    col.width = kViewportW;
    [self.tableView addTableColumn:col];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;

    self.scrollView.documentView = self.tableView;
    self.window.contentView = self.scrollView;
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    [self loadInitialFeedAndAvatars];
}

- (void)loadInitialFeedAndAvatars {
    dispatch_group_t group = dispatch_group_create();
    for (int i = 0; i < 64; i++) {
        [self.avatars addObject:[[NSImage alloc] initWithSize:NSMakeSize(48, 48)]];
    }

    dispatch_group_enter(group);
    NSURL *feedURL = [NSURL URLWithString:@"http://127.0.0.1:8787/api/feed"];
    [[self.session dataTaskWithURL:feedURL completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (data && !err) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSArray *arr = json[@"rows"];
            NSMutableArray<FeedRow *> *parsed = [NSMutableArray arrayWithCapacity:arr.count];
            for (NSDictionary *d in arr) {
                FeedRow *r = [FeedRow new];
                r.rowId = [d[@"id"] integerValue];
                r.symbol = d[@"symbol"];
                r.title = d[@"title"];
                r.subtitle = d[@"subtitle"];
                r.price = [d[@"price"] doubleValue];
                r.delta = [d[@"delta"] doubleValue];
                r.avatarId = [d[@"avatar"] integerValue];
                [parsed addObject:r];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                self.rows = parsed;
            });
        }
        dispatch_group_leave(group);
    }] resume];

    for (int i = 0; i < 64; i++) {
        dispatch_group_enter(group);
        NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:8787/api/avatar/%d.png", i]];
        [[self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
            if (data && !err) {
                NSImage *img = [[NSImage alloc] initWithData:data];
                if (img) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        self.avatars[i] = img;
                    });
                }
            }
            dispatch_group_leave(group);
        }] resume];
    }

    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        [self.tableView reloadData];
        [self startBenchmarkAfterWarmup];
    });
}

- (void)startBenchmarkAfterWarmup {
    self.pollTimer = [NSTimer scheduledTimerWithTimeInterval:0.25
                                                      target:self
                                                    selector:@selector(pollAPI)
                                                    userInfo:nil
                                                     repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:self.pollTimer forMode:NSRunLoopCommonModes];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(kWarmupSeconds * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        self.measuring = YES;
        self.benchStart = CACurrentMediaTime();
        self.lastFrameTime = self.benchStart;
        self.cpuStart = currentCPUTimeSeconds();
        self.peakRSS = processPhysFootprintMiB(getpid());
        self.displayLink = [self.window displayLinkWithTarget:self selector:@selector(onDisplayLink:)];
        [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
    });
}

- (void)pollAPI {
    self.pollTick += 1;
    NSInteger tick = self.pollTick;
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:8787/api/poll?tick=%ld", (long)tick]];
    [[self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (!data || err) return;
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *updates = json[@"updates"];
        if (!updates) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSMutableIndexSet *changed = [NSMutableIndexSet indexSet];
            for (NSDictionary *u in updates) {
                NSInteger idx = [u[@"id"] integerValue];
                if (idx >= 0 && idx < (NSInteger)self.rows.count) {
                    FeedRow *r = self.rows[idx];
                    r.price = [u[@"price"] doubleValue];
                    r.delta = [u[@"delta"] doubleValue];
                    r.subtitle = u[@"subtitle"];
                    [changed addIndex:(NSUInteger)idx];
                }
            }
            if (self.measuring) self.pollsCompleted += 1;
            [self.tableView reloadDataForRowIndexes:changed columnIndexes:[NSIndexSet indexSetWithIndex:0]];
        });
    }] resume];
}

- (void)onDisplayLink:(CADisplayLink *)link {
    CFTimeInterval now = CACurrentMediaTime();
    double elapsed = now - self.benchStart;
    if (elapsed >= kBenchSeconds) {
        [self.displayLink invalidate];
        [self.pollTimer invalidate];
        double cpuEnd = currentCPUTimeSeconds();
        double cpuPct = ((cpuEnd - self.cpuStart) / elapsed) * 100.0;
        double rss = fmax(self.peakRSS, processPhysFootprintMiB(getpid()));
        writeBenchResults(self.outDir, @"macos", @"macos_objc_appkit",
                          self.dts, self.works, self.frameCount, elapsed,
                          self.pollsCompleted, rss, rss, cpuPct, self.displayMaxFPS);
        [NSApp terminate:nil];
        return;
    }

    double dtMs = (now - self.lastFrameTime) * 1000.0;
    self.lastFrameTime = now;

    CFTimeInterval workStart = CACurrentMediaTime();
    double docH = self.scrollView.documentView.frame.size.height;
    double clipH = self.scrollView.contentView.bounds.size.height;
    double maxY = fmax(0.0, docH - clipH);
    double targetY = scrollPositionForTime(elapsed, maxY);
    [self.scrollView.contentView scrollToPoint:NSMakePoint(0.0, targetY)];
    [self.scrollView reflectScrolledClipView:self.scrollView.contentView];
    [self.tableView layoutSubtreeIfNeeded];
    double workMs = (CACurrentMediaTime() - workStart) * 1000.0;

    if (self.frameCount < self.frameCap) {
        self.dts[self.frameCount] = dtMs;
        self.works[self.frameCount] = workMs;
        self.frameCount++;
    }
    if ((self.frameCount % 30) == 0) {
        double rss = processPhysFootprintMiB(getpid());
        if (rss > self.peakRSS) self.peakRSS = rss;
    }
}

#pragma mark - NSTableViewDataSource / Delegate

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return (NSInteger)self.rows.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    FeedRowCellView *cell = [tableView makeViewWithIdentifier:@"FeedCell" owner:self];
    if (!cell) {
        cell = [[FeedRowCellView alloc] initWithFrame:NSMakeRect(0, 0, kViewportW, kRowHeight)];
        cell.identifier = @"FeedCell";
    }
    FeedRow *item = self.rows[row];
    NSImage *img = self.avatars[item.avatarId % 64];
    [cell configureWithRow:item image:img];
    return cell;
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSString *outDir = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"results/macos";
        NSApplication *app = [NSApplication sharedApplication];
        ObjCAppKitBenchDelegate *delegate = [[ObjCAppKitBenchDelegate alloc] initWithOutDir:outDir];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
