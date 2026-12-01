#include <stdint.h>

typedef struct IOReportBridgeHandle IOReportBridgeHandle;

/* One subscribed channel. `group` is "Energy Model" or "CLPC"; `value` is the raw integer in
   `unit` (e.g. "mJ"). */
typedef struct IOReportBridgeChannel {
    char group[16];
    char name[64];
    char unit[16];
    int64_t value;
} IOReportBridgeChannel;

/* A hidden AppleCLPC energy report, in nJ. `report_id` is `(table index << 32) | key`. */
typedef struct IOReportBridgeCLPCChannel {
    uint64_t report_id;
    char name[32];
} IOReportBridgeCLPCChannel;

enum {
    IOReportBridgeOK = 0,
    IOReportBridgeBaseline = 1,
    IOReportBridgeUnavailable = -1,
    IOReportBridgeSampleFailed = -2
};

/* Finds the AppleCLPC service. Writes its CFBundleIdentifier and registry entry ID.
   Returns IOReportBridgeOK, or IOReportBridgeUnavailable when there is none. */
int IOReportBridgeCLPCDriver(char *bundle, int32_t bundle_size, uint64_t *out_registry_id);

/* Subscribes to the "Energy Model" group plus `clpc_count` CLPC reports of driver `clpc_driver`.
   CLPC reports cannot be enumerated, so their channel descriptions are built here.
   Returns NULL when nothing could be subscribed. */
IOReportBridgeHandle *IOReportBridgeOpen(uint64_t clpc_driver, const IOReportBridgeCLPCChannel *clpc,
                                         int32_t clpc_count);
void IOReportBridgeClose(IOReportBridgeHandle *handle);

/* Forgets the previous sample so the next call to IOReportBridgeSample only takes a baseline. */
void IOReportBridgeResetBaseline(IOReportBridgeHandle *handle);

/* Lists subscribed channel names and units; `value` is 0. Writes at most `capacity` entries
   and stores the total count in `out_count`. */
int IOReportBridgeListChannels(IOReportBridgeHandle *handle, IOReportBridgeChannel *out,
                               int32_t capacity, int32_t *out_count);

/* Samples energy counters. Returns IOReportBridgeBaseline (no entries) when there is no previous
   sample, otherwise IOReportBridgeOK with the energy used by each channel since the previous call.
   Writes at most `capacity` entries and stores the total count in `out_count`. */
int IOReportBridgeSample(IOReportBridgeHandle *handle, IOReportBridgeChannel *out,
                         int32_t capacity, int32_t *out_count);
