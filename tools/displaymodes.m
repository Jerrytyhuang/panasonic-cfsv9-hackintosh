// List display modes (including HiDPI) or switch to one.
//   clang -fobjc-arc -framework Foundation -framework ApplicationServices -o displaymodes displaymodes.m
//   ./displaymodes                 list modes of the main display (HiDPI rows marked)
//   ./displaymodes 1280x800 hidpi  switch to that mode (no root needed)
#import <Foundation/Foundation.h>
#import <ApplicationServices/ApplicationServices.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        CGDirectDisplayID d = CGMainDisplayID();
        NSDictionary *opt = @{(id)kCGDisplayShowDuplicateLowResolutionModes: @YES};
        NSArray *modes = CFBridgingRelease(CGDisplayCopyAllDisplayModes(d, (__bridge CFDictionaryRef)opt));
        CGDisplayModeRef cur = CGDisplayCopyDisplayMode(d);
        printf("display %x:%x current %zux%zu (pixels %zux%zu)\n", CGDisplayVendorNumber(d), CGDisplayModelNumber(d),
               CGDisplayModeGetWidth(cur), CGDisplayModeGetHeight(cur),
               CGDisplayModeGetPixelWidth(cur), CGDisplayModeGetPixelHeight(cur));
        size_t want_w = 0, want_h = 0; int want_hidpi = 0;
        if (argc > 1) { sscanf(argv[1], "%zux%zu", &want_w, &want_h); want_hidpi = argc > 2 && !strcmp(argv[2], "hidpi"); }
        for (id o in modes) {
            CGDisplayModeRef m = (__bridge CGDisplayModeRef)o;
            size_t w = CGDisplayModeGetWidth(m), h = CGDisplayModeGetHeight(m);
            size_t pw = CGDisplayModeGetPixelWidth(m), ph = CGDisplayModeGetPixelHeight(m);
            int hidpi = pw > w;
            if (!want_w) {
                printf("  %4zux%-4zu pixels %4zux%-4zu %2.0fHz id=%d io=0x%08x%s%s\n", w, h, pw, ph, CGDisplayModeGetRefreshRate(m), CGDisplayModeGetIODisplayModeID(m), CGDisplayModeGetIOFlags(m),
                       hidpi ? "  HiDPI" : "", CGDisplayModeIsUsableForDesktopGUI(m) ? "" : "  (not usable)");
            } else if (w == want_w && h == want_h && hidpi == want_hidpi && CGDisplayModeIsUsableForDesktopGUI(m)) {
                CGDisplayConfigRef cfg;
                CGBeginDisplayConfiguration(&cfg);
                CGConfigureDisplayWithDisplayMode(cfg, d, m, NULL);
                CGError e = CGCompleteDisplayConfiguration(cfg, kCGConfigurePermanently);
                printf("switch to %zux%zu%s: %s\n", w, h, hidpi ? " HiDPI" : "", e ? "failed" : "ok");
                return e != 0;
            }
        }
        if (want_w) { printf("mode not found\n"); return 1; }
    }
    return 0;
}
