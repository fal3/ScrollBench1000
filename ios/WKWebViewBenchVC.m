#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import "IOSMetrics.h"

@interface WKWebViewBenchVC : UIViewController <WKScriptMessageHandler>
@property (nonatomic, copy) NSString *outDir;
@property (nonatomic, strong) WKWebView *webView;
@property (nonatomic, strong) NSTimer *rssTimer;
@property (nonatomic) double cpuStart;
@property (nonatomic) double peakRSS;
@property (nonatomic) BOOL started;
- (instancetype)initWithOutDir:(NSString *)outDir;
@end

@implementation WKWebViewBenchVC

- (instancetype)initWithOutDir:(NSString *)outDir {
    self = [super init];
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
    _webView.scrollView.backgroundColor = bg;
    [self.view addSubview:_webView];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.started) return;
    self.started = YES;

    self.rssTimer = [NSTimer scheduledTimerWithTimeInterval:0.25 repeats:YES block:^(NSTimer *t) {
        double r = iosPhysFootprintMiB();
        if (r > self.peakRSS) self.peakRSS = r;
    }];

    NSString *html = @"<!doctype html><html><head><meta name='viewport' content='width=device-width,initial-scale=1,viewport-fit=cover'><style>"
        "*{box-sizing:border-box;margin:0;padding:0;}"
        "html,body{width:100%;height:100%;overflow:hidden;background:#0d152b;color:#f5f8ff;font-family:-apple-system,sans-serif;}"
        "#hdr{position:fixed;top:0;left:0;right:0;height:94px;padding:60px 14px 10px;background:#0d152b;border-bottom:1px solid rgba(53,69,108,0.5);display:flex;align-items:center;justify-content:space-between;z-index:10;}"
        "#tag{font-size:13px;font-weight:700;color:#ffb054;}"
        "#meta{font-size:12px;font-family:ui-monospace,monospace;font-weight:600;color:#69f5d1;}"
        "#list{position:fixed;top:94px;left:0;right:0;bottom:0;overflow-y:scroll;-webkit-overflow-scrolling:auto;}"
        ".row{display:flex;align-items:center;height:72px;padding:0 14px;background:#121c38;border-bottom:1px solid rgba(53,69,108,0.35);contain:layout style paint;}"
        ".avatar{width:48px;height:48px;border-radius:10px;flex-shrink:0;margin-right:12px;}"
        ".meta{flex:1;min-width:0;}"
        ".title{font-size:14px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".sub{font-size:11px;font-family:ui-monospace,monospace;color:#b0c1de;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}"
        ".right{text-align:right;margin-left:10px;flex-shrink:0;width:96px;}"
        ".price{font-size:14px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".delta{display:inline-block;margin-top:4px;padding:2px 8px;border-radius:6px;font-size:11px;font-weight:700;font-variant-numeric:tabular-nums;}"
        ".pos{color:#69f5d1;background:rgba(105,245,209,0.16);}"
        ".neg{color:#ff526c;background:rgba(255,82,108,0.16);}"
        "</style></head><body>"
        "<div id='hdr'><span id='tag'>WKWEBVIEW · HTML DOM</span><span id='meta'>60 FPS · T#0</span></div>"
        "<div id='list'></div><script>"
        "const BASE='http://127.0.0.1:8787';"
        "const list=document.getElementById('list');"
        "const meta=document.getElementById('meta');"
        "const nodes=new Array(1000);"
        "let tick=0, pollsCompleted=0, measuring=false;"
        "async function start(){"
        "  const res=await fetch(BASE+'/api/feed');"
        "  const feed=await res.json();"
        "  const frag=document.createDocumentFragment();"
        "  for(const r of feed.rows){"
        "    const el=document.createElement('div'); el.className='row';"
        "    const img=document.createElement('img'); img.className='avatar'; img.src=BASE+'/api/avatar/'+r.avatar+'.png'; img.decoding='async';"
        "    const m=document.createElement('div'); m.className='meta';"
        "    const title=document.createElement('div'); title.className='title'; title.textContent=r.title;"
        "    const sub=document.createElement('div'); sub.className='sub'; sub.textContent=r.subtitle;"
        "    m.append(title,sub);"
        "    const right=document.createElement('div'); right.className='right';"
        "    const price=document.createElement('div'); price.className='price'; price.textContent='$'+r.price.toFixed(2);"
        "    const delta=document.createElement('div'); delta.className='delta '+(r.delta>=0?'pos':'neg'); delta.textContent=(r.delta>=0?'+':'')+r.delta.toFixed(2)+'%';"
        "    right.append(price,delta);"
        "    el.append(img,m,right);"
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
        "      if(dts.length % 15 === 0 && elapsed > 0.1){"
        "        meta.textContent = Math.round(dts.length/elapsed) + ' FPS · T#' + tick;"
        "      }"
        "      requestAnimationFrame(step);"
        "    }"
        "    requestAnimationFrame(step);"
        "  },1000);"
        "}"
        "start();"
        "</script></body></html>";

    [self.webView loadHTMLString:html baseURL:[NSURL URLWithString:@"http://127.0.0.1:8787/"]];
}

- (void)userContentController:(WKUserContentController *)userContentController didReceiveScriptMessage:(WKScriptMessage *)message {
    if ([message.name isEqualToString:@"benchStart"]) {
        self.cpuStart = iosCPUTimeSeconds();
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

    double rss = fmax(self.peakRSS, iosPhysFootprintMiB());
    double cpuPct = ((iosCPUTimeSeconds() - self.cpuStart) / fmax(durationS, 0.1)) * 100.0;
    int maxFPS = (int)([UIScreen mainScreen].maximumFramesPerSecond ?: 60);
    writeIOSBenchResults(self.outDir, @"ios_wkwebview",
                         dts, works, n, durationS, pollsCompleted, rss, cpuPct, maxFPS);
    free(dts);
    free(works);
    exit(0);
}

@end
