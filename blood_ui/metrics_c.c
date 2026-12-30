#include <libproc.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <unistd.h>

double sb_rss_mib(void) {
    struct rusage_info_v4 info;
    if (proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&info) == 0) {
        return (double)info.ri_phys_footprint / (1024.0 * 1024.0);
    }
    return 0.0;
}

double sb_cpu_s(void) {
    struct rusage ru;
    if (getrusage(RUSAGE_SELF, &ru) == 0) {
        double u = (double)ru.ru_utime.tv_sec + (double)ru.ru_utime.tv_usec / 1e6;
        double s = (double)ru.ru_stime.tv_sec + (double)ru.ru_stime.tv_usec / 1e6;
        return u + s;
    }
    return 0.0;
}

double sb_cos(double x) {
    return cos(x);
}

static int cmp_d(const void *a, const void *b) {
    double da = *(const double *)a;
    double db = *(const double *)b;
    return (da < db) ? -1 : (da > db ? 1 : 0);
}

static double pct_sorted(const double *sorted, size_t n, double p) {
    if (n == 0) return 0.0;
    double idx = p * (double)(n - 1);
    size_t lo = (size_t)floor(idx);
    size_t hi = (size_t)ceil(idx);
    if (hi >= n) hi = n - 1;
    double frac = idx - (double)lo;
    return sorted[lo] * (1.0 - frac) + sorted[hi] * frac;
}

int32_t sb_write_results(
    const char *out_dir,
    const char *platform,
    const char *stack_name,
    const double *dts,
    size_t dts_len,
    const double *works,
    size_t works_len,
    double duration_s,
    int32_t polls_completed,
    double peak_rss_mib,
    double cpu_percent,
    int32_t display_max_fps
) {
    size_t n = dts_len < works_len ? dts_len : works_len;
    double *sdt = (double *)malloc(sizeof(double) * (n > 0 ? n : 1));
    double *swk = (double *)malloc(sizeof(double) * (n > 0 ? n : 1));
    for (size_t i = 0; i < n; i++) {
        sdt[i] = dts[i];
        swk[i] = works[i];
    }
    qsort(sdt, n, sizeof(double), cmp_d);
    qsort(swk, n, sizeof(double), cmp_d);

    int hitches120 = 0, hitches60 = 0;
    for (size_t i = 0; i < n; i++) {
        if (dts[i] > 10.0) hitches120++;
        if (dts[i] > 18.0) hitches60++;
    }

    double p50 = pct_sorted(sdt, n, 0.50);
    double p95 = pct_sorted(sdt, n, 0.95);
    double p99 = pct_sorted(sdt, n, 0.99);
    double max_dt = n > 0 ? sdt[n - 1] : 0.0;
    double w50 = pct_sorted(swk, n, 0.50);
    double w95 = pct_sorted(swk, n, 0.95);
    double w99 = pct_sorted(swk, n, 0.99);
    double fps = duration_s > 0.0 ? ((double)n / duration_s) : 0.0;

    char csv_path[1024];
    snprintf(csv_path, sizeof(csv_path), "%s/%s_frames.csv", out_dir, stack_name);
    FILE *fc = fopen(csv_path, "w");
    if (fc) {
        fprintf(fc, "frame,dt_ms,work_ms\n");
        for (size_t i = 0; i < n; i++) {
            fprintf(fc, "%zu,%.4f,%.4f\n", i + 1, dts[i], works[i]);
        }
        fclose(fc);
    }

    char json_path[1024];
    snprintf(json_path, sizeof(json_path), "%s/%s_summary.json", out_dir, stack_name);
    FILE *fj = fopen(json_path, "w");
    if (fj) {
        fprintf(fj,
            "{\n"
            "  \"platform\": \"%s\",\n"
            "  \"stack\": \"%s\",\n"
            "  \"display_max_fps\": %d,\n"
            "  \"rows\": 1000,\n"
            "  \"duration_s\": %.6f,\n"
            "  \"frames\": %zu,\n"
            "  \"fps\": %.4f,\n"
            "  \"frame_p50_ms\": %.4f,\n"
            "  \"frame_p95_ms\": %.4f,\n"
            "  \"frame_p99_ms\": %.4f,\n"
            "  \"frame_max_ms\": %.4f,\n"
            "  \"work_p50_ms\": %.4f,\n"
            "  \"work_p95_ms\": %.4f,\n"
            "  \"work_p99_ms\": %.4f,\n"
            "  \"hitches_120hz\": %d,\n"
            "  \"hitches_60hz\": %d,\n"
            "  \"polls_completed\": %d,\n"
            "  \"peak_host_mib\": %.4f,\n"
            "  \"peak_total_mib\": %.4f,\n"
            "  \"cpu_percent\": %.4f\n"
            "}\n",
            platform, stack_name, display_max_fps, duration_s, n, fps,
            p50, p95, p99, max_dt, w50, w95, w99,
            hitches120, hitches60, polls_completed, peak_rss_mib, peak_rss_mib, cpu_percent);
        fclose(fj);
    }

    printf("[%s/%s] frames=%zu fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms work_p50=%.2fms hitches120=%d hitches60=%d polls=%d rss=%.1fMiB cpu=%.1f%%\n",
           platform, stack_name, n, fps, p50, p95, p99, w50,
           hitches120, hitches60, polls_completed, peak_rss_mib, cpu_percent);
    fflush(stdout);

    free(sdt);
    free(swk);
    return 0;
}
