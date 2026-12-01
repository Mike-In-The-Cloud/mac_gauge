#include <IOKit/IOKitLib.h>
#include <stdint.h>

typedef struct SMCBridgeConnection {
    io_connect_t connect;
} SMCBridgeConnection;

int SMCBridgeOpen(SMCBridgeConnection *out_connection);
int SMCBridgeClose(SMCBridgeConnection *connection);
int SMCBridgeReadKey(SMCBridgeConnection *connection, const char key[4],
                     char dataType[5], uint8_t *out_bytes, uint32_t *out_size);
int SMCBridgeKeyCount(SMCBridgeConnection *connection, uint32_t *out_count);
int SMCBridgeKeyAtIndex(SMCBridgeConnection *connection, uint32_t index, char key[5]);
