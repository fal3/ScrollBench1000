#import <UIKit/UIKit.h>
#import "IOSMetrics.h"

@interface IOSFeedRow : NSObject
@property (nonatomic) NSInteger rowId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic) double price;
@property (nonatomic) double delta;
@property (nonatomic) NSInteger avatarId;
@end

@implementation IOSFeedRow
@end

@interface IOSFeedCell : UITableViewCell
@property (nonatomic, strong) UIImageView *avatarView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UILabel *priceLabel;
@property (nonatomic, strong) UILabel *deltaBadge;
@property (nonatomic, strong) UIView *sep;
@end

@implementation IOSFeedCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    UIColor *rowBg = [UIColor colorWithRed:18.0/255.0 green:28.0/255.0 blue:56.0/255.0 alpha:1.0];
    self.backgroundColor = rowBg;
    self.contentView.backgroundColor = rowBg;

    _avatarView = [[UIImageView alloc] initWithFrame:CGRectMake(14, 12, 48, 48)];
    _avatarView.contentMode = UIViewContentModeScaleAspectFill;
    _avatarView.layer.cornerRadius = 10.0;
    _avatarView.clipsToBounds = YES;
    [self.contentView addSubview:_avatarView];

    _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _titleLabel.textColor = [UIColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:1.0 alpha:1.0];
    [self.contentView addSubview:_titleLabel];

    _subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _subtitleLabel.font = [UIFont monospacedSystemFontOfSize:11 weight:UIFontWeightRegular];
    _subtitleLabel.textColor = [UIColor colorWithRed:176.0/255.0 green:193.0/255.0 blue:222.0/255.0 alpha:1.0];
    [self.contentView addSubview:_subtitleLabel];

    _priceLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _priceLabel.font = [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightBold];
    _priceLabel.textColor = [UIColor colorWithRed:245.0/255.0 green:248.0/255.0 blue:1.0 alpha:1.0];
    _priceLabel.textAlignment = NSTextAlignmentRight;
    [self.contentView addSubview:_priceLabel];

    _deltaBadge = [[UILabel alloc] initWithFrame:CGRectZero];
    _deltaBadge.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightBold];
    _deltaBadge.textAlignment = NSTextAlignmentCenter;
    _deltaBadge.layer.cornerRadius = 6.0;
    _deltaBadge.clipsToBounds = YES;
    [self.contentView addSubview:_deltaBadge];

    _sep = [[UIView alloc] initWithFrame:CGRectZero];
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

- (void)configureWithRow:(IOSFeedRow *)row image:(UIImage *)img {
    _avatarView.image = img;
    _titleLabel.text = row.title;
    _subtitleLabel.text = row.subtitle;
    _priceLabel.text = [NSString stringWithFormat:@"$%.2f", row.price];
    BOOL pos = row.delta >= 0.0;
    _deltaBadge.text = [NSString stringWithFormat:@"%+.2f%%", row.delta];
    if (pos) {
        _deltaBadge.textColor = [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:1.0];
        _deltaBadge.backgroundColor = [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:0.16];
    } else {
        _deltaBadge.textColor = [UIColor colorWithRed:1.0 green:82.0/255.0 blue:108.0/255.0 alpha:1.0];
        _deltaBadge.backgroundColor = [UIColor colorWithRed:1.0 green:82.0/255.0 blue:108.0/255.0 alpha:0.16];
    }
}

@end

@interface ObjCUIKitBenchVC : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UILabel *hudMetaLabel;
@property (nonatomic, strong) NSMutableArray<IOSFeedRow *> *rows;
@property (nonatomic, strong) NSMutableArray<UIImage *> *avatars;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, strong) NSTimer *pollTimer;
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

@implementation ObjCUIKitBenchVC

- (instancetype)initWithOutDir:(NSString *)outDir {
    self = [super init];
    _outDir = [outDir copy];
    _rows = [NSMutableArray arrayWithCapacity:kIOSRowCount];
    _avatars = [NSMutableArray arrayWithCapacity:64];
    _frameCap = 4096;
    _dts = (double *)calloc(_frameCap, sizeof(double));
    _works = (double *)calloc(_frameCap, sizeof(double));
    _session = [NSURLSession sessionWithConfiguration:[NSURLSessionConfiguration ephemeralSessionConfiguration]];
    return self;
}

- (void)dealloc {
    free(_dts);
    free(_works);
}

- (void)viewDidLoad {
    [super viewDidLoad];
    UIColor *bg = [UIColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];
    self.view.backgroundColor = bg;

    CGFloat topInset = 54.0;
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, topInset + 40)];
    hdr.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    hdr.backgroundColor = bg;

    UILabel *tag = [[UILabel alloc] initWithFrame:CGRectMake(14, topInset + 6, 220, 24)];
    tag.text = @"OBJ-C UIKIT · UITableView";
    tag.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    tag.textColor = [UIColor colorWithRed:134.0/255.0 green:186.0/255.0 blue:1.0 alpha:1.0];
    [hdr addSubview:tag];

    _hudMetaLabel = [[UILabel alloc] initWithFrame:CGRectMake(self.view.bounds.size.width - 150, topInset + 6, 136, 24)];
    _hudMetaLabel.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    _hudMetaLabel.text = @"60 FPS · T#0";
    _hudMetaLabel.textAlignment = NSTextAlignmentRight;
    _hudMetaLabel.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightSemibold];
    _hudMetaLabel.textColor = [UIColor colorWithRed:105.0/255.0 green:245.0/255.0 blue:209.0/255.0 alpha:1.0];
    [hdr addSubview:_hudMetaLabel];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, topInset + 39, self.view.bounds.size.width, 1)];
    sep.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    sep.backgroundColor = [UIColor colorWithRed:53.0/255.0 green:69.0/255.0 blue:108.0/255.0 alpha:0.5];
    [hdr addSubview:sep];

    _tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, topInset + 40, self.view.bounds.size.width, self.view.bounds.size.height - (topInset + 40)) style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.backgroundColor = bg;
    _tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    _tableView.rowHeight = kIOSRowHeight;
    _tableView.estimatedRowHeight = 0;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    [_tableView registerClass:[IOSFeedCell class] forCellReuseIdentifier:@"Cell"];

    [self.view addSubview:_tableView];
    [self.view addSubview:hdr];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.started) return;
    self.started = YES;
    [self loadInitial];
}

- (void)loadInitial {
    dispatch_group_t g = dispatch_group_create();
    UIImage *placeholder = [UIImage new];
    for (int i = 0; i < 64; i++) [self.avatars addObject:placeholder];

    dispatch_group_enter(g);
    [[self.session dataTaskWithURL:[NSURL URLWithString:@"http://127.0.0.1:8787/api/feed"]
                 completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
        if (data && !e) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSMutableArray *parsed = [NSMutableArray arrayWithCapacity:1000];
            for (NSDictionary *d in json[@"rows"]) {
                IOSFeedRow *row = [IOSFeedRow new];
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
        NSURL *u = [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:8787/api/avatar/%d.png", i]];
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
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *updates = json[@"updates"];
        if (!updates) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            NSMutableSet<NSNumber *> *changedSet = [NSMutableSet set];
            for (NSDictionary *upd in updates) {
                NSInteger idx = [upd[@"id"] integerValue];
                if (idx >= 0 && idx < (NSInteger)self.rows.count) {
                    IOSFeedRow *row = self.rows[idx];
                    row.price = [upd[@"price"] doubleValue];
                    row.delta = [upd[@"delta"] doubleValue];
                    row.subtitle = upd[@"subtitle"];
                    [changedSet addObject:@(idx)];
                }
            }
            if (self.measuring) self.pollsCompleted += 1;
            NSMutableArray<NSIndexPath *> *visibleChanged = [NSMutableArray array];
            for (NSIndexPath *ip in self.tableView.indexPathsForVisibleRows) {
                if ([changedSet containsObject:@(ip.row)]) {
                    [visibleChanged addObject:ip];
                }
            }
            if (visibleChanged.count > 0) {
                [UIView performWithoutAnimation:^{
                    [self.tableView reloadRowsAtIndexPaths:visibleChanged withRowAnimation:UITableViewRowAnimationNone];
                }];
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
        writeIOSBenchResults(self.outDir, @"ios_objc_uikit",
                             self.dts, self.works, self.frameCount, elapsed,
                             self.pollsCompleted, rss, cpuPct, maxFPS);
        exit(0);
    }

    double dtMs = (now - self.lastFrame) * 1000.0;
    self.lastFrame = now;

    CFTimeInterval w0 = CACurrentMediaTime();
    double maxY = fmax(0.0, self.tableView.contentSize.height - self.tableView.bounds.size.height);
    double y = iosScrollPositionForTime(elapsed, maxY);
    [self.tableView setContentOffset:CGPointMake(0.0, y) animated:NO];
    [self.tableView layoutIfNeeded];
    double workMs = (CACurrentMediaTime() - w0) * 1000.0;

    if (self.frameCount < self.frameCap) {
        self.dts[self.frameCount] = dtMs;
        self.works[self.frameCount] = workMs;
        self.frameCount++;
    }
    if ((self.frameCount % 15) == 0) {
        double fps = elapsed > 0.1 ? ((double)self.frameCount / elapsed) : 60.0;
        self.hudMetaLabel.text = [NSString stringWithFormat:@"%.0f FPS · T#%ld", fps, (long)self.pollTick];
        double rss = iosPhysFootprintMiB();
        if (rss > self.peakRSS) self.peakRSS = rss;
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    IOSFeedCell *cell = [tableView dequeueReusableCellWithIdentifier:@"Cell" forIndexPath:indexPath];
    IOSFeedRow *row = self.rows[indexPath.row];
    [cell configureWithRow:row image:self.avatars[row.avatarId % 64]];
    return cell;
}

@end
