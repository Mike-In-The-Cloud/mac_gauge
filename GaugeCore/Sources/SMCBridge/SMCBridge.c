#include "SMCBridge.h"

int SMCBridgeOpen(SMCBridgeConnection *out_connection) {
    (void)out_connection;
    return -1;
}

int SMCBridgeClose(SMCBridgeConnection *connection) {
    (void)connection;
    return -1;
}

int SMCBridgeReadKey(SMCBridgeConnection *connection, const char key[4],
                     char dataType[5], uint8_t *out_bytes, uint32_t *out_size) {
    (void)connection;
    (void)key;
    (void)dataType;
    (void)out_bytes;
    (void)out_size;
    return -1;
}

int SMCBridgeKeyCount(SMCBridgeConnection *connection, uint32_t *out_count) {
    (void)connection;
    (void)out_count;
    return -1;
}

int SMCBridgeKeyAtIndex(SMCBridgeConnection *connection, uint32_t index, char key[5]) {
    (void)connection;
    (void)index;
    (void)key;
    return -1;
}
