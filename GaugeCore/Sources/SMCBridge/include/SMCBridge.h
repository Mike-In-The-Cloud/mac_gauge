#ifndef SMCBridge_h
#define SMCBridge_h

#include <stdint.h>

/// Placeholder SMC bridge. Real open/read/close land in a later milestone.
typedef struct SMCBridgeConnection {
    int unused;
} SMCBridgeConnection;

/// Returns 0 on success. Stub always fails with -1 until implemented.
int SMCBridgeOpen(SMCBridgeConnection *out_connection);

/// Stub: always returns -1.
int SMCBridgeClose(SMCBridgeConnection *connection);

#endif /* SMCBridge_h */
