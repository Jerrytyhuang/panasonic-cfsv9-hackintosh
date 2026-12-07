// SPDX-License-Identifier: BSD-3-Clause
// Copyright (c) 2026, Jerrytyhuang
//
// fanctl: command-line control for PanaFanControl.kext (CF-SV9). CircleScroll's Fan menu does the same.
//   fanctl                 show state
//   fanctl auto            fan back to EC automatic
//   fanctl <20-100>        fixed fan level in %
//   fanctl curve 0|1       fan curve (0 = standard, 1 = quiet)
//   fanctl limit 0|1       CPU power limit (1 = on, firmware default; 0 = off)
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static long prop(io_service_t s, const char *key) {
	CFStringRef k = CFStringCreateWithCString(NULL, key, kCFStringEncodingUTF8);
	CFTypeRef v = IORegistryEntryCreateCFProperty(s, k, NULL, 0);
	CFRelease(k);
	long out = -1;
	if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberLongType, &out);
	if (v) CFRelease(v);
	return out;
}

static int set(io_service_t s, const char *key, int value) {
	CFStringRef k = CFStringCreateWithCString(NULL, key, kCFStringEncodingUTF8);
	CFNumberRef n = CFNumberCreate(NULL, kCFNumberIntType, &value);
	CFDictionaryRef d = CFDictionaryCreate(NULL, (const void **)&k, (const void **)&n, 1,
	                                       &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
	kern_return_t r = IORegistryEntrySetCFProperties(s, d);
	CFRelease(d); CFRelease(n); CFRelease(k);
	if (r != KERN_SUCCESS) { fprintf(stderr, "failed: %s=%d (0x%x)\n", key, value, r); return 1; }
	return 0;
}

static void show(io_service_t s) {
	long level = prop(s, "FanLevel"), curve = prop(s, "FanCurve"), lim = prop(s, "PowerLimit");
	if (level == 0) printf("fan:         automatic (EC)\n"); else printf("fan:         fixed %ld%%\n", level);
	printf("fan curve:   %s\n", curve == 0 ? "0 standard" : curve == 1 ? "1 quiet" : "?");
	printf("power limit: %s\n", lim == 1 ? "on (default)" : lim == 0 ? "off" : "?");
}

int main(int argc, char **argv) {
	io_service_t s = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("PanaFanControl"));
	if (!s) { fprintf(stderr, "PanaFanControl.kext is not loaded\n"); return 1; }
	int rc = 0;
	if (argc == 1) { show(s); }
	else if (!strcmp(argv[1], "auto")) rc = set(s, "FanLevel", 0);
	else if (!strcmp(argv[1], "curve") && argc == 3) rc = set(s, "FanCurve", atoi(argv[2]));
	else if (!strcmp(argv[1], "limit") && argc == 3) rc = set(s, "PowerLimit", atoi(argv[2]));
	else if (argv[1][0] >= '0' && argv[1][0] <= '9') rc = set(s, "FanLevel", atoi(argv[1]));
	else { fprintf(stderr, "usage: fanctl [auto | 20-100 | curve 0|1 | limit 0|1]\n"); rc = 2; }
	if (argc > 1 && rc == 0) show(s);
	IOObjectRelease(s);
	return rc;
}
