#include <IOKit/IOKitLib.h>
#include <stdint.h>

typedef struct SMCBridgeConnection {
    io_connect_t connect;
} SMCBridgeConnection;

int SMCBridgeOpen(SMCBridgeConnection *out_connection);
int SMCBridgeClose(SMCBridgeConnection *connection);
int SMCBridgeReadKey(SMCBridgeConnection *connection, const char key[4],
                     char dataType[5], uint8_t *out_bytes, uint32_t *out_size);
/* Reads a key whose size is already known from SMCBridgeReadKey, skipping the key-info call. */
int SMCBridgeReadKnownKey(SMCBridgeConnection *connection, const char key[4], uint32_t size, uint8_t *out_bytes);
int SMCBridgeKeyCount(SMCBridgeConnection *connection, uint32_t *out_count);
int SMCBridgeKeyAtIndex(SMCBridgeConnection *connection, uint32_t index, char key[5]);
