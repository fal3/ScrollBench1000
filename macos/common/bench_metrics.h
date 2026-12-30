#ifndef BENCH_METRICS_H
#define BENCH_METRICS_H

#import <Foundation/Foundation.h>
#include <libproc.h>
#include <math.h>
#include <sys/resource.h>
#include <sys/sysctl.h>
#include <unistd.h>

static const double kWarmupSeconds = 1.0;
static const double kBenchSeconds = 8.0;
static const double kRowHeight = 72.0;
static const int kRowCount = 1000;
static const double kViewportW = 430.0;
static const double kViewportH = 860.0;

static inline double scrollPositionForTime(double t, double maxY) {
    if (maxY <= 0.0) return 0.0;
    return maxY * (0.5 - 0.5 * cos(t * 1.15));
}

static inline double processPhysFootprintMiB(pid_t pid) {
    struct rusage_info_v4 info;
    if (proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&info) == 0) {
        return (double)info.ri_phys_footprint / (1024.0 * 1024.0);
    }
    return 0.0;
}

static inline double childProcessesFootprintMiB(pid_t parentPid) {
    int count = proc_listchildpids(parentPid, NULL, 0);
    if (count <= 0) return 0.0;
    pid_t *pids = (pid_t *)calloc((size_t)count + 16, sizeof(pid_t));
    if (!pids) return 0.0;
    int actual = proc_listchildpids(parentPid, pids, (count + 16) * (int)sizeof(pid_t));
    double total = 0.0;
    for (int i = 0; i < actual; i++) {
        total += processPhysFootprintMiB(pids[i]);
    }
    free(pids);
    return total;
}

static inline double currentCPUTimeSeconds(void) {
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        double u = (double)ru.ru_utime.tv_sec + (double)ru.ru_utime.tv_usec / 1e6;
        double s = (double)ru.ru_stime.tv_sec + (double)ru.ru_stime.tv_usec / 1e6;
        return u + s;
    }
    return 0.0;
}

static int compareDoubleAsc(const void *a, const void *b) {
    double da = *(const double *)a;
    double db = *(const double *)b;
    return (da < db) ? -1 : (da > db ? 1 : 0);
}

static inline double percentileSorted(const double *sorted, size_t n, double p) {
    if (n == 0) return 0.0;
    double idx = p * (double)(n - 1);
    size_t lo = (size_t)floor(idx);
    size_t hi = (size_t)ceil(idx);
    if (hi >= n) hi = n - 1;
    double frac = idx - (double)lo;
    return sorted[lo] * (1.0 - frac) + sorted[hi] * frac;
}

static inline void writeBenchResults(
    NSString *outDir,
    NSString *platform,
    NSString *stackName,
    const double *dts,
    const double *works,
    size_t count,
    double durationS,
    int pollsCompleted,
    double peakHostMiB,
    double peakTotalMiB,
    double cpuPercent,
    int displayMaxFPS
) {
    [[NSFileManager defaultManager] createDirectoryAtPath:outDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:nil];

    double *sortedDt = (double *)malloc(sizeof(double) * (count > 0 ? count : 1));
    double *sortedWork = (double *)malloc(sizeof(double) * (count > 0 ? count : 1));
    memcpy(sortedDt, dts, sizeof(double) * count);
    memcpy(sortedWork, works, sizeof(double) * count);
    qsort(sortedDt, count, sizeof(double), compareDoubleAsc);
    qsort(sortedWork, count, sizeof(double), compareDoubleAsc);

    int hitches120 = 0;
    int hitches60 = 0;
    for (size_t i = 0; i < count; i++) {
        if (dts[i] > 10.0) hitches120++;
        if (dts[i] > 18.0) hitches60++;
    }

    double p50 = percentileSorted(sortedDt, count, 0.50);
    double p95 = percentileSorted(sortedDt, count, 0.95);
    double p99 = percentileSorted(sortedDt, count, 0.99);
    double maxDt = count > 0 ? sortedDt[count - 1] : 0.0;

    double w50 = percentileSorted(sortedWork, count, 0.50);
    double w95 = percentileSorted(sortedWork, count, 0.95);
    double w99 = percentileSorted(sortedWork, count, 0.99);
    double fps = durationS > 0.0 ? ((double)count / durationS) : 0.0;

    // Write per-frame CSV
    NSMutableString *csv = [NSMutableString stringWithString:@"frame,dt_ms,work_ms\n"];
    for (size_t i = 0; i < count; i++) {
        [csv appendFormat:@"%zu,%.4f,%.4f\n", i + 1, dts[i], works[i]];
    }
    NSString *csvPath = [outDir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@_frames.csv", stackName]];
    [csv writeToFile:csvPath atomically:YES encoding:NSUTF8StringEncoding error:nil];

    // Write summary JSON
    NSDictionary *summary = @{
        @"platform": platform,
        @"stack": stackName,
        @"display_max_fps": @(displayMaxFPS),
        @"rows": @(kRowCount),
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
        @"peak_host_mib": @(peakHostMiB),
        @"peak_total_mib": @(peakTotalMiB),
        @"cpu_percent": @(cpuPercent),
    };

    NSData *jsonData = [NSJSONSerialization dataWithJSONObject:summary options:NSJSONWritingPrettyPrinted error:nil];
    NSString *jsonPath = [outDir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@_summary.json", stackName]];
    [jsonData writeToFile:jsonPath atomically:YES];

    printf("[%s/%s] frames=%zu fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms work_p50=%.2fms hitches120=%d hitches60=%d polls=%d rss=%.1fMiB(total %.1fMiB) cpu=%.1f%%\n",
           platform.UTF8String, stackName.UTF8String, count, fps, p50, p95, p99, w50,
           hitches120, hitches60, pollsCompleted, peakHostMiB, peakTotalMiB, cpuPercent);
    fflush(stdout);

    free(sortedDt);
    free(sortedWork);
}

#endif
