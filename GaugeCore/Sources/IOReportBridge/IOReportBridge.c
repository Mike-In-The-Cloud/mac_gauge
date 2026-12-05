#include "IOReportBridge.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <stdlib.h>
#include <string.h>

/* Pull libIOReport into any final link that includes this object. */
__asm__(".linker_option \"-lIOReport\"");
__asm__(".linker_option \"-framework\"\n\t.linker_option \"CoreFoundation\"");
__asm__(".linker_option \"-framework\"\n\t.linker_option \"IOKit\"");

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
extern CFStringRef IOReportChannelGetGroup(CFDictionaryRef channel);
extern CFStringRef IOReportChannelGetUnitLabel(CFDictionaryRef channel);
extern int64_t IOReportSimpleGetIntegerValue(CFDictionaryRef channel, int32_t index);

struct IOReportBridgeHandle {
    IOReportSubscriptionRef subscription;
    CFMutableDictionaryRef subscribed;
    CFDictionaryRef previous;
};

int IOReportBridgeCLPCDriver(char *bundle, int32_t bundle_size, uint64_t *out_registry_id) {
    if (bundle == NULL || bundle_size <= 0 || out_registry_id == NULL) {
        return IOReportBridgeUnavailable;
    }
    bundle[0] = '\0';
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleCLPC"));
    if (service == IO_OBJECT_NULL) {
        return IOReportBridgeUnavailable;
    }
    int status = IOReportBridgeUnavailable;
    CFTypeRef identifier =
        IORegistryEntryCreateCFProperty(service, CFSTR("CFBundleIdentifier"), kCFAllocatorDefault, 0);
    if (identifier != NULL) {
        if (CFGetTypeID(identifier) == CFStringGetTypeID() &&
            CFStringGetCString(identifier, bundle, bundle_size, kCFStringEncodingUTF8) &&
            IORegistryEntryGetRegistryEntryID(service, out_registry_id) == KERN_SUCCESS) {
            status = IOReportBridgeOK;
        }
        CFRelease(identifier);
    }
    IOObjectRelease(service);
    return status;
}

static void set_number(CFMutableDictionaryRef dictionary, CFStringRef key, int64_t value) {
    CFNumberRef number = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &value);
    CFDictionarySetValue(dictionary, key, number);
    CFRelease(number);
}

/* IOReportTypes.h: simple integer format, power category, one element; unit nJ. */
static CFMutableDictionaryRef clpc_channel(uint64_t driver, const IOReportBridgeCLPCChannel *source) {
    const int64_t channel_type = 1 | (2LL << 16) | (1LL << 32);
    const int64_t unit_nj = (3LL << 56) | (118LL << 32);

    int64_t id = (int64_t)source->report_id;
    CFNumberRef id_number = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &id);
    CFNumberRef type_number = CFNumberCreate(kCFAllocatorDefault, kCFNumberSInt64Type, &channel_type);
    CFStringRef name = CFStringCreateWithCString(kCFAllocatorDefault, source->name, kCFStringEncodingUTF8);
    const void *legend_values[] = {id_number, type_number, name};
    CFArrayRef legend = CFArrayCreate(kCFAllocatorDefault, legend_values, 3, &kCFTypeArrayCallBacks);
    CFRelease(id_number);
    CFRelease(type_number);
    CFRelease(name);

    CFMutableDictionaryRef info = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks,
                                                            &kCFTypeDictionaryValueCallBacks);
    set_number(info, CFSTR("IOReportChannelUnit"), unit_nj);

    /* Mutable: IOReport caches derived fields in the channel dictionary. */
    CFMutableDictionaryRef channel = CFDictionaryCreateMutable(
        kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    set_number(channel, CFSTR("DriverID"), (int64_t)driver);
    CFDictionarySetValue(channel, CFSTR("DriverName"), CFSTR("AppleCLPC"));
    CFDictionarySetValue(channel, CFSTR("IOReportGroupName"), CFSTR("CLPC"));
    CFDictionarySetValue(channel, CFSTR("IOReportSubGroupName"), CFSTR("Energy Counters"));
    CFDictionarySetValue(channel, CFSTR("IOReportChannelInfo"), info);
    CFDictionarySetValue(channel, CFSTR("LegendChannel"), legend);
    CFRelease(info);
    CFRelease(legend);
    return channel;
}

/* The CLPC channels, or the "Energy Model" group when there are none. Sampling the whole
   Energy Model group costs several milliseconds of CPU, and CLPC replaces it where present. */
static CFMutableDictionaryRef desired_channels(uint64_t clpc_driver, const IOReportBridgeCLPCChannel *clpc,
                                               int32_t clpc_count) {
    CFDictionaryRef energy =
        clpc_count > 0 ? NULL : IOReportCopyChannelsInGroup(CFSTR("Energy Model"), NULL, 0, 0, 0);
    CFMutableDictionaryRef desired =
        energy != NULL
            ? CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, energy)
            : CFDictionaryCreateMutable(kCFAllocatorDefault, 0, &kCFTypeDictionaryKeyCallBacks,
                                        &kCFTypeDictionaryValueCallBacks);
    if (energy != NULL) {
        CFRelease(energy);
    }
    if (desired == NULL) {
        return NULL;
    }

    CFArrayRef existing = CFDictionaryGetValue(desired, CFSTR("IOReportChannels"));
    CFMutableArrayRef items =
        existing != NULL && CFGetTypeID(existing) == CFArrayGetTypeID()
            ? CFArrayCreateMutableCopy(kCFAllocatorDefault, 0, existing)
            : CFArrayCreateMutable(kCFAllocatorDefault, 0, &kCFTypeArrayCallBacks);
    for (int32_t index = 0; clpc != NULL && index < clpc_count; index++) {
        CFMutableDictionaryRef channel = clpc_channel(clpc_driver, &clpc[index]);
        CFArrayAppendValue(items, channel);
        CFRelease(channel);
    }
    CFIndex count = CFArrayGetCount(items);
    CFDictionarySetValue(desired, CFSTR("IOReportChannels"), items);
    CFRelease(items);
    if (count == 0) {
        CFRelease(desired);
        return NULL;
    }
    return desired;
}

IOReportBridgeHandle *IOReportBridgeOpen(uint64_t clpc_driver, const IOReportBridgeCLPCChannel *clpc,
                                         int32_t clpc_count) {
    CFMutableDictionaryRef desired = desired_channels(clpc_driver, clpc, clpc_count);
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
            copy_string(IOReportChannelGetGroup(item), entry->group, sizeof(entry->group));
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
