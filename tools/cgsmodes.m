// List / set WindowServer's internal display modes (private CGS API; shows modes hidden from System Settings).
//   ./cgsmodes  list   ./cgsmodes <index>  switch for this login   ./cgsmodes <index> save  switch permanently
#import <Foundation/Foundation.h>
#import <ApplicationServices/ApplicationServices.h>
typedef struct {
    uint32_t mode; uint32_t flags; uint32_t width; uint32_t height; uint32_t depth;
    uint32_t dc2[42]; uint16_t dc3; uint16_t freq; uint32_t dc4[4]; float density;
} CGSDisplayModeDescription;
extern int CGSGetNumberOfDisplayModes(CGDirectDisplayID, int *);
extern int CGSGetDisplayModeDescriptionOfLength(CGDirectDisplayID, int, CGSDisplayModeDescription *, int);
extern int CGSGetCurrentDisplayMode(CGDirectDisplayID, int *);
extern int CGSConfigureDisplayMode(CGDisplayConfigRef, CGDirectDisplayID, int);
int main(int argc, char **argv) {
    CGDirectDisplayID d = CGMainDisplayID();
    int n = 0, cur = -1; CGSGetNumberOfDisplayModes(d, &n); CGSGetCurrentDisplayMode(d, &cur);
    if (argc > 1) {
        CGDisplayConfigRef c; CGBeginDisplayConfiguration(&c);
        CGSConfigureDisplayMode(c, d, atoi(argv[1]));
        int e = CGCompleteDisplayConfiguration(c, argc > 2 && !strcmp(argv[2], "save") ? kCGConfigurePermanently : kCGConfigureForSession);
        printf("switch %d: %s (CGError %d)\n", atoi(argv[1]), e ? "failed" : "ok", e); return e != 0;
    }
    for (int i = 0; i < n; i++) {
        CGSDisplayModeDescription m; CGSGetDisplayModeDescriptionOfLength(d, i, &m, 0xD4);
        printf("%3d mode=%d %4ux%-4u density %.1f %uHz flags=0x%08x%s\n", i, (int)m.mode, m.width, m.height, m.density, m.freq, m.flags, i == cur ? "  <- current" : "");
    }
}
