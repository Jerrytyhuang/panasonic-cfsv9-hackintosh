// SPDX-License-Identifier: BSD-3-Clause
// Copyright (c) 2026, Jerrytyhuang
//
// CircleScroll — circular scrolling for the round touchpad of Panasonic Let's note (CF-SV9).
//
// Put one finger on the OUTER RING of the touchpad and move it around the circle:
//   clockwise = scroll down, counter-clockwise = scroll up (menu: 反向 to invert).
// The centre of the pad still moves the pointer, two-finger scrolling keeps working.
//
// Needs real multitouch data: VoodooRMI (RMII2C) + VoodooInput must be loaded so the pad shows up
// as an Apple multitouch device. The menu bar fan icon shows "?" when no multitouch device is found and
// "!" while Accessibility permission is missing.
//
// Bluetooth: the CF-SV9's Intel AX201 Bluetooth loses power in S3 and re-enumerates on every wake;
// on macOS 15 bluetoothd then often crash-loops until reboot. CircleScroll turns Bluetooth off right
// before sleep and back on a few seconds after a full wake (menu item, on by default).
//
// Fan: with PanaFanControl.kext (this project's EFI) the menu sets the fan through the firmware's own
// ACPI methods: automatic (EC) or a fixed level, the alternate (quiet) fan curve, and the CPU power
// limit. Nothing is sent while the settings are at their defaults. The kext returns the fan to
// automatic before sleep; CircleScroll applies the saved settings again after wake and returns the
// fan to automatic when it quits.
//
// Build: sh build.sh   (needs Command Line Tools: xcode-select --install)

#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <dlfcn.h>
#import <math.h>
#import <stdatomic.h>
#import <IOKit/pwr_mgt/IOPMLib.h>
#import <IOKit/IOMessage.h>
#import <sys/sysctl.h>
#import <sys/time.h>

// ------------------------------------------------------------------ MultitouchSupport (private)
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint position, velocity; } MTVector;
typedef struct {
    int frame;
    double timestamp;
    int identifier;
    int state;          // 3 = make touch, 4 = touching, 5 = break touch, 7 = out of range
    int fingerId;
    int handId;
    MTVector normalized; // 0..1, origin bottom-left
    float size;
    int zero1;
    float angle, majorAxis, minorAxis;
    MTVector mm;
    int zero2[2];
    float unk2;
} MTTouch;

typedef void *MTDeviceRef;
typedef int (*MTContactCallback)(MTDeviceRef, MTTouch *, int, double, int);

static CFArrayRef (*pMTDeviceCreateList)(void);
static void (*pMTRegisterContactFrameCallback)(MTDeviceRef, MTContactCallback);
static void (*pMTUnregisterContactFrameCallback)(MTDeviceRef, MTContactCallback);
static void (*pMTDeviceStart)(MTDeviceRef, int);
static void (*pMTDeviceStop)(MTDeviceRef);
static Boolean (*pMTDeviceIsBuiltIn)(MTDeviceRef);
static io_service_t (*pMTDeviceGetService)(MTDeviceRef);

static BOOL loadMultitouch(void) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW);
    if (!h) return NO;
    pMTDeviceCreateList = dlsym(h, "MTDeviceCreateList");
    pMTRegisterContactFrameCallback = dlsym(h, "MTRegisterContactFrameCallback");
    pMTUnregisterContactFrameCallback = dlsym(h, "MTUnregisterContactFrameCallback");
    pMTDeviceStart = dlsym(h, "MTDeviceStart");
    pMTDeviceStop = dlsym(h, "MTDeviceStop");
    pMTDeviceIsBuiltIn = dlsym(h, "MTDeviceIsBuiltIn");
    pMTDeviceGetService = dlsym(h, "MTDeviceGetService");
    return pMTDeviceCreateList && pMTRegisterContactFrameCallback && pMTDeviceStart;
}

// ------------------------------------------------------------------ settings (read from MT thread)
static _Atomic bool gEnabled = true;
static _Atomic bool gReverse = false;
static _Atomic float gPixelsPerDegree = 3.0f; // sensitivity
static _Atomic float gRingWidth = 0.28f;      // fraction of radius counted as "outer ring"

// ------------------------------------------------------------------ log (~/Library/Logs/CircleScroll.log)
static void csLog(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void csLog(NSString *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    static NSDateFormatter *df; static NSString *path;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        df = [NSDateFormatter new]; df.dateFormat = @"yyyy-MM-dd HH:mm:ss.SSS";
        path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/CircleScroll.log"];
        NSDictionary *a = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
        if (a.fileSize > 512 * 1024) [NSFileManager.defaultManager removeItemAtPath:path error:nil];
    });
    NSString *line = [NSString stringWithFormat:@"%@ %@\n", [df stringFromDate:NSDate.date], msg];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
    if (!fh) { [line writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:nil]; return; }
    [fh seekToEndOfFile]; [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]]; [fh closeFile];
}

// ------------------------------------------------------------------ gesture state
// MT callback thread owns these; gHold / gEngaged are also read by the event tap (main thread).
static _Atomic bool gHold = false;    // finger touched the ring: hold back pointer motion
static _Atomic bool gEngaged = false; // rotation recognised: scrolling, pointer motion is discarded
static bool gInTouch = false;     // a single-finger touch is in progress
static bool gCandidate = false;   // that touch started on the ring and may still become a circle
static double gLastAngle = 0;
static double gArmDegrees = 0;    // rotation accumulated before engaging
static double gPixelRemainder = 0;
static double gStatDegrees = 0, gStatPixels = 0;
static const double kEngageDegrees = 8.0;
static const int64_t kOurEventTag = 0x43534352; // 'CSCR', marks our synthetic scroll events

static CGPoint currentCursor(void) {
    CGEventRef e = CGEventCreate(NULL);
    CGPoint p = e ? CGEventGetLocation(e) : CGPointZero;
    if (e) CFRelease(e);
    return p;
}

// ---- pointer hold (main thread only)
// While the finger is on the ring, pointer-move events are dropped at the HID event tap (before the
// WindowServer moves the cursor) and their deltas are kept. If the touch turns out to be a circle, the
// deltas are thrown away, so the cursor never moves. If not (finger slid inward / short edge touch),
// the cursor is moved by the held delta so ordinary pointing from the edge still works.
static CGPoint gHoldPos;          // cursor position when the hold began
static double gHeldDX = 0, gHeldDY = 0;
static long gDropped = 0, gWarps = 0;
static long gSeenScroll = 0;      // our scroll events observed at the annotated-session level (diagnostic)
static pid_t gSeenPid = 0;        // app they were routed to
static BOOL gHoldReady = NO;      // gHoldPos is valid for the current hold

static void holdBegin(CGPoint pos) { gHoldPos = pos; gHoldReady = YES; }

// On macOS 15 the trackpad moves the cursor before any event tap sees the event, so the motion cannot
// be blocked from user space: it can only be undone (warp back). To make that invisible the cursor is
// hidden while circling and shown again, at its original position, when the finger lifts.
// A background (accessory) app may only hide the cursor after setting "SetsCursorInBackground".
static BOOL gCursorHidden = NO;

static void allowBackgroundCursorControl(void) {
    typedef int CGSConnectionID;
    CGSConnectionID (*mainConn)(void) = dlsym(RTLD_DEFAULT, "_CGSDefaultConnection");
    CGError (*setProp)(CGSConnectionID, CGSConnectionID, CFStringRef, CFTypeRef) =
        dlsym(RTLD_DEFAULT, "CGSSetConnectionProperty");
    if (mainConn && setProp) {
        CGSConnectionID c = mainConn();
        CGError err = setProp(c, c, CFSTR("SetsCursorInBackground"), kCFBooleanTrue);
        csLog(@"SetsCursorInBackground: %@", err == kCGErrorSuccess ? @"ok" : [NSString stringWithFormat:@"error %d", err]);
    } else {
        csLog(@"SetsCursorInBackground: symbols not found");
    }
}

static void hideCursor(void) {
    if (gCursorHidden) return;
    if (CGDisplayHideCursor(kCGNullDirectDisplay) == kCGErrorSuccess) gCursorHidden = YES;
}

static void showCursor(void) {
    if (!gCursorHidden) return;
    CGDisplayShowCursor(kCGNullDirectDisplay);
    gCursorHidden = NO;
}

static void holdEngaged(void) {
    gHeldDX = gHeldDY = 0;        // circle: the pointer motion so far is discarded
    hideCursor();
    CGWarpMouseCursorPosition(gHoldPos);
}

static void holdRelease(BOOL replay, BOOL wasEngaged, double deg, double px) {
    CGPoint end = currentCursor();
    if (replay && (gHeldDX != 0 || gHeldDY != 0))
        CGWarpMouseCursorPosition(CGPointMake(gHoldPos.x + gHeldDX, gHoldPos.y + gHeldDY));
    if (wasEngaged) {
        CGWarpMouseCursorPosition(gHoldPos); // reappear exactly where it was
        showCursor();
    }
    NSString *target = gSeenPid ? ([NSRunningApplication runningApplicationWithProcessIdentifier:gSeenPid].localizedName
                                   ?: [NSString stringWithFormat:@"pid %d", gSeenPid]) : @"-";
    csLog(@"gesture %@: rotation=%.0f° scroll=%.0fpx delivered=%ld to=%@ dropped=%ld warps=%ld replay=(%.0f,%.0f) "
          @"cursor start=(%.0f,%.0f) end=(%.0f,%.0f)",
          wasEngaged ? @"CIRCLE" : @"pointer", deg, px, gSeenScroll, target, gDropped, gWarps,
          replay ? gHeldDX : 0, replay ? gHeldDY : 0, gHoldPos.x, gHoldPos.y, end.x, end.y);
    gHeldDX = gHeldDY = 0; gDropped = gWarps = 0; gSeenScroll = 0; gSeenPid = 0;
    gHoldReady = NO;
}

// ---- called on the MT thread
static void startHold(void) {
    gStatDegrees = gStatPixels = 0;
    CGPoint pos = currentCursor();
    atomic_store(&gHold, true);
    dispatch_async(dispatch_get_main_queue(), ^{ holdBegin(pos); });
}

static void endScroll(void);

static void releaseHold(void) {
    bool wasEngaged = atomic_exchange(&gEngaged, false);
    if (wasEngaged) endScroll();
    if (!atomic_exchange(&gHold, false)) return;
    double deg = gStatDegrees, px = gStatPixels;
    dispatch_async(dispatch_get_main_queue(), ^{ holdRelease(!wasEngaged, wasEngaged, deg, px); });
}

static void resetGesture(void) { // called for every frame without exactly one finger: keep it cheap
    gInTouch = false;
    gCandidate = false;
    gArmDegrees = 0;
    gPixelRemainder = 0;
    if (atomic_load(&gHold)) releaseHold();
}

// Scroll events are sent like a real trackpad scroll: phase Began, Changed..., Ended. Phase-less
// continuous events can be ignored while the trackpad reports a finger resting on it (which is exactly
// the situation here, since the pointer motion of that finger is being held back).
enum { kPhaseBegan = 1, kPhaseChanged = 2, kPhaseEnded = 4 };
static bool gScrollBegan = false; // MT thread

static void sendScroll(int32_t pixels, int phase) {
    CGEventRef ev = CGEventCreateScrollWheelEvent(NULL, kCGScrollEventUnitPixel, 1, pixels);
    if (!ev) return;
    CGEventSetIntegerValueField(ev, kCGEventSourceUserData, kOurEventTag);
    CGEventSetIntegerValueField(ev, kCGScrollWheelEventIsContinuous, 1);
    CGEventSetIntegerValueField(ev, kCGScrollWheelEventScrollPhase, phase);
    CGEventSetIntegerValueField(ev, kCGScrollWheelEventMomentumPhase, 0);
    CGEventPost(kCGSessionEventTap, ev);
    CFRelease(ev);
}

static void postScroll(double pixels) {
    gStatPixels += pixels;
    gPixelRemainder += pixels;
    int32_t whole = (int32_t)gPixelRemainder; // truncate toward zero, keep fraction for next frame
    if (whole == 0) return;
    gPixelRemainder -= whole;
    sendScroll(whole, gScrollBegan ? kPhaseChanged : kPhaseBegan);
    gScrollBegan = true;
}

static void endScroll(void) {
    if (!gScrollBegan) return;
    gScrollBegan = false;
    sendScroll(0, kPhaseEnded);
}

static int touchCallback(MTDeviceRef dev, MTTouch *touches, int count, double ts, int frame) {
    (void)dev; (void)ts; (void)frame;
    if (!atomic_load(&gEnabled)) { resetGesture(); return 0; }

    MTTouch *t = NULL;
    int touching = 0;
    for (int i = 0; i < count; i++) {
        if (touches[i].state == 3 || touches[i].state == 4) { touching++; t = &touches[i]; }
    }
    if (touching != 1) { resetGesture(); return 0; } // lift, or 2+ fingers (normal gestures)

    double dx = t->normalized.position.x - 0.5;
    double dy = t->normalized.position.y - 0.5;
    double r = sqrt(dx * dx + dy * dy) * 2.0; // 1.0 = edge of the round pad
    double angle = atan2(dy, dx);

    if (!gInTouch) {
        // first frame of a new touch: only touches that START on the outer ring can become a circular scroll
        gInTouch = true;
        if (r >= 1.0 - atomic_load(&gRingWidth)) {
            gCandidate = true;
            gLastAngle = angle;
            gArmDegrees = 0;
            startHold();
        }
        return 0;
    }
    if (!gCandidate && !atomic_load(&gEngaged)) return 0; // ordinary pointer touch until lift
    if (r < 0.15) return 0; // too close to centre: angle is meaningless, wait

    double d = angle - gLastAngle;
    if (d > M_PI) d -= 2 * M_PI;
    if (d < -M_PI) d += 2 * M_PI;
    gLastAngle = angle;
    double deg = d * 180.0 / M_PI; // >0 counter-clockwise (y axis points up)
    gStatDegrees += deg;

    if (!atomic_load(&gEngaged)) {
        // must keep circling on the ring before taking over from the pointer
        if (r < 1.0 - atomic_load(&gRingWidth) - 0.12) {
            gCandidate = false;   // slid inward: ordinary pointing, give the held motion back
            releaseHold();
            return 0;
        }
        gArmDegrees += deg;
        if (fabs(gArmDegrees) >= kEngageDegrees) {
            atomic_store(&gEngaged, true);
            dispatch_async(dispatch_get_main_queue(), ^{ holdEngaged(); });
        }
        return 0;
    }
    // CG wheel: positive = scroll up. Clockwise (deg < 0) -> scroll down.
    double px = deg * atomic_load(&gPixelsPerDegree);
    if (atomic_load(&gReverse)) px = -px;
    postScroll(px);
    return 0;
}

// ------------------------------------------------------------------ power switch -> sleep
// The CF-SV9 power switch reaches macOS as an ACPI button (EC _QF0 -> Notify(PWRB, 0x80) -> AppleACPIButton,
// HID consumer page), which macOS does not act on, and the BIOS sends no release event. Turn it into
// "Sleep" (same as Apple menu -> Sleep).
static _Atomic bool gPowerSleep = true;
static double gLastWake = 0, gLastPowerSleep = 0;
#define kNXSysDefined 14           // NX_SYSDEFINED
#define kSubtypePowerKey 1         // NX_SUBTYPE_POWER_KEY
#define kSubtypeAuxControl 8       // NX_SUBTYPE_AUX_CONTROL_BUTTONS
#define kNXPowerKey 6              // NX_POWER_KEY

static void sleepNow(void) {
    io_connect_t pm = IOPMFindPowerManagement(kIOMainPortDefault);
    if (!pm) { csLog(@"power switch: IOPMFindPowerManagement failed"); return; }
    IOReturn r = IOPMSleepSystem(pm);
    IOServiceClose(pm);
    csLog(@"power switch: IOPMSleepSystem -> 0x%x", r);
}

static void handleSystemDefined(CGEventRef ev) { // main thread (event tap)
    NSEvent *e = [NSEvent eventWithCGEvent:ev];
    if (!e) return;
    NSInteger sub = e.subtype;
    if (sub == 7) return;                       // mouse button state changes: noise
    long data1 = (long)e.data1;
    BOOL isPower = NO, down = YES;
    if (sub == kSubtypePowerKey) isPower = YES;
    if (sub == kSubtypeAuxControl) {
        int code = (int)((data1 & 0xFFFF0000) >> 16);
        int state = (int)((data1 & 0xFF00) >> 8);
        if (code == kNXPowerKey) { isPower = YES; down = (state == 0x0A); }
    }
    csLog(@"system-defined event: subtype=%ld data1=0x%lx%@", (long)sub, data1, isPower ? (down ? @" POWER down" : @" POWER up") : @"");
    if (!isPower || !down || !atomic_load(&gPowerSleep)) return;
    double now = CFAbsoluteTimeGetCurrent();
    // the switch press that woke the machine may arrive as a key event after wake: never sleep again then
    struct timeval wt = {0}; size_t len = sizeof(wt);
    double sinceKernelWake = 1e9;
    if (sysctlbyname("kern.waketime", &wt, &len, NULL, 0) == 0 && wt.tv_sec > 0) {
        struct timeval tv; gettimeofday(&tv, NULL);
        sinceKernelWake = (tv.tv_sec - wt.tv_sec) + (tv.tv_usec - wt.tv_usec) / 1e6;
    }
    if (now - gLastWake < 5.0 || sinceKernelWake < 5.0) { csLog(@"power switch: ignored (just woke)"); return; }
    if (now - gLastPowerSleep < 3.0) return;
    gLastPowerSleep = now;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ sleepNow(); });
}

// ------------------------------------------------------------------ pointer freeze while circling
static CFMachPortRef gTap = NULL;

static CGEventRef tapCallback(CGEventTapProxy proxy, CGEventType type, CGEventRef ev, void *ctx) {
    (void)proxy; (void)ctx;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput) {
        if (gTap) CGEventTapEnable(gTap, true);
        return ev;
    }
    if (type == kNXSysDefined) { handleSystemDefined(ev); return ev; }
    if (atomic_load(&gHold) && (type == kCGEventMouseMoved || type == kCGEventLeftMouseDragged)) {
        if (!atomic_load(&gEngaged)) {
            gHeldDX += CGEventGetDoubleValueField(ev, kCGMouseEventDeltaX);
            gHeldDY += CGEventGetDoubleValueField(ev, kCGMouseEventDeltaY);
        }
        gDropped++;
        // safety net: if the cursor still drifted, put it back
        CGPoint now = currentCursor();
        if (gHoldReady && (fabs(now.x - gHoldPos.x) > 0.5 || fabs(now.y - gHoldPos.y) > 0.5)) {
            CGWarpMouseCursorPosition(gHoldPos);
            gWarps++;
        }
        return NULL;
    }
    return ev;
}

// listen-only, after routing: confirms our scroll events reach an application and which one
static CFMachPortRef gWatchTap = NULL;
static CGEventRef watchCallback(CGEventTapProxy proxy, CGEventType type, CGEventRef ev, void *ctx) {
    (void)proxy; (void)ctx;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput) {
        if (gWatchTap) CGEventTapEnable(gWatchTap, true);
    } else if (type == kCGEventScrollWheel && CGEventGetIntegerValueField(ev, kCGEventSourceUserData) == kOurEventTag) {
        gSeenScroll++;
        gSeenPid = (pid_t)CGEventGetIntegerValueField(ev, kCGEventTargetUnixProcessID);
    }
    return ev;
}

// ------------------------------------------------------------------ Bluetooth power (IOBluetooth, private)
static int (*pBTGetPower)(void);
static void (*pBTSetPower)(int);
static BOOL loadBluetooth(void) {
    static int ok = -1;
    if (ok < 0) {
        void *h = dlopen("/System/Library/Frameworks/IOBluetooth.framework/IOBluetooth", RTLD_LAZY);
        pBTGetPower = h ? dlsym(h, "IOBluetoothPreferenceGetControllerPowerState") : NULL;
        pBTSetPower = h ? dlsym(h, "IOBluetoothPreferenceSetControllerPowerState") : NULL;
        ok = pBTGetPower && pBTSetPower;
        if (!ok) csLog(@"bluetooth: IOBluetooth power functions not found");
    }
    return ok;
}
static atomic_bool gBTSleepOff = true;   // menu: turn Bluetooth off during sleep

// ------------------------------------------------------------------ fan (PanaFanControl.kext)
// The kext publishes FanLevel (0 = EC automatic, else %), FanCurve (0/1) and PowerLimit (1 = on, firmware
// default; 0 = off) and accepts the same keys through IORegistryEntrySetCFProperties.
static NSString *const kFanLevel = @"FanLevel", *const kFanCurve = @"FanCurve", *const kPowerLimit = @"PowerLimit";
static const int kFanLevels[] = { 0, 30, 50, 70, 100 };

static io_service_t fanService(void) {
    return IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("PanaFanControl"));
}

static long fanGet(NSString *key) {   // -1 = kext not loaded / no value
    io_service_t s = fanService();
    if (!s) return -1;
    CFTypeRef v = IORegistryEntryCreateCFProperty(s, (__bridge CFStringRef)key, NULL, 0);
    IOObjectRelease(s);
    long out = -1;
    if (v && CFGetTypeID(v) == CFNumberGetTypeID()) CFNumberGetValue(v, kCFNumberLongType, &out);
    if (v) CFRelease(v);
    return out;
}

static BOOL fanSet(NSString *key, int value) {
    io_service_t s = fanService();
    if (!s) return NO;
    kern_return_t r = IORegistryEntrySetCFProperties(s, (__bridge CFDictionaryRef)@{key: @(value)});
    IOObjectRelease(s);
    csLog(@"fan: %@=%d -> 0x%x", key, value, r);
    return r == KERN_SUCCESS;
}

// ------------------------------------------------------------------ app
@interface AppDelegate : NSObject <NSApplicationDelegate>
- (void)rebuildMenu;
- (void)systemWillSleep;
@property (strong) NSStatusItem *item;
@property (strong) NSArray *devices;
@property BOOL trusted;
@end

static NSString *const kAgentLabel = @"local.circlescroll";
static io_connect_t gPMRoot;
static AppDelegate *gApp;

// kIOMessageSystemWillSleep arrives before every sleep (also the ones after a dark wake);
// the system waits for IOAllowPowerChange, so Bluetooth can be switched off first.
static void pmCallback(void *ref, io_service_t svc, natural_t type, void *arg) {
    switch (type) {
    case kIOMessageCanSystemSleep:
        IOAllowPowerChange(gPMRoot, (long)arg);
        break;
    case kIOMessageSystemWillSleep:
        [gApp systemWillSleep];
        IOAllowPowerChange(gPMRoot, (long)arg);
        break;
    default:
        break;
    }
}

@implementation AppDelegate

- (NSUserDefaults *)d { return NSUserDefaults.standardUserDefaults; }

- (void)applicationWillTerminate:(NSNotification *)n {
    showCursor();
    if (fanGet(kFanLevel) > 0) fanSet(kFanLevel, 0);   // never leave a fixed fan level behind
}

// Send the saved fan settings that differ from what the firmware currently has. With the defaults
// (automatic, standard curve, power limit on) nothing is sent.
- (void)applyFan:(NSString *)why {
    if (fanGet(kFanLevel) < 0) return;
    NSDictionary *want = @{kFanCurve: @([self.d integerForKey:@"fanCurve"]),
                           kPowerLimit: @([self.d integerForKey:@"powerLimit"]),
                           kFanLevel: @([self.d integerForKey:@"fanLevel"])};
    for (NSString *k in @[kFanCurve, kPowerLimit, kFanLevel]) {
        int v = [want[k] intValue];
        if (fanGet(k) != v) { csLog(@"fan: apply %@ (%@)", k, why); fanSet(k, v); }
    }
}

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    [self.d registerDefaults:@{@"enabled": @YES, @"reverse": @NO, @"ppd": @3.0, @"ring": @0.28, @"powerSleep": @YES,
                               @"btSleepOff": @YES, @"fanLevel": @0, @"fanCurve": @0, @"powerLimit": @1}];
    atomic_store(&gPowerSleep, [self.d boolForKey:@"powerSleep"]);
    atomic_store(&gBTSleepOff, [self.d boolForKey:@"btSleepOff"]);
    atomic_store(&gEnabled, [self.d boolForKey:@"enabled"]);
    atomic_store(&gReverse, [self.d boolForKey:@"reverse"]);
    atomic_store(&gPixelsPerDegree, (float)[self.d doubleForKey:@"ppd"]);
    atomic_store(&gRingWidth, (float)[self.d doubleForKey:@"ring"]);
    csLog(@"CircleScroll started (pid %d)", getpid());
    allowBackgroundCursorControl();

    // CGWarpMouseCursorPosition normally suppresses local mouse input for 0.25 s afterwards,
    // which would make the cursor feel stuck right after the finger lifts.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    CGSetLocalEventsSuppressionInterval(0.0);
#pragma clang diagnostic pop

    self.item = [NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    [self startDevices];
    [self checkTrust:YES];
    [self rebuildMenu];

    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(didWake:)
                                                           name:NSWorkspaceDidWakeNotification object:nil];
    gApp = self;
    IONotificationPortRef pmPort = NULL; io_object_t pmNotifier;
    gPMRoot = IORegisterForSystemPower(NULL, &pmPort, pmCallback, &pmNotifier);
    if (gPMRoot) CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(pmPort), kCFRunLoopCommonModes);
    else csLog(@"IORegisterForSystemPower failed");
    // Bluetooth was switched off for a sleep that never ended in a normal wake (crash, reboot): restore it
    if ([self.d boolForKey:@"btTurnedOff"]) [self restoreBluetooth:@"launch"];
    [self applyFan:@"launch"];
    [NSTimer scheduledTimerWithTimeInterval:3 repeats:YES block:^(NSTimer *tm) {
        BOOL wasTrusted = self.trusted;
        NSUInteger hadDevices = self.devices.count;
        if (!self.trusted) [self checkTrust:NO];
        if (self.devices.count == 0) [self startDevices];
        if (wasTrusted != self.trusted || (hadDevices == 0) != (self.devices.count == 0)) [self rebuildMenu];
        else [self updateTitle];
    }];
}

// Only the built-in touchpad: an Apple Magic Trackpad (Bluetooth/USB) must not start circle scrolling.
// MultitouchSupport marks the VoodooRMI touchpad as built-in; as a fallback, look for VoodooInput
// (the VoodooI2C/VoodooRMI bridge) above the device in the IOService plane.
static BOOL isBuiltInTouchpad(MTDeviceRef dev) {
    if (pMTDeviceIsBuiltIn && pMTDeviceIsBuiltIn(dev)) return YES;
    if (!pMTDeviceGetService) return NO;
    io_registry_entry_t e = pMTDeviceGetService(dev);
    if (!e) return NO;
    IOObjectRetain(e);
    BOOL found = NO;
    for (int depth = 0; e && depth < 8 && !found; depth++) {
        found = IOObjectConformsTo(e, "VoodooInput");
        io_registry_entry_t parent = 0;
        if (IORegistryEntryGetParentEntry(e, kIOServicePlane, &parent) != KERN_SUCCESS) parent = 0;
        IOObjectRelease(e);
        e = parent;
    }
    if (e) IOObjectRelease(e);
    return found;
}

- (void)startDevices {
    [self stopDevices];
    if (!loadMultitouch()) { self.devices = @[]; return; }
    CFArrayRef list = pMTDeviceCreateList();
    NSArray *all = list ? (__bridge_transfer NSArray *)list : @[];
    NSMutableArray *devs = [NSMutableArray array];
    for (id dev in all)
        if (isBuiltInTouchpad((__bridge MTDeviceRef)dev)) [devs addObject:dev];
    if (devs.count != all.count)
        csLog(@"multitouch: using %lu built-in of %lu devices", (unsigned long)devs.count, (unsigned long)all.count);
    for (id dev in devs) {
        pMTRegisterContactFrameCallback((__bridge MTDeviceRef)dev, touchCallback);
        pMTDeviceStart((__bridge MTDeviceRef)dev, 0);
    }
    if (devs.count != self.devices.count || devs.count == 0)
        csLog(@"multitouch devices: %lu", (unsigned long)devs.count);
    self.devices = [devs copy];
    [self updateTitle];
}

- (void)stopDevices {
    for (id dev in self.devices) {
        if (pMTUnregisterContactFrameCallback) pMTUnregisterContactFrameCallback((__bridge MTDeviceRef)dev, touchCallback);
        if (pMTDeviceStop) pMTDeviceStop((__bridge MTDeviceRef)dev);
    }
    self.devices = @[];
    resetGesture();
}

- (void)didWake:(NSNotification *)n {
    gLastWake = CFAbsoluteTimeGetCurrent();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [self startDevices];
        [self applyFan:@"wake"];   // the kext put the fan back to automatic before sleep
        [self rebuildMenu];
    });
    // full (user) wake only: dark wakes do not post this, so Bluetooth stays off through maintenance wakes
    if ([self.d boolForKey:@"btTurnedOff"])
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            [self restoreBluetooth:@"wake"];
        });
}

// called on the main run loop from pmCallback, before IOAllowPowerChange
- (void)systemWillSleep {
    if (!atomic_load(&gBTSleepOff) || !loadBluetooth()) return;
    int st = pBTGetPower();
    if (st != 1) { csLog(@"bluetooth: sleep, power state %d, left alone", st); return; }
    pBTSetPower(0);
    [self.d setBool:YES forKey:@"btTurnedOff"];
    [self.d synchronize];
    for (int i = 0; i < 20 && pBTGetPower() != 0; i++) usleep(100 * 1000);   // up to 2 s
    csLog(@"bluetooth: off for sleep (now %d)", pBTGetPower());
}

- (void)restoreBluetooth:(NSString *)why {
    if (!loadBluetooth()) return;
    [self.d setBool:NO forKey:@"btTurnedOff"];
    pBTSetPower(1);
    csLog(@"bluetooth: on after %@", why);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        int st = pBTGetPower();
        csLog(@"bluetooth: power state %d, 8 s after turning on", st);
        if (st != 1) {   // controller not up yet: try once more
            pBTSetPower(1);
            csLog(@"bluetooth: retry on");
        }
    });
}

- (void)checkTrust:(BOOL)prompt {
    NSDictionary *opt = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @(prompt)};
    self.trusted = AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)opt);
    if (self.trusted && !gTap) {
        CGEventMask mask = CGEventMaskBit(kCGEventMouseMoved) | CGEventMaskBit(kCGEventLeftMouseDragged)
                         | CGEventMaskBit(kNXSysDefined);
        // HID level: events are seen before the WindowServer moves the cursor, so dropping them really
        // keeps the cursor still (a session-level tap only hides the event after the cursor already moved).
        NSString *where = @"HID";
        gTap = CGEventTapCreate(kCGHIDEventTap, kCGHeadInsertEventTap, kCGEventTapOptionDefault, mask, tapCallback, NULL);
        if (!gTap) {
            where = @"session (HID tap refused)";
            gTap = CGEventTapCreate(kCGSessionEventTap, kCGHeadInsertEventTap, kCGEventTapOptionDefault, mask, tapCallback, NULL);
        }
        if (gTap) {
            CFRunLoopSourceRef src = CFMachPortCreateRunLoopSource(NULL, gTap, 0);
            CFRunLoopAddSource(CFRunLoopGetMain(), src, kCFRunLoopCommonModes);
            CFRelease(src);
            CGEventTapEnable(gTap, true);
        }
        gWatchTap = CGEventTapCreate(kCGAnnotatedSessionEventTap, kCGTailAppendEventTap, kCGEventTapOptionListenOnly,
                                     CGEventMaskBit(kCGEventScrollWheel), watchCallback, NULL);
        if (gWatchTap) {
            CFRunLoopSourceRef src = CFMachPortCreateRunLoopSource(NULL, gWatchTap, 0);
            CFRunLoopAddSource(CFRunLoopGetMain(), src, kCFRunLoopCommonModes);
            CFRelease(src);
            CGEventTapEnable(gWatchTap, true);
        }
        csLog(@"accessibility trusted, event tap: %@, scroll watcher: %@", gTap ? where : @"FAILED",
              gWatchTap ? @"ok" : @"FAILED");
    }
    [self updateTitle];
}

- (void)updateTitle {
    // menu bar icon: a fan (SF Symbol, macOS 13+; "◎" on older systems). "?" = no touchpad driver,
    // "!" = Accessibility not allowed, otherwise the fixed fan level when one is set.
    static NSImage *fanImage;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (@available(macOS 11.0, *)) {
            fanImage = [NSImage imageWithSystemSymbolName:@"fan" accessibilityDescription:@"CircleScroll"];
            fanImage.template = YES;
        }
    });
    NSString *status = @"";
    if (self.devices.count == 0) status = @"?";
    else if (!self.trusted) status = @"!";
    else if (fanGet(kFanLevel) > 0) status = [NSString stringWithFormat:@"%ld%%", fanGet(kFanLevel)];
    if (fanImage) {
        self.item.button.image = fanImage;
        self.item.button.imagePosition = status.length ? NSImageLeft : NSImageOnly;
        self.item.button.title = status;
    } else {
        self.item.button.title = [@"◎" stringByAppendingString:status];
    }
    self.item.button.appearsDisabled = !atomic_load(&gEnabled);
}

// ---- UI language: Traditional Chinese, Japanese, otherwise English (follows System Settings > Language)
static NSString *L(NSString *zh, NSString *ja, NSString *en) {
    static int lang = -1;
    if (lang < 0) {
        NSString *pref = NSLocale.preferredLanguages.firstObject ?: @"en";
        lang = [pref hasPrefix:@"zh"] ? 0 : [pref hasPrefix:@"ja"] ? 1 : 2;
    }
    return lang == 0 ? zh : lang == 1 ? ja : en;
}

// ---- menu
- (NSMenuItem *)add:(NSMenu *)m title:(NSString *)title action:(SEL)a tag:(NSInteger)tag on:(BOOL)on {
    NSMenuItem *it = [m addItemWithTitle:title action:a keyEquivalent:@""];
    it.target = self; it.tag = tag; it.state = on ? NSControlStateValueOn : NSControlStateValueOff;
    return it;
}

- (void)rebuildMenu {
    NSMenu *m = [NSMenu new];
    NSString *status = self.devices.count == 0 ? L(@"找不到多點觸控裝置（VoodooRMI 未載入？）", @"マルチタッチデバイスが見つかりません（VoodooRMI 未ロード？）", @"No multitouch device found (VoodooRMI not loaded?)")
                     : (!self.trusted ? L(@"需要「輔助使用」權限", @"「アクセシビリティ」の許可が必要です", @"Accessibility permission required") : [NSString stringWithFormat:L(@"多點觸控裝置：%lu", @"マルチタッチデバイス：%lu", @"Multitouch devices: %lu"), (unsigned long)self.devices.count]);
    [m addItemWithTitle:status action:nil keyEquivalent:@""].enabled = NO;
    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:L(@"啟用轉圈捲動", @"サークルスクロールを有効にする", @"Enable circle scrolling") action:@selector(toggleEnabled:) tag:0 on:atomic_load(&gEnabled)];
    [self add:m title:L(@"反向（順時針往上）", @"逆方向（時計回りで上へ）", @"Reverse (clockwise scrolls up)") action:@selector(toggleReverse:) tag:0 on:atomic_load(&gReverse)];

    NSMenu *sens = [NSMenu new];
    double ppd = atomic_load(&gPixelsPerDegree);
    NSArray *sv = @[@1.5, @3.0, @5.0, @8.0], *sn = @[L(@"低", @"低", @"Low"), L(@"中", @"中", @"Medium"), L(@"高", @"高", @"High"), L(@"極高", @"最高", @"Very high")];
    for (NSUInteger i = 0; i < sv.count; i++)
        [self add:sens title:sn[i] action:@selector(setSensitivity:) tag:i on:fabs(ppd - [sv[i] doubleValue]) < 0.01];
    [m addItemWithTitle:L(@"靈敏度", @"感度", @"Sensitivity") action:nil keyEquivalent:@""].submenu = sens;

    NSMenu *ring = [NSMenu new];
    double rw = atomic_load(&gRingWidth);
    NSArray *rv = @[@0.18, @0.28, @0.38], *rn = @[L(@"窄", @"狭い", @"Narrow"), L(@"中", @"標準", @"Medium"), L(@"寬", @"広い", @"Wide")];
    for (NSUInteger i = 0; i < rv.count; i++)
        [self add:ring title:rn[i] action:@selector(setRing:) tag:i on:fabs(rw - [rv[i] doubleValue]) < 0.01];
    [m addItemWithTitle:L(@"外圈寬度", @"外周リングの幅", @"Ring width") action:nil keyEquivalent:@""].submenu = ring;

    [m addItem:NSMenuItem.separatorItem];
    [self add:m title:L(@"撥電源開關進入睡眠", @"電源スライドスイッチでスリープ", @"Power slide switch puts Mac to sleep") action:@selector(togglePowerSleep:) tag:0 on:atomic_load(&gPowerSleep)];
    [self add:m title:L(@"睡眠時暫時關閉藍牙（避免喚醒後失效）", @"スリープ中は Bluetooth をオフ（復帰後の不具合対策）", @"Turn Bluetooth off during sleep (fixes Bluetooth after wake)") action:@selector(toggleBTSleep:) tag:0 on:atomic_load(&gBTSleepOff)];
    [m addItemWithTitle:L(@"風扇", @"ファン", @"Fan") action:nil keyEquivalent:@""].submenu = [self fanMenu];
    [self add:m title:L(@"登入時自動啟動", @"ログイン時に起動", @"Launch at login") action:@selector(toggleLogin:) tag:0 on:[self agentInstalled]];
    if (!self.trusted) [self add:m title:L(@"打開「輔助使用」設定…", @"「アクセシビリティ」設定を開く…", @"Open Accessibility settings…") action:@selector(openAX:) tag:0 on:NO];
    [self add:m title:L(@"重新偵測觸控板", @"タッチパッドを再検出", @"Rescan touchpad") action:@selector(rescan:) tag:0 on:NO];
    [m addItem:NSMenuItem.separatorItem];
    [m addItemWithTitle:L(@"結束 CircleScroll", @"CircleScroll を終了", @"Quit CircleScroll") action:@selector(terminate:) keyEquivalent:@"q"];
    self.item.menu = m;
    [self updateTitle];
}

- (void)toggleEnabled:(id)s { bool v = !atomic_load(&gEnabled); atomic_store(&gEnabled, v); [self.d setBool:v forKey:@"enabled"]; [self rebuildMenu]; }
- (void)toggleReverse:(id)s { bool v = !atomic_load(&gReverse); atomic_store(&gReverse, v); [self.d setBool:v forKey:@"reverse"]; [self rebuildMenu]; }
- (void)setSensitivity:(NSMenuItem *)s { double v = [@[@1.5, @3.0, @5.0, @8.0][s.tag] doubleValue]; atomic_store(&gPixelsPerDegree, (float)v); [self.d setDouble:v forKey:@"ppd"]; [self rebuildMenu]; }
- (void)setRing:(NSMenuItem *)s { double v = [@[@0.18, @0.28, @0.38][s.tag] doubleValue]; atomic_store(&gRingWidth, (float)v); [self.d setDouble:v forKey:@"ring"]; [self rebuildMenu]; }
- (void)toggleBTSleep:(id)s { bool v = !atomic_load(&gBTSleepOff); atomic_store(&gBTSleepOff, v); [self.d setBool:v forKey:@"btSleepOff"]; [self rebuildMenu]; }
- (void)togglePowerSleep:(id)s { bool v = !atomic_load(&gPowerSleep); atomic_store(&gPowerSleep, v); [self.d setBool:v forKey:@"powerSleep"]; [self rebuildMenu]; }
- (void)rescan:(id)s { [self startDevices]; [self checkTrust:NO]; [self rebuildMenu]; }

- (NSMenu *)fanMenu {
    NSMenu *f = [NSMenu new];
    if (fanGet(kFanLevel) < 0) {
        [f addItemWithTitle:L(@"PanaFanControl.kext 未載入", @"PanaFanControl.kext が読み込まれていません",
                              @"PanaFanControl.kext is not loaded") action:nil keyEquivalent:@""].enabled = NO;
        return f;
    }
    NSInteger level = [self.d integerForKey:@"fanLevel"];
    for (NSUInteger i = 0; i < sizeof(kFanLevels) / sizeof(kFanLevels[0]); i++) {
        NSString *t = kFanLevels[i] == 0 ? L(@"自動（原廠，由 EC 控制）", @"自動（標準、EC が制御）", @"Automatic (default, EC controlled)")
                                         : [NSString stringWithFormat:L(@"固定 %d%%", @"固定 %d%%", @"Fixed %d%%"), kFanLevels[i]];
        [self add:f title:t action:@selector(setFanLevel:) tag:i on:level == kFanLevels[i]];
    }
    [f addItem:NSMenuItem.separatorItem];
    [self add:f title:L(@"安靜風扇曲線", @"静音ファンカーブ", @"Quiet fan curve") action:@selector(toggleFanCurve:) tag:0
           on:[self.d integerForKey:@"fanCurve"] == 1];
    [self add:f title:L(@"解除 CPU 功耗上限（效能較高、較熱）", @"CPU 電力制限を解除（高性能・高温）", @"Remove CPU power limit (faster, hotter)")
       action:@selector(togglePowerLimit:) tag:0 on:[self.d integerForKey:@"powerLimit"] == 0];
    return f;
}

- (void)setFanLevel:(NSMenuItem *)s {
    int v = kFanLevels[s.tag];
    [self.d setInteger:v forKey:@"fanLevel"];
    fanSet(kFanLevel, v);
    [self rebuildMenu];
}
- (void)toggleFanCurve:(id)s {
    int v = [self.d integerForKey:@"fanCurve"] == 1 ? 0 : 1;
    [self.d setInteger:v forKey:@"fanCurve"];
    fanSet(kFanCurve, v);
    [self rebuildMenu];
}
- (void)togglePowerLimit:(id)s {
    int v = [self.d integerForKey:@"powerLimit"] == 0 ? 1 : 0;
    [self.d setInteger:v forKey:@"powerLimit"];
    fanSet(kPowerLimit, v);
    [self rebuildMenu];
}
- (void)openAX:(id)s {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}

// ---- launch at login (per-user LaunchAgent)
- (NSString *)agentPath { return [NSHomeDirectory() stringByAppendingFormat:@"/Library/LaunchAgents/%@.plist", kAgentLabel]; }
- (BOOL)agentInstalled { return [NSFileManager.defaultManager fileExistsAtPath:[self agentPath]]; }
- (void)toggleLogin:(id)s {
    if ([self agentInstalled]) {
        [NSFileManager.defaultManager removeItemAtPath:[self agentPath] error:nil];
    } else {
        [NSFileManager.defaultManager createDirectoryAtPath:[[self agentPath] stringByDeletingLastPathComponent]
                                withIntermediateDirectories:YES attributes:nil error:nil];
        NSDictionary *p = @{@"Label": kAgentLabel,
                            @"ProgramArguments": @[NSBundle.mainBundle.executablePath],
                            @"RunAtLoad": @YES,
                            @"LimitLoadToSessionType": @"Aqua"};
        [p writeToFile:[self agentPath] atomically:YES];
    }
    [self rebuildMenu];
}
@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        app.activationPolicy = NSApplicationActivationPolicyAccessory;
        AppDelegate *del = [AppDelegate new];
        app.delegate = del;
        [app run];
    }
    return 0;
}
