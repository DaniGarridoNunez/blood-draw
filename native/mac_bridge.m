#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <os/lock.h>

#import "mac_bridge.h"

@interface BloodDrawEvent : NSObject
@property(nonatomic) uint32_t kind;
@property(nonatomic) NSPoint at;
@property(nonatomic) double amount;
@property(nonatomic) NSUInteger size;
@property(nonatomic) NSData *payload;
@end

@implementation BloodDrawEvent
@end

static os_unfair_lock g_lock = OS_UNFAIR_LOCK_INIT;
static NSMutableArray<BloodDrawEvent *> *g_queue; // Under g_lock.
static BloodDrawEvent *g_taken;                   // Under g_lock.

static void push(uint32_t kind, NSPoint at, double amount, NSData *payload, NSUInteger size) {
    BloodDrawEvent *e = [BloodDrawEvent new];
    e.kind = kind;
    e.at = at;
    e.amount = amount;
    e.payload = payload;
    e.size = size;
    os_unfair_lock_lock(&g_lock);
    BloodDrawEvent *last = g_queue.lastObject;
    if (kind == BLOOD_DRAW_MAC_MAGNIFY && last.kind == kind) {
        // A pinch reports more often than a large drawing can follow.
        last.at = at;
        last.amount += amount;
    } else {
        [g_queue addObject:e];
    }
    os_unfair_lock_unlock(&g_lock);
    // The loop of the window waits for an AppKit event.
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0
                                       timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0]
             atStart:NO];
}

// Lies below the view that Blood draws in, so it is never seen and no click or key reaches it. AppKit looks
// for the target of a drag only among the views that registered for one, and finds it there.
@interface BloodDrawDropView : NSView
@property(nonatomic) NSSet<NSString *> *extensions;
@property(nonatomic) BOOL hovered;
@property(nonatomic) id monitor;
@end

@implementation BloodDrawDropView

- (BOOL)isFlipped { return YES; }
- (NSView *)hitTest:(NSPoint)point {
    (void)point;
    return nil;
}

- (NSPoint)placeOf:(NSPoint)inWindow { return [self convertPoint:inWindow fromView:nil]; }

- (void)setHovered:(BOOL)on {
    if (_hovered == on) return;
    _hovered = on;
    push(BLOOD_DRAW_MAC_HOVER, NSZeroPoint, on ? 1.0 : 0.0, nil, 0);
}

- (NSArray<NSURL *> *)filesOn:(NSPasteboard *)board {
    return [board readObjectsForClasses:@[ NSURL.class ] options:@{NSPasteboardURLReadingFileURLsOnlyKey : @YES}] ?: @[];
}

// The paths that the app can read, each ended by a NUL.
- (NSData *)pathsOf:(NSArray<NSURL *> *)files {
    NSMutableData *paths = [NSMutableData data];
    for (NSURL *url in files) {
        // Finder names files by number, which filePathURL turns into a path.
        const char *path = url.filePathURL.path.UTF8String;
        if (path && [self.extensions containsObject:url.filePathURL.pathExtension.lowercaseString]) {
            [paths appendBytes:path length:strlen(path) + 1];
        }
    }
    return paths;
}

// A file that the app cannot read often brings its icon along as a picture, so pictures count only without files.
- (BOOL)takes:(NSPasteboard *)board {
    NSArray<NSURL *> *files = [self filesOn:board];
    if (files.count > 0) return [self pathsOf:files].length > 0;
    return [board availableTypeFromArray:@[ NSPasteboardTypePNG, NSPasteboardTypeTIFF ]] != nil;
}

- (NSData *)pngOn:(NSPasteboard *)board {
    NSData *png = [board dataForType:NSPasteboardTypePNG];
    if (png.length > 0) return png;
    NSData *tiff = [board dataForType:NSPasteboardTypeTIFF];
    if (tiff.length == 0) return nil;
    // One TIFF can hold the same picture for several densities.
    NSBitmapImageRep *best = nil;
    for (NSImageRep *rep in [NSBitmapImageRep imageRepsWithData:tiff]) {
        if ([rep isKindOfClass:NSBitmapImageRep.class] && rep.pixelsWide > best.pixelsWide) best = (NSBitmapImageRep *)rep;
    }
    return [best representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)drag {
    self.hovered = [self takes:drag.draggingPasteboard];
    return self.hovered ? NSDragOperationCopy : NSDragOperationNone;
}

- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)drag {
    (void)drag;
    return self.hovered ? NSDragOperationCopy : NSDragOperationNone;
}

- (void)draggingExited:(id<NSDraggingInfo>)drag {
    (void)drag;
    self.hovered = NO;
}

- (void)draggingEnded:(id<NSDraggingInfo>)drag {
    (void)drag;
    self.hovered = NO;
}

- (BOOL)performDragOperation:(id<NSDraggingInfo>)drag {
    self.hovered = NO;
    NSPoint at = [self placeOf:drag.draggingLocation];
    NSPasteboard *board = drag.draggingPasteboard;
    NSArray<NSURL *> *files = [self filesOn:board];
    if (files.count > 0) {
        NSData *paths = [self pathsOf:files];
        if (paths.length == 0) return NO;
        push(BLOOD_DRAW_MAC_FILES, at, 0.0, paths, paths.length);
        return YES;
    }
    NSData *png = [self pngOn:board];
    if (png.length == 0) return NO;
    push(BLOOD_DRAW_MAC_PNG, at, 0.0, png.length <= BLOOD_DRAW_MAC_MAX_PNG ? png : nil, png.length);
    return YES;
}

@end

// Marks the window that has a drop view, and holds that view.
static const char g_mark;

static NSWindow *find_window(bool marked) {
    for (NSWindow *w in NSApp.windows) {
        if (marked ? objc_getAssociatedObject(w, &g_mark) != nil
                   : w.isVisible && (w.styleMask & NSWindowStyleMaskTitled) && ![w isKindOfClass:NSPanel.class]) return w;
    }
    return nil;
}

bool blood_draw_mac_attach(const uint8_t *extensions, size_t extensions_len) {
    @autoreleasepool {
        blood_draw_mac_detach();
        NSWindow *window = find_window(false);
        NSString *endings = [[NSString alloc] initWithBytes:extensions length:extensions_len encoding:NSUTF8StringEncoding];
        if (!window.contentView || !endings) return false;
        os_unfair_lock_lock(&g_lock);
        g_queue = [NSMutableArray array];
        os_unfair_lock_unlock(&g_lock);

        BloodDrawDropView *view = [[BloodDrawDropView alloc] initWithFrame:window.contentView.bounds];
        view.extensions = [NSSet setWithArray:[endings componentsSeparatedByString:@" "]];
        view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [view registerForDraggedTypes:@[ NSPasteboardTypeFileURL, NSPasteboardTypePNG, NSPasteboardTypeTIFF ]];
        [window.contentView addSubview:view positioned:NSWindowBelow relativeTo:nil];
        objc_setAssociatedObject(window, &g_mark, view, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        __weak BloodDrawDropView *target = view;
        view.monitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMagnify | NSEventMaskSmartMagnify
                                                             handler:^NSEvent *(NSEvent *e) {
            BloodDrawDropView *v = target;
            if (!v || e.window != v.window) return e;
            NSPoint at = [v placeOf:e.locationInWindow];
            if (e.type == NSEventTypeSmartMagnify) {
                push(BLOOD_DRAW_MAC_SMART_ZOOM, at, 0.0, nil, 0);
            } else if (e.magnification != 0.0) {
                push(BLOOD_DRAW_MAC_MAGNIFY, at, e.magnification, nil, 0);
            }
            return nil;
        }];
        return true;
    }
}

void blood_draw_mac_detach(void) {
    @autoreleasepool {
        NSWindow *window = find_window(true);
        if (window) {
            BloodDrawDropView *view = objc_getAssociatedObject(window, &g_mark);
            [NSEvent removeMonitor:view.monitor];
            [view removeFromSuperview];
            objc_setAssociatedObject(window, &g_mark, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        os_unfair_lock_lock(&g_lock);
        g_queue = nil;
        g_taken = nil;
        os_unfair_lock_unlock(&g_lock);
    }
}

uint32_t blood_draw_mac_next(float *x, float *y, float *amount, uint64_t *payload_len) {
    @autoreleasepool {
        os_unfair_lock_lock(&g_lock);
        BloodDrawEvent *e = g_queue.firstObject;
        if (e) [g_queue removeObjectAtIndex:0];
        g_taken = e;
        os_unfair_lock_unlock(&g_lock);
        *x = (float)e.at.x;
        *y = (float)e.at.y;
        *amount = (float)e.amount;
        *payload_len = e.size;
        return e.kind;
    }
}

bool blood_draw_mac_payload(uint8_t *out, size_t out_len) {
    @autoreleasepool {
        os_unfair_lock_lock(&g_lock);
        NSData *payload = g_taken.payload;
        os_unfair_lock_unlock(&g_lock);
        if (!payload || payload.length != out_len) return false;
        [payload getBytes:out length:out_len];
        return true;
    }
}
