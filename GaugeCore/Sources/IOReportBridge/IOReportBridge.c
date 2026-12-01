#include "IOReportBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <stdlib.h>
#include <string.h>

/* Pull libIOReport into any final link that includes this object. */
__asm__(".linker_option \"-lIOReport\"");
__asm__(".linker_option \"-framework\"\n\t.linker_option \"CoreFoundation\"");

/* Private libIOReport API. No public header ships with the SDK. */
typedef CFTypeRef IOReportSubscriptionRef;

extern CFDictionaryRef IOReportCopyChannelsInGroup(CFStringRef group, CFStringRef subgroup,
                                                   uint64_t a, uint64_t b, uint64_t c);
extern IOReportSubscriptionRef IOReportCreateSubscription(void *a, CFMutableDictionaryRef desired,
                                                          CFMutableDictionaryRef *subscribed,
                                                          uint64_t channel_id, CFTypeRef b);
extern CFDictionaryRef IOReportCreateSamples(IOReportSubscriptionRef subscription,
                                             CFMutableDictionaryRef subscribed, CFTypeRef a);
extern CFDictionaryRef IOReportCreateSamplesDelta(CFDictionaryRef previous, CFDictionaryRef current,
                                                  CFTypeRef a);
extern CFStringRef IOReportChannelGetChannelName(CFDictionaryRef channel);
extern CFStringRef IOReportChannelGetUnitLabel(CFDictionaryRef channel);
extern int64_t IOReportSimpleGetIntegerValue(CFDictionaryRef channel, int32_t index);

struct IOReportBridgeHandle {
    IOReportSubscriptionRef subscription;
    CFMutableDictionaryRef subscribed;
    CFDictionaryRef previous;
};

IOReportBridgeHandle *IOReportBridgeOpen(void) {
    CFDictionaryRef channels = IOReportCopyChannelsInGroup(CFSTR("Energy Model"), NULL, 0, 0, 0);
    if (channels == NULL) {
        return NULL;
    }
    CFMutableDictionaryRef desired =
        CFDictionaryCreateMutableCopy(kCFAllocatorDefault, CFDictionaryGetCount(channels), channels);
    CFRelease(channels);
    if (desired == NULL) {
        return NULL;
    }

    CFMutableDictionaryRef subscribed = NULL;
    IOReportSubscriptionRef subscription = IOReportCreateSubscription(NULL, desired, &subscribed, 0, NULL);
    CFRelease(desired);
    if (subscription == NULL || subscribed == NULL) {
        if (subscription != NULL) {
            CFRelease(subscription);
        }
        if (subscribed != NULL) {
            CFRelease(subscribed);
        }
        return NULL;
    }

    IOReportBridgeHandle *handle = calloc(1, sizeof(*handle));
    if (handle == NULL) {
        CFRelease(subscription);
        CFRelease(subscribed);
        return NULL;
    }
    handle->subscription = subscription;
    handle->subscribed = subscribed;
    return handle;
}

void IOReportBridgeResetBaseline(IOReportBridgeHandle *handle) {
    if (handle != NULL && handle->previous != NULL) {
        CFRelease(handle->previous);
        handle->previous = NULL;
    }
}

void IOReportBridgeClose(IOReportBridgeHandle *handle) {
    if (handle == NULL) {
        return;
    }
    IOReportBridgeResetBaseline(handle);
    CFRelease(handle->subscribed);
    CFRelease(handle->subscription);
    free(handle);
}

static void copy_string(CFStringRef string, char *out, size_t size) {
    out[0] = '\0';
    if (string != NULL && !CFStringGetCString(string, out, (CFIndex)size, kCFStringEncodingUTF8)) {
        out[0] = '\0';
    }
}

/* Fills entries from a samples dictionary's "IOReportChannels" array. */
static void fill_channels(CFDictionaryRef samples, int with_values, IOReportBridgeChannel *out,
                          int32_t capacity, int32_t *out_count) {
    *out_count = 0;
    CFArrayRef items = CFDictionaryGetValue(samples, CFSTR("IOReportChannels"));
    if (items == NULL || CFGetTypeID(items) != CFArrayGetTypeID()) {
        return;
    }
    CFIndex count = CFArrayGetCount(items);
    int32_t written = 0;
    for (CFIndex index = 0; index < count; index++) {
        CFDictionaryRef item = CFArrayGetValueAtIndex(items, index);
        if (item == NULL || CFGetTypeID(item) != CFDictionaryGetTypeID()) {
            continue;
        }
        if (written < capacity && out != NULL) {
            IOReportBridgeChannel *entry = &out[written];
            copy_string(IOReportChannelGetChannelName(item), entry->name, sizeof(entry->name));
            copy_string(IOReportChannelGetUnitLabel(item), entry->unit, sizeof(entry->unit));
            entry->value = with_values ? IOReportSimpleGetIntegerValue(item, 0) : 0;
        }
        written++;
    }
    *out_count = written;
}

int IOReportBridgeListChannels(IOReportBridgeHandle *handle, IOReportBridgeChannel *out,
                               int32_t capacity, int32_t *out_count) {
    if (handle == NULL || out_count == NULL) {
        return IOReportBridgeUnavailable;
    }
    fill_channels(handle->subscribed, 0, out, capacity, out_count);
    return IOReportBridgeOK;
}

int IOReportBridgeSample(IOReportBridgeHandle *handle, IOReportBridgeChannel *out,
                         int32_t capacity, int32_t *out_count) {
    if (handle == NULL || out_count == NULL) {
        return IOReportBridgeUnavailable;
    }
    *out_count = 0;
    CFDictionaryRef current = IOReportCreateSamples(handle->subscription, handle->subscribed, NULL);
    if (current == NULL) {
        return IOReportBridgeSampleFailed;
    }

    CFDictionaryRef previous = handle->previous;
    handle->previous = current;
    if (previous == NULL) {
        return IOReportBridgeBaseline;
    }

    CFDictionaryRef delta = IOReportCreateSamplesDelta(previous, current, NULL);
    CFRelease(previous);
    if (delta == NULL) {
        return IOReportBridgeSampleFailed;
    }
    fill_channels(delta, 1, out, capacity, out_count);
    CFRelease(delta);
    return IOReportBridgeOK;
}
