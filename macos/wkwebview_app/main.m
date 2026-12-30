#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>
#include <mach/mach_time.h>
#import "../common/bench_metrics.h"

static NSSet<NSNumber *> *currentWebKitPIDs(void) {
    int count = proc_listallpids(NULL, 0);
    if (count <= 0) return [NSSet set];
    pid_t *pids = (pid_t *)calloc((size_t)count + 64, sizeof(pid_t));
    if (!pids) return [NSSet set];
    int n = proc_listallpids(pids, (count + 64) * (int)sizeof(pid_t));
    NSMutableSet<NSNumber *> *set = [NSMutableSet set];
    char pathbuf[PROC_PIDPATHINFO_MAXSIZE];
    for (int i = 0; i < n; i++) {
        if (pids[i] <= 0) continue;
        if (proc_pidpath(pids[i], pathbuf, sizeof(pathbuf)) > 0) {
            if (strstr(pathbuf, "com.apple.WebKit.") != NULL) {
                [set addObject:@(pids[i])];
            }
        }
    }
    free(pids);
    return set;
}

static double processTotalCPUSec(pid_t pid) {
    struct rusage_info_v4 info;
    if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&info) == 0) {
        static mach_timebase_info_data_t tb = {0, 0};
        if (tb.denom == 0) mach_timebase_info(&tb);
        double ticks = (double)info.ri_user_time + (double)info.ri_system_time;
        double ns = ticks * ((double)tb.numer / (double)tb.denom);
        return ns / 1e9;
    }
    return 0.0;
}

@interface WKBenchDelegate : NSObject <NSApplicationDelegate, WKScriptMessageHandler>
@property (nonatomic, strong) NSWindow *window;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) NSSet<NSNumber *> *preExistingWebKitPIDs;
@property (nonatomic, strong) NSMutableSet<NSNumber *> *ownedWebKitPIDs;
@property (nonatomic) double cpuStartTotal;
@property (nonatomic) double peakHostRSS;
@property (nonatomic) double peakTotalRSS;
@property (nonatomic, strong) NSTimer *rssTimer;
@property (nonatomic) int displayMaxFPS;
@end

@implementation WKBenchDelegate

- (instancetype)initWithOutDir:(NSString *)outDir {
    self = [super init];
    _outDir = [outDir copy];
    _preExistingWebKitPIDs = currentWebKitPIDs();
    _ownedWebKitPIDs = [NSMutableSet set];
    return self;
}

- (double)sampleOwnedWebKitCPU {
    NSSet<NSNumber *> *now = currentWebKitPIDs();
    for (NSNumber *pid in now) {
        if (![self.preExistingWebKitPIDs containsObject:pid]) {
            [self.ownedWebKitPIDs addObject:pid];
        }
    }
    double total = processTotalCPUSec(getpid());
    for (NSNumber *pid in self.ownedWebKitPIDs) {
        total += processTotalCPUSec(pid.intValue);
    }
    return total;
}

- (double)sampleOwnedWebKitFootprintMiB {
    NSSet<NSNumber *> *now = currentWebKitPIDs();
    for (NSNumber *pid in now) {
        if (![self.preExistingWebKitPIDs containsObject:pid]) {
            [self.ownedWebKitPIDs addObject:pid];
        }
    }
    double total = processPhysFootprintMiB(getpid());
    for (NSNumber *pid in self.ownedWebKitPIDs) {
        total += processPhysFootprintMiB(pid.intValue);
    }
    return total;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    self.displayMaxFPS = (int)([NSScreen mainScreen].maximumFramesPerSecond ?: 60);

    NSRect frame = NSMakeRect(160, 120, kViewportW, kViewportH);
    self.window = [[NSWindow alloc] initWithContentRect:frame
                                              styleMask:(NSWindowStyleMaskTitled | NSWindowStyleMaskClosable)
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = @"WKWebView HTML DOM · 1,000 Rows";
    self.window.backgroundColor = [NSColor colorWithRed:13.0/255.0 green:21.0/255.0 blue:43.0/255.0 alpha:1.0];

    WKWebViewConfiguration *cfg = [WKWebViewConfiguration new];
    [cfg.userContentController addScriptMessageHandler:self name:@"benchDone"];
    [cfg.userContentController addScriptMessageHandler:self name:@"benchStart"];
    self.webView = [[WKWebView alloc] initWithFrame:NSMakeRect(0, 0, kViewportW, kViewportH) configuration:cfg];
    self.window.contentView = self.webView;
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];

    self.rssTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer * _Nonnull timer) {
        double host = processPhysFootprintMiB(getpid());
        double total = [self sampleOwnedWebKitFootprintMiB];
        if (host > self.peakHostRSS) self.peakHostRSS = host;
        if (total > self.peakTotalRSS) self.peakTotalRSS = total;
    }];

    NSString *html = @"<!doctype html><html><head><meta charset='utf-8'><style>"
        "*{box-sizing:border-box;margin:0;padding:0;}"
        "html,body{width:100%;height:100%;overflow:hidden;background:#0d152b;color:#f5f8ff;font-family:-apple-system,BlinkMacSystemFont,sans-serif;}"
        "#list{width:100%;height:100%;overflow-y:scroll;will-change:scroll-position;}"
        ".row{display:flex;align-items:center;height:72px;padding:0 14px;background:#121c38;border-bottom:1px solid rgba(53,69,108,0.35);contain:layout style paint;}"
        ".avatar{width:48px;height:48px;border-radius:10px;flex-shrink:0;margin-right:12px;}"
        ".meta{flex:1;min-width:0;}"
        ".title{font-size:14px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".sub{font-size:11px;font-family:ui-monospace,SFMono-Regular,monospace;color:#b0c1de;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".right{text-align:right;margin-left:10px;flex-shrink:0;width:96px;}"
        ".price{font-size:14px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".delta{display:inline-block;margin-top:4px;padding:2px 8px;border-radius:6px;font-size:11px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".pos{color:#69f5d1;background:rgba(105,245,209,0.16);}"
        ".neg{color:#ff526c;background:rgba(255,82,108,0.16);}"
        "</style></head><body><div id='list'></div><script>"
        "const BASE='http://127.0.0.1:8787';"
        "const list=document.getElementById('list');"
        "const nodes=new Array(1000);"
        "let tick=0, pollsCompleted=0, measuring=false;"
        "async function start(){"
        "  const res=await fetch(BASE+'/api/feed');"
        "  const feed=await res.json();"
        "  const frag=document.createDocumentFragment();"
        "  for(const r of feed.rows){"
        "    const el=document.createElement('div'); el.className='row';"
        "    const img=document.createElement('img'); img.className='avatar'; img.src=BASE+'/api/avatar/'+r.avatar+'.png'; img.decoding='async';"
        "    const meta=document.createElement('div'); meta.className='meta';"
        "    const title=document.createElement('div'); title.className='title'; title.textContent=r.title;"
        "    const sub=document.createElement('div'); sub.className='sub'; sub.textContent=r.subtitle;"
        "    meta.append(title,sub);"
        "    const right=document.createElement('div'); right.className='right';"
        "    const price=document.createElement('div'); price.className='price'; price.textContent='$'+r.price.toFixed(2);"
        "    const delta=document.createElement('div'); delta.className='delta '+(r.delta>=0?'pos':'neg'); delta.textContent=(r.delta>=0?'+':'')+r.delta.toFixed(2)+'%';"
        "    right.append(price,delta);"
        "    el.append(img,meta,right);"
        "    frag.appendChild(el);"
        "    nodes[r.id]={sub,price,delta};"
        "  }"
        "  list.appendChild(frag);"
        "  const pollId=setInterval(async()=>{"
        "    tick++;"
        "    try{"
        "      const pr=await fetch(BASE+'/api/poll?tick='+tick);"
        "      const pd=await pr.json();"
        "      for(const u of pd.updates){"
        "        const n=nodes[u.id]; if(!n) continue;"
        "        n.sub.textContent=u.subtitle;"
        "        n.price.textContent='$'+u.price.toFixed(2);"
        "        n.delta.textContent=(u.delta>=0?'+':'')+u.delta.toFixed(2)+'%';"
        "        n.delta.className='delta '+(u.delta>=0?'pos':'neg');"
        "      }"
        "      if(measuring) pollsCompleted++;"
        "    }catch(e){}"
        "  },250);"
        "  setTimeout(()=>{"
        "    measuring=true;"
        "    window.webkit.messageHandlers.benchStart.postMessage({});"
        "    const maxY=Math.max(0, list.scrollHeight - list.clientHeight);"
        "    const dts=[], works=[];"
        "    let startT=performance.now(), lastT=startT;"
        "    function step(now){"
        "      const elapsed=(now-startT)/1000.0;"
        "      if(elapsed>=8.0){"
        "        clearInterval(pollId);"
        "        window.webkit.messageHandlers.benchDone.postMessage({dts,works,durationS:elapsed,pollsCompleted});"
        "        return;"
        "      }"
        "      const dt=now-lastT; lastT=now;"
        "      const w0=performance.now();"
        "      list.scrollTop = maxY * (0.5 - 0.5 * Math.cos(elapsed * 1.15));"
        "      const w1=performance.now();"
        "      dts.push(dt); works.push(w1-w0);"
        "      requestAnimationFrame(step);"
        "    }"
        "    requestAnimationFrame(step);"
        "  },1000);"
        "}"
        "start();"
        "</script></body></html>";

    [self.webView loadHTMLString:html baseURL:[NSURL URLWithString:@"http://127.0.0.1:8787/"]];
}

- (void)userContentController:(WKUserContentController *)userContentController
      didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:@"benchStart"]) {
        self.cpuStartTotal = [self sampleOwnedWebKitCPU];
        return;
    }
    [self.rssTimer invalidate];
    NSDictionary *body = message.body;
    NSArray<NSNumber *> *dtsArr = body[@"dts"];
    NSArray<NSNumber *> *worksArr = body[@"works"];
    double durationS = [body[@"durationS"] doubleValue];
    int pollsCompleted = [body[@"pollsCompleted"] intValue];

    size_t n = dtsArr.count;
    double *dts = (double *)calloc(n > 0 ? n : 1, sizeof(double));
    double *works = (double *)calloc(n > 0 ? n : 1, sizeof(double));
    for (size_t i = 0; i < n; i++) {
        dts[i] = [dtsArr[i] doubleValue];
        works[i] = [worksArr[i] doubleValue];
    }

    double host = fmax(self.peakHostRSS, processPhysFootprintMiB(getpid()));
    double total = fmax(self.peakTotalRSS, [self sampleOwnedWebKitFootprintMiB]);
    double cpuEndTotal = [self sampleOwnedWebKitCPU];
    double cpuPct = ((cpuEndTotal - self.cpuStartTotal) / fmax(durationS, 0.1)) * 100.0;

    writeBenchResults(self.outDir, @"macos", @"macos_wkwebview",
                      dts, works, n, durationS, pollsCompleted,
                      host, total, cpuPct, self.displayMaxFPS);
    free(dts);
    free(works);
    [NSApp terminate:nil];
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSString *outDir = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"results/macos";
        NSApplication *app = [NSApplication sharedApplication];
        WKBenchDelegate *delegate = [[WKBenchDelegate alloc] initWithOutDir:outDir];
        app.delegate = delegate;
        [app run];
    }
    return 0;
}
