// Draw CircleScroll's app icon (a capital "P" in six colour stripes, a nod to the old rainbow logo)
// into an .iconset folder; build.sh turns it into AppIcon.icns with iconutil.
//   clang -fobjc-arc -framework Cocoa -framework CoreText make_icon.m -o make_icon && ./make_icon AppIcon.iconset
#import <Cocoa/Cocoa.h>
#import <CoreText/CoreText.h>

static NSColor *rgb(int hex) {
    return [NSColor colorWithSRGBRed:((hex >> 16) & 0xFF) / 255.0 green:((hex >> 8) & 0xFF) / 255.0
                                blue:(hex & 0xFF) / 255.0 alpha:1];
}

static void drawIcon(CGFloat s) {
    // macOS-style rounded square with a margin (824/1024 of the canvas, like the system icon grid)
    CGFloat inset = s * 100 / 1024, side = s - 2 * inset;
    NSRect tile = NSMakeRect(inset, inset, side, side);
    NSBezierPath *bg = [NSBezierPath bezierPathWithRoundedRect:tile xRadius:side * 0.225 yRadius:side * 0.225];

    [NSGraphicsContext saveGraphicsState];
    NSShadow *sh = [NSShadow new];
    sh.shadowColor = [NSColor colorWithWhite:0 alpha:0.30];
    sh.shadowOffset = NSMakeSize(0, -s * 10 / 1024);
    sh.shadowBlurRadius = s * 20 / 1024;
    [sh set];
    [[NSColor whiteColor] setFill];
    [bg fill];
    [NSGraphicsContext restoreGraphicsState];
    [[[NSGradient alloc] initWithStartingColor:[NSColor colorWithWhite:1 alpha:1]
                                   endingColor:[NSColor colorWithWhite:0.90 alpha:1]] drawInBezierPath:bg angle:-90];

    // glyph outline of a heavy, rounded system-font "P"
    NSFont *heavy = [NSFont systemFontOfSize:100 weight:NSFontWeightHeavy];
    NSFontDescriptor *rd = [heavy.fontDescriptor fontDescriptorWithDesign:NSFontDescriptorSystemDesignRounded];
    NSFont *font = rd ? [NSFont fontWithDescriptor:rd size:100] : heavy;
    UniChar ch = 'P';
    CGGlyph g;
    CTFontGetGlyphsForCharacters((__bridge CTFontRef)font, &ch, &g, 1);
    CGPathRef gp = CTFontCreatePathForGlyph((__bridge CTFontRef)font, g, NULL);
    CGRect gb = CGPathGetPathBoundingBox(gp);

    CGFloat targetH = side * 0.62;
    CGFloat k = targetH / gb.size.height;
    CGFloat ox = NSMidX(tile) - (gb.origin.x + gb.size.width / 2) * k;
    CGFloat oy = NSMidY(tile) - (gb.origin.y + gb.size.height / 2) * k;
    CGAffineTransform t = CGAffineTransformMake(k, 0, 0, k, ox, oy);
    CGPathRef placed = CGPathCreateCopyByTransformingPath(gp, &t);
    CGPathRelease(gp);
    CGRect pb = CGPathGetPathBoundingBox(placed);

    CGContextRef cg = NSGraphicsContext.currentContext.CGContext;
    CGContextSaveGState(cg);
    CGContextAddPath(cg, placed);
    CGContextClip(cg);
    // top to bottom: green, yellow, orange, red, purple, blue
    int stripes[] = { 0x61BB46, 0xFDB827, 0xF5821F, 0xE03A3E, 0x963D97, 0x009DDC };
    CGFloat h = pb.size.height / 6;
    for (int i = 0; i < 6; i++) {
        [rgb(stripes[i]) setFill];
        NSRectFill(NSMakeRect(pb.origin.x - 1, pb.origin.y + pb.size.height - (i + 1) * h, pb.size.width + 2, h + 0.5));
    }
    CGContextRestoreGState(cg);
    CGPathRelease(placed);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc < 2) { fprintf(stderr, "usage: make_icon <out.iconset>\n"); return 1; }
        NSString *dir = @(argv[1]);
        [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        int sizes[] = { 16, 32, 128, 256, 512 };
        for (int i = 0; i < 5; i++) {
            for (int scale = 1; scale <= 2; scale++) {
                int px = sizes[i] * scale;
                NSBitmapImageRep *rep = [[NSBitmapImageRep alloc]
                    initWithBitmapDataPlanes:NULL pixelsWide:px pixelsHigh:px bitsPerSample:8 samplesPerPixel:4
                                    hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace
                                 bytesPerRow:0 bitsPerPixel:0];
                [NSGraphicsContext saveGraphicsState];
                NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
                drawIcon(px);
                [NSGraphicsContext restoreGraphicsState];
                NSString *name = scale == 1 ? [NSString stringWithFormat:@"icon_%dx%d.png", sizes[i], sizes[i]]
                                            : [NSString stringWithFormat:@"icon_%dx%d@2x.png", sizes[i], sizes[i]];
                NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
                if (![png writeToFile:[dir stringByAppendingPathComponent:name] atomically:YES]) return 1;
            }
        }
    }
    return 0;
}
