#include "SMCBridge.h"

#include <mach/mach.h>
#include <string.h>

/* Pull IOKit into the final link from this object. Package.swift is owned by other branches. */
__asm__(".linker_option \"-framework\"\n\t.linker_option \"IOKit\"");

/* SMCKit natural layout. Do not pack. Command 6 writes keys and is never sent. */
typedef struct {
    uint8_t major, minor, build, reserved;
    uint16_t release;
} SMCKeyData_vers_t;

typedef struct {
    uint16_t version, length;
    uint32_t cpuPLimit, gpuPLimit, memPLimit;
} SMCKeyData_pLimitData_t;

typedef struct {
    uint32_t dataSize, dataType;
    uint8_t dataAttributes;
} SMCKeyData_keyInfo_t;

typedef struct {
    uint32_t key;
    SMCKeyData_vers_t vers;
    SMCKeyData_pLimitData_t pLimitData;
    SMCKeyData_keyInfo_t keyInfo;
    uint8_t result, status, data8;
    uint32_t data32;
    uint8_t bytes[32];
} SMCKeyData_t;

_Static_assert(sizeof(SMCKeyData_t) == 80, "SMCKeyData_t must stay the 80-byte SMCKit layout");

enum {
    SMCCallSelector = 2,
    SMCCommandReadBytes = 5,
    SMCCommandKeyAtIndex = 8,
    SMCCommandKeyInfo = 9
};

static uint32_t smc_key_code(const char key[4]) {
    return ((uint32_t)(uint8_t)key[0] << 24) | ((uint32_t)(uint8_t)key[1] << 16) |
           ((uint32_t)(uint8_t)key[2] << 8) | (uint32_t)(uint8_t)key[3];
}

static void smc_code_to_string(uint32_t code, char out[5]) {
    out[0] = (char)((code >> 24) & 0xff);
    out[1] = (char)((code >> 16) & 0xff);
    out[2] = (char)((code >> 8) & 0xff);
    out[3] = (char)(code & 0xff);
    out[4] = '\0';
}

static int smc_call(io_connect_t connect, const SMCKeyData_t *input, SMCKeyData_t *output) {
    size_t output_size = sizeof(*output);
    return IOConnectCallStructMethod(connect, SMCCallSelector, input, sizeof(*input), output, &output_size);
}

int SMCBridgeOpen(SMCBridgeConnection *out_connection) {
    io_iterator_t iterator = IO_OBJECT_NULL;
    io_service_t service = IO_OBJECT_NULL;
    io_connect_t connect = IO_OBJECT_NULL;
    kern_return_t kr;

    if (out_connection == NULL) {
        return -1;
    }
    out_connection->connect = IO_OBJECT_NULL;

    kr = IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("AppleSMC"), &iterator);
    if (kr != KERN_SUCCESS) {
        return kr;
    }

    service = IOIteratorNext(iterator);
    IOObjectRelease(iterator);
    if (service == IO_OBJECT_NULL) {
        return kIOReturnNotFound;
    }

    kr = IOServiceOpen(service, mach_task_self(), 0, &connect);
    IOObjectRelease(service);
    if (kr != KERN_SUCCESS) {
        return kr;
    }

    out_connection->connect = connect;
    return 0;
}

int SMCBridgeClose(SMCBridgeConnection *connection) {
    kern_return_t kr;

    if (connection == NULL) {
        return -1;
    }
    if (connection->connect == IO_OBJECT_NULL) {
        return 0;
    }

    kr = IOServiceClose(connection->connect);
    connection->connect = IO_OBJECT_NULL;
    return kr;
}

int SMCBridgeReadKey(SMCBridgeConnection *connection, const char key[4], char dataType[5], uint8_t *out_bytes,
                     uint32_t *out_size) {
    SMCKeyData_t input;
    SMCKeyData_t output;
    uint32_t data_size;
    uint32_t data_type;
    int rc;

    if (connection == NULL || connection->connect == IO_OBJECT_NULL || key == NULL || dataType == NULL ||
        out_bytes == NULL || out_size == NULL) {
        return -1;
    }

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.key = smc_key_code(key);
    input.data8 = SMCCommandKeyInfo;

    rc = smc_call(connection->connect, &input, &output);
    if (rc != KERN_SUCCESS) {
        return rc;
    }

    data_size = output.keyInfo.dataSize;
    data_type = output.keyInfo.dataType;
    if (data_size > sizeof(output.bytes)) {
        data_size = (uint32_t)sizeof(output.bytes);
    }

    input.keyInfo.dataSize = data_size;
    input.data8 = SMCCommandReadBytes;
    memset(&output, 0, sizeof(output));

    rc = smc_call(connection->connect, &input, &output);
    if (rc != KERN_SUCCESS) {
        return rc;
    }

    smc_code_to_string(data_type, dataType);
    memcpy(out_bytes, output.bytes, data_size);
    *out_size = data_size;
    return 0;
}

int SMCBridgeReadKnownKey(SMCBridgeConnection *connection, const char key[4], uint32_t size, uint8_t *out_bytes) {
    SMCKeyData_t input;
    SMCKeyData_t output;
    int rc;

    if (connection == NULL || connection->connect == IO_OBJECT_NULL || key == NULL || out_bytes == NULL ||
        size == 0 || size > sizeof(output.bytes)) {
        return -1;
    }

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.key = smc_key_code(key);
    input.keyInfo.dataSize = size;
    input.data8 = SMCCommandReadBytes;

    rc = smc_call(connection->connect, &input, &output);
    if (rc != KERN_SUCCESS) {
        return rc;
    }

    memcpy(out_bytes, output.bytes, size);
    return 0;
}

int SMCBridgeKeyCount(SMCBridgeConnection *connection, uint32_t *out_count) {
    char data_type[5];
    uint8_t bytes[32];
    uint32_t size = 0;
    int rc;

    if (out_count == NULL) {
        return -1;
    }

    rc = SMCBridgeReadKey(connection, "#KEY", data_type, bytes, &size);
    if (rc != 0) {
        return rc;
    }
    if (size < 4) {
        return -1;
    }

    *out_count = ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) | ((uint32_t)bytes[2] << 8) |
                 (uint32_t)bytes[3];
    return 0;
}

int SMCBridgeKeyAtIndex(SMCBridgeConnection *connection, uint32_t index, char key[5]) {
    SMCKeyData_t input;
    SMCKeyData_t output;
    int rc;

    if (connection == NULL || connection->connect == IO_OBJECT_NULL || key == NULL) {
        return -1;
    }

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));
    input.data8 = SMCCommandKeyAtIndex;
    input.data32 = index;

    rc = smc_call(connection->connect, &input, &output);
    if (rc != KERN_SUCCESS) {
        return rc;
    }

    smc_code_to_string(output.key, key);
    return 0;
}
