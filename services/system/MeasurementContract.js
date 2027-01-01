// G5m1: canonical metric definitions. Catalog is descriptive; source support
// and calibration must be demonstrated by each producer. No sampling here.
var version = 1;
var metrics = {
    "cpu.thread.core": {unit:"percent",scope:"same-birth Linux thread",source:"/proc/PID/task/TID/stat: utime+stime",formula:"100 * deltaTicks / ticksPerSecond / elapsedSeconds",meaning:"Thread execution time relative to one logical CPU over the observed interval.",limit:"Tick quantization can slightly exceed 100%; retired or uncertain thread identity is unavailable."},
    "cpu.pressure": {unit:"percent",scope:"host or cgroup",source:"PSI cpu total microseconds",meaning:"Observed runnable resource-stall time; distinguish some/full.",limit:"Host CPU full is undefined, kernel compatibility zero is not a measured zero."},
    "cpu.process.core": {unit:"percent",scope:"process",source:"/proc/PID/stat: utime+stime",formula:"100 * deltaTicks / ticksPerSecond / elapsedSeconds",meaning:"Execution time relative to one logical CPU; can exceed 100%.",limit:"Counter resolution and actual observation window."},
    "cpu.process.host": {unit:"percent",scope:"process/host",source:"cpu.process.core + online logical CPUs",formula:"corePercent / onlineLogicalCpus",meaning:"Share of total host logical CPU time capacity.",limit:"Not affinity or cgroup quota capacity."},
    "cpu.process.lifetime": {unit:"percent",scope:"process lifetime",source:"ps %CPU",formula:"100 * cumulativeCpuSeconds / lifetimeSeconds",meaning:"Lifetime average, not a fresh interval rate."},
    "cpu.host.busy": {unit:"percent",scope:"host",source:"/proc/stat",formula:"100 * (deltaTotal - deltaIdleAndIowait) / deltaTotal",meaning:"Host busy time share; guest counters must not be counted twice."},
    "cpu.load": {unit:"tasks",scope:"host",source:"/proc/loadavg",meaning:"Runnable and uninterruptible tasks; not CPU utilization."},
    "cpu.frequency": {unit:"Hz",scope:"logical CPU",source:"cpufreq driver",meaning:"Reported clock frequency; driver semantics vary."},
    "memory.host.total": {unit:"bytes",scope:"host",source:"/proc/meminfo: MemTotal",meaning:"Usable physical memory recognized by Linux."},
    "memory.host.available": {unit:"bytes",scope:"host",source:"/proc/meminfo: MemAvailable",meaning:"Estimated memory available without swapping."},
    "memory.host.free": {unit:"bytes",scope:"host",source:"/proc/meminfo: MemFree",meaning:"Currently unused physical memory."},
    "memory.host.used": {unit:"bytes",scope:"host",source:"MemTotal - MemAvailable",formula:"totalBytes - availableBytes",meaning:"Memory not estimated available."},
    "memory.process.rss": {unit:"bytes",scope:"process",source:"/proc/PID/status: VmRSS",meaning:"Approximate resident mapped memory including shared pages.",limit:"Shared pages may be counted in several processes."},
    "memory.process.pss": {unit:"bytes",scope:"process",source:"/proc/PID/smaps_rollup: Pss",meaning:"Resident shared pages divided proportionally.",limit:"Demand only; may be denied."},
    "memory.process.uss": {unit:"bytes",scope:"process",source:"/proc/PID/smaps_rollup: Private_Clean + Private_Dirty",meaning:"Private resident pages under this accounting definition.",limit:"Demand only; huge-page accounting needs separate qualification."},
    "memory.process.vsz": {unit:"bytes",scope:"process",source:"/proc/PID/status: VmSize",meaning:"Virtual address space, not physical memory."},
    "memory.process.swap": {unit:"bytes",scope:"process",source:"/proc/PID/status: VmSwap",meaning:"Reported swapped anonymous private memory.",limit:"Does not include all shared-memory swap."},
    "memory.host.swap": {unit:"bytes",scope:"host",source:"/proc/meminfo: SwapTotal - SwapFree",meaning:"Allocated swap space, not necessarily physical disk."},
    "memory.pressure": {unit:"percent",scope:"host or cgroup",source:"PSI memory",meaning:"Time stalled by memory contention; distinguish some/full."},
    "io.process.storage.read": {unit:"bytes/second",scope:"process",source:"/proc/PID/io: read_bytes",meaning:"Storage-layer attributed reads per observed interval."},
    "io.process.storage.total": {unit:"bytes/second",scope:"process",source:"/proc/PID/io: read_bytes + write_bytes",formula:"deltaReadBytes + deltaWriteBytes over elapsed seconds",meaning:"Combined attributed storage-layer read and write throughput.",limit:"Not logical I/O or a physical device utilization percentage."},
    "io.process.storage.write": {unit:"bytes/second",scope:"process",source:"/proc/PID/io: write_bytes",meaning:"Storage-layer attributed writes per observed interval."},
    "io.device.throughput": {unit:"bytes/second",scope:"block device",source:"/proc/diskstats",meaning:"Device sector counters converted over actual elapsed time."},
    "io.device.iops": {unit:"operations/second",scope:"block device",source:"/proc/diskstats",meaning:"Completed operations per observed interval."},
    "io.device.latency": {unit:"milliseconds",scope:"block device",source:"/proc/diskstats",meaning:"Average reported request duration; not per-request distribution."},
    "io.device.activity": {unit:"percent",scope:"block device",source:"/proc/diskstats",meaning:"Reported busy time per interval; not saturation."},
    "storage.used": {unit:"bytes",scope:"filesystem",source:"statvfs",meaning:"Filesystem used capacity, distinct from I/O."},
    "io.pressure": {unit:"percent",scope:"host or cgroup",source:"PSI io",meaning:"Time stalled by I/O contention."},
    "network.throughput": {unit:"bytes/second",scope:"interface",source:"/proc/net/dev",meaning:"Interface byte counter delta per actual interval."},
    "temperature": {unit:"Celsius",scope:"sensor",source:"hwmon or thermal driver",meaning:"Sensor temperature; not direct process attribution."},
    "fan.speed": {unit:"RPM",scope:"fan",source:"hwmon fan input",meaning:"Reported rotational speed; PWM is a separate metric."},
    "hunter.combined": {unit:"score",scope:"process",source:"versioned Hunter formula",meaning:"Derived ranking score, not a physical unit."}
};
// Quality and freshness are orthogonal: a derived estimate can also be stale.
var qualities = ["observed","derived","estimated","warming","unavailable"];
var freshnessStates = ["fresh","stale","unknown"];
function nonnegative(n) { return typeof n==="number" && Number.isFinite(n) && n>=0; }
function corePercent(deltaTicks,ticksPerSecond,elapsedMs) {
    if(!nonnegative(deltaTicks)||!Number.isSafeInteger(deltaTicks)
        ||!nonnegative(ticksPerSecond)||ticksPerSecond===0
        ||!nonnegative(elapsedMs)||elapsedMs===0) return null;
    const value=100*deltaTicks/ticksPerSecond/(elapsedMs/1000);
    return nonnegative(value)?value:null;
}
function hostPercent(core,onlineLogicalCpus) {
    return nonnegative(core)&&Number.isSafeInteger(onlineLogicalCpus)&&onlineLogicalCpus>0
        ?core/onlineLogicalCpus:null;
}
function bytesFromKiB(kib) {
    return Number.isSafeInteger(kib)&&kib>=0&&Number.isSafeInteger(kib*1024)?kib*1024:null;
}
// Resolve a display-only ceiling. A numeric request is fixed; null or
// "auto" derives a readable 1/2/5 × 10^n ceiling from finite observations.
// This never modifies samples or policy inputs.
function resolveDisplayCeiling(values, requestedCeiling, minimumCeiling) {
    if (requestedCeiling !== null && requestedCeiling !== undefined
            && requestedCeiling !== "auto")
        return Number.isFinite(requestedCeiling) && requestedCeiling > 0
            ? requestedCeiling : null;
    if (!Array.isArray(values)) return null;
    const floor = Number.isFinite(minimumCeiling) && minimumCeiling > 0
        ? minimumCeiling : 1;
    let maximum = null;
    for (const observation of values) {
        // G5m2a readers return timestamped records; legacy callers may still
        // provide numeric arrays. In either case only the measured value sets
        // the display range. Timestamp placement remains the renderer's job.
        const value = typeof observation === "number" ? observation
            : observation && typeof observation === "object" ? observation.value : null;
        if (nonnegative(value) && (maximum === null || value > maximum))
            maximum = value;
    }
    if (maximum === null) return null;
    const target = Math.max(maximum, floor);
    const magnitude = Math.pow(10, Math.floor(Math.log10(target)));
    const normalized = target / magnitude;
    const step = normalized <= 1 ? 1 : normalized <= 2 ? 2
        : normalized <= 5 ? 5 : 10;
    const ceiling = step * magnitude;
    return Number.isFinite(ceiling) && ceiling > 0 ? Math.max(floor, ceiling) : null;
}
function displayFraction(value,ceiling) {
    if(!nonnegative(value)||!nonnegative(ceiling)||ceiling===0) return null;
    return {fraction:Math.min(1,value/ceiling),overflow:value>ceiling,value:value};
}
