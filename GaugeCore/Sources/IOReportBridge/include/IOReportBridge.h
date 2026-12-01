#include <stdint.h>

typedef struct IOReportBridgeHandle IOReportBridgeHandle;

/* One "Energy Model" channel. `value` is the raw integer in `unit` (e.g. "mJ"). */
typedef struct IOReportBridgeChannel {
    char name[64];
    char unit[16];
    int64_t value;
} IOReportBridgeChannel;

enum {
    IOReportBridgeOK = 0,
    IOReportBridgeBaseline = 1,
    IOReportBridgeUnavailable = -1,
    IOReportBridgeSampleFailed = -2
};

/* Subscribes to the "Energy Model" group. Returns NULL when IOReport is unavailable. */
IOReportBridgeHandle *IOReportBridgeOpen(void);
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
