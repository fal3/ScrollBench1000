#ifndef IOS_DEVICE_METRICS_H
#define IOS_DEVICE_METRICS_H

#import <UIKit/UIKit.h>
#include <mach/mach.h>
#include <math.h>
#include <sys/resource.h>
#include <sys/utsname.h>

static const double kDevWarmupSeconds = 1.0;
static const double kDevBenchSeconds = 8.0;
static const double kDevRowHeight = 72.0;
static const int kDevRowCount = 1000;

static inline NSString *devHardwareModel(void) {
    struct utsname u;
    if (uname(&u) == 0) {
        return [NSString stringWithUTF8String:u.machine];
    }
    return @"unknown";
}

static inline NSString *devDefaultOutDir(void) {
    NSArray<NSString *> *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    return [(docs.firstObject ?: NSTemporaryDirectory()) stringByAppendingPathComponent:@"results"];
}

static inline double devScrollPositionForTime(double t, double maxY) {
    if (maxY <= 0.0) return 0.0;
    return maxY * (0.5 - 0.5 * cos(t * 1.15));
}

static inline double devPhysFootprintMiB(void) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) == KERN_SUCCESS) {
        return (double)info.phys_footprint / (1024.0 * 1024.0);
    }
    return 0.0;
}

static inline double devCPUTimeSeconds(void) {
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        return (double)ru.ru_utime.tv_sec + (double)ru.ru_utime.tv_usec / 1e6
             + (double)ru.ru_stime.tv_sec + (double)ru.ru_stime.tv_usec / 1e6;
    }
    return 0.0;
}

static int devCompareDoubleAsc(const void *a, const void *b) {
    double da = *(const double *)a;
    double db = *(const double *)b;
    return (da < db) ? -1 : (da > db ? 1 : 0);
}

static inline double devPercentileSorted(const double *sorted, size_t n, double p) {
    if (n == 0) return 0.0;
    double idx = p * (double)(n - 1);
    size_t lo = (size_t)floor(idx);
    size_t hi = (size_t)ceil(idx);
    if (hi >= n) hi = n - 1;
    double frac = idx - (double)lo;
    return sorted[lo] * (1.0 - frac) + sorted[hi] * frac;
}

static inline void writeDevBenchResults(
    NSString *outDir,
    NSString *stackName,
    const double *dts,
    const double *works,
    size_t count,
    double durationS,
    int pollsCompleted,
    double peakRSSMiB,
    double cpuPercent,
    int displayMaxFPS
) {
    [[NSFileManager defaultManager] createDirectoryAtPath:outDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];

    double *sdt = (double *)malloc(sizeof(double) * (count > 0 ? count : 1));
    double *swk = (double *)malloc(sizeof(double) * (count > 0 ? count : 1));
    memcpy(sdt, dts, sizeof(double) * count);
    memcpy(swk, works, sizeof(double) * count);
    qsort(sdt, count, sizeof(double), devCompareDoubleAsc);
    qsort(swk, count, sizeof(double), devCompareDoubleAsc);

    int hitches120 = 0, hitches60 = 0;
    for (size_t i = 0; i < count; i++) {
        if (dts[i] > 10.0) hitches120++;
        if (dts[i] > 18.0) hitches60++;
    }

    double p50 = devPercentileSorted(sdt, count, 0.50);
    double p95 = devPercentileSorted(sdt, count, 0.95);
    double p99 = devPercentileSorted(sdt, count, 0.99);
    double maxDt = count > 0 ? sdt[count - 1] : 0.0;
    double w50 = devPercentileSorted(swk, count, 0.50);
    double w95 = devPercentileSorted(swk, count, 0.95);
    double w99 = devPercentileSorted(swk, count, 0.99);
    double fps = durationS > 0.0 ? ((double)count / durationS) : 0.0;

    NSMutableString *csv = [NSMutableString stringWithString:@"frame,dt_ms,work_ms\n"];
    for (size_t i = 0; i < count; i++) {
        [csv appendFormat:@"%zu,%.4f,%.4f\n", i + 1, dts[i], works[i]];
    }
    [csv writeToFile:[outDir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@_frames.csv", stackName]]
          atomically:YES encoding:NSUTF8StringEncoding error:nil];

    NSDictionary *summary = @{
        @"platform": @"ios_device",
        @"hardware_model": devHardwareModel(),
        @"os_version": [UIDevice currentDevice].systemVersion ?: @"unknown",
        @"stack": stackName,
        @"display_max_fps": @(displayMaxFPS),
        @"rows": @(kDevRowCount),
        @"duration_s": @(durationS),
        @"frames": @(count),
        @"fps": @(fps),
        @"frame_p50_ms": @(p50),
        @"frame_p95_ms": @(p95),
        @"frame_p99_ms": @(p99),
        @"frame_max_ms": @(maxDt),
        @"work_p50_ms": @(w50),
        @"work_p95_ms": @(w95),
        @"work_p99_ms": @(w99),
        @"hitches_120hz": @(hitches120),
        @"hitches_60hz": @(hitches60),
        @"polls_completed": @(pollsCompleted),
        @"peak_host_mib": @(peakRSSMiB),
        @"peak_total_mib": @(peakRSSMiB),
        @"cpu_percent": @(cpuPercent),
    };
    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:summary options:NSJSONWritingPrettyPrinted error:nil];
    [jsonData writeToFile:[outDir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@_summary.json", stackName]]
               atomically:YES];

    NSLog(@"[ios_device/%@/%@] maxFPS=%d frames=%zu fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms work_p50=%.2fms h120=%d h60=%d polls=%d rss=%.1fMiB cpu=%.1f%%",
          devHardwareModel(), stackName, displayMaxFPS, count, fps, p50, p95, p99, w50,
          hitches120, hitches60, pollsCompleted, peakRSSMiB, cpuPercent);

    free(sdt);
    free(swk);
}

#endif
