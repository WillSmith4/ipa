#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <stdbool.h>
#import <assert.h>
#import <math.h>

// Use a deterministic clock and fire the handler's own timers without sleeping.
static double now = 100;
static double CACurrentMediaTime(void) { return now; }
enum { BUTTON_LEFT = 1, BUTTON_RIGHT = 3, BUTTON_ACTION_PRESS = 7, BUTTON_ACTION_RELEASE = 8 };
static CGPoint cursor, click;
static int positions, presses, releases, relativeMoves;
static int hostSpeed = 1;
static void LiSendMouseMoveEvent(short dx, short dy) {
    assert(dx || dy);
    cursor.x += dx * hostSpeed;
    cursor.y += dy * hostSpeed;
    relativeMoves++;
}
static void LiSendMouseButtonEvent(int action, int button) {
    if (action == BUTTON_ACTION_PRESS) {
        assert(button == BUTTON_LEFT);
        click = cursor;
        presses++;
    } else if (button == BUTTON_LEFT) releases++;
}
static void LiSendMousePositionEventOrdered(short x, short y, short w, short h) {
    assert(x >= 0 && x < w && y >= 0 && y < h);
    cursor = CGPointMake(x, y);
    positions++;
}

@interface StreamView : NSObject
@property NSUInteger cursorPositionRevision;
@end
@implementation StreamView
- (CGSize)streamPixelSize { return CGSizeMake(1000, 800); }
- (CGRect)bounds { return CGRectMake(0, 0, 1000, 800); }
- (CGSize)getVideoAreaSize { return self.bounds.size; }
- (CGPoint)adjustCoordinatesForVideoArea:(CGPoint)p { return p; }
- (void)updateCursorLocation:(CGPoint)p isMouse:(BOOL)mouse { cursor = p; positions++; self.cursorPositionRevision++; }
- (void)updateSwipeDragCursorLocation:(CGPoint)p { cursor = p; positions++; self.cursorPositionRevision++; }
@end
@interface UIScreen : NSObject @end
@implementation UIScreen
+ (instancetype)mainScreen { return [self new]; }
- (CGRect)bounds { return CGRectMake(0, 0, 1000, 800); }
@end
@interface UITouch : NSObject
@property CGPoint point;
@property NSTimeInterval timestamp;
@end
@implementation UITouch
- (CGPoint)locationInView:(StreamView *)view { return self.point; }
@end
typedef NSSet UIEvent;
@interface UITouchUtil : NSObject @end
@implementation UITouchUtil
+ (NSSet *)touchesIn:(StreamView *)view from:(UIEvent *)event { return event; }
@end
@interface TemporarySettings : NSObject
@property BOOL passthroughGestures, delayLeftClick, holdTouchpadEnabled;
@property (copy) NSString *doubleTapDragAction;
@property (strong) NSNumber *edgeSlidingSensitivity, *leftClickDelayMs, *relativeTouchSlideThreshold, *mousePointerVelocityFactor;
@end
@implementation TemporarySettings @end
@interface TouchPadGestureHandler : NSObject @end
@implementation TouchPadGestureHandler
+ (void)cancel {}
+ (void)handleGestureIn:(StreamView *)view with:(UIEvent *)event {}
@end
@interface GestureDoubleTapDetection : NSObject @end
@implementation GestureDoubleTapDetection
+ (double)interval { return 0.2; }
+ (BOOL)isQuickTapFrom:(CGPoint)a to:(CGPoint)b elapsed:(double)t {
    return t < self.interval && hypot(a.x - b.x, a.y - b.y) <= 300;
}
@end
@interface GestureDoubleTapDragAction : NSObject
@property BOOL enabled, dragging;
@end
@implementation GestureDoubleTapDragAction
- (instancetype)initWithAction:(NSString *)action {
    if ((self = [super init])) self.enabled = ![action isEqualToString:@"NONE"];
    return self;
}
- (void)begin { self.dragging = YES; LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT); }
- (void)cancel {
    if (self.dragging) LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
    self.dragging = NO;
}
@end
@interface AbsoluteTouchHandler : NSObject @end
#include "AbsoluteHandler.inc"

static StreamView *view;
static AbsoluteTouchHandler *handler;
static UITouch *touch;
static NSSet *single;
static void down(int x, int y) {
    touch = [UITouch new];
    touch.point = CGPointMake(x, y);
    touch.timestamp = now;
    single = [NSSet setWithObject:touch];
    [handler touchesBegan:single withEvent:single];
}
static void moveTo(CGFloat x, CGFloat y) {
    touch.point = CGPointMake(x, y);
    [handler touchesMoved:single withEvent:single];
}
static void lift(void) {
    now += 0.04;
    [handler touchesEnded:single withEvent:single];
}
static void fire(NSString *key) {
    NSTimer *timer = [handler valueForKey:key];
    assert(timer.valid);
    [timer fire];
}
static void hold(void) {
    now += 0.65;
    fire(@"longPressTimer");
    assert([handler isHoldTouchpadActive]);
}
static void verifyTap(CGPoint target, BOOL doubleEnabled, BOOL restore) {
    now += 1;
    int before = presses, previous = positions;
    down(700, 500);
    moveTo(701, 501);
    assert(positions == previous);
    lift();
    if (doubleEnabled) {
        assert(before == presses);
        fire(@"tapConfirmationTimer");
    }
    assert(presses == before + 1 && CGPointEqualToPoint(click, target));
    assert(positions == previous + (restore ? 1 : 0));
    assert(![handler hasPendingHoldTap]);
    fire(@"holdClickRelease");
    now += 1;
    down(400, 300);
    assert(CGPointEqualToPoint(cursor, CGPointMake(400, 300)));
    lift();
    [handler touchesCancelled:single withEvent:nil];
}
int main(void) {
    @autoreleasepool {
        view = [StreamView new];
        TemporarySettings *settings = [TemporarySettings new];
        settings.relativeTouchSlideThreshold = @6;
        settings.mousePointerVelocityFactor = @2;
        for (int i = 0; i < 4; i++) {
            BOOL doubleEnabled = (i & 1) != 0;
            settings.doubleTapDragAction = doubleEnabled ? @"MOUSE_LEFT" : @"NONE";
            settings.delayLeftClick = (i & 2) != 0;
            settings.holdTouchpadEnabled = YES;
            handler = [[AbsoluteTouchHandler alloc] initWithView:view andSettings:settings];
            presses = releases = 0;
            down(100, 200);
            hold();
            int absoluteBefore = positions, relativeBefore = relativeMoves;
            moveTo(100.5, 200.5);
            assert(relativeMoves == relativeBefore);
            moveTo(101, 202);
            assert(relativeMoves == relativeBefore + 1);
            assert(CGPointEqualToPoint(cursor, CGPointMake(101, 201)));
            moveTo(126, 182);
            lift();
            // The test view is 1000 x 800. 25 * 1.28 = 32, -20 * 0.9 = -18.
            CGPoint target = CGPointMake(133, 183);
            assert(positions == absoluteBefore && relativeMoves == relativeBefore + 2);
            assert(CGPointEqualToPoint(cursor, target) && !presses && !releases);
            assert(![handler isHoldTouchpadActive] && [handler hasPendingHoldTap]);

            // A two-finger tap followed by UIKit camera/swipe cancellation.
            down(310, 120);
            NSSet *pair = [single setByAddingObject:[UITouch new]];
            [handler touchesBegan:pair withEvent:pair];
            [handler touchesEnded:pair withEvent:pair];
            down(350, 240);
            [handler touchesCancelled:single withEvent:nil];
            [view updateCursorLocation:CGPointMake(800, 600) isMouse:NO];
            assert(!presses && [handler hasPendingHoldTap]);
            // Legacy MOUSE_LEFT swipe is handled without UIKit cancellation.
            down(200, 300);
            now += 0.15;
            moveTo(450, 450);
            lift();
            assert([handler hasPendingHoldTap]);
            if (doubleEnabled) {
                down(300, 300);
                lift();
                down(310, 310);
                moveTo(400, 350);
                assert([handler isDoubleTapDragging]);
                lift();
                assert([handler hasPendingHoldTap] && ![handler isDoubleTapDragging]);
            }
            verifyTap(target, doubleEnabled, YES);

            down(100, 100);
            hold();
            lift();
            absoluteBefore = positions;
            down(600, 500);
            assert(positions == absoluteBefore && CGPointEqualToPoint(cursor, CGPointMake(100, 100)));
            hold();
            assert(positions == absoluteBefore && CGPointEqualToPoint(cursor, CGPointMake(100, 100)));
            // Simulate host acceleration. A direct tap must use the actual
            // pointer even when it differs from the client-side estimate.
            hostSpeed = 2;
            moveTo(625, 520);
            lift();
            hostSpeed = 1;
            assert(positions == absoluteBefore);
            verifyTap(CGPointMake(164, 136), doubleEnabled, NO);

            down(180, 160);
            hold();
            lift();
            down(440, 350);
            hold();
            lift();
            verifyTap(CGPointMake(180, 160), doubleEnabled, NO);

            // Repeated lifts accumulate relative motion from each new finger
            // sample. A subsequent swipe must not lose the combined target.
            down(100, 200);
            hold();
            moveTo(125, 220);
            lift();
            absoluteBefore = positions;
            down(700, 500);
            hold();
            moveTo(725, 480);
            lift();
            down(300, 400);
            hold();
            moveTo(275, 420);
            lift();
            assert(positions == absoluteBefore && CGPointEqualToPoint(cursor, CGPointMake(132, 218)));
            [view updateSwipeDragCursorLocation:CGPointMake(750, 650)];
            verifyTap(CGPointMake(132, 218), doubleEnabled, YES);

            down(120, 130);
            hold();
            lift();
            down(650, 540);
            lift();
            [handler touchesCancelled:single withEvent:nil];
            [handler resetHoldTouchpad];
            assert(![handler hasPendingHoldTap] && ![handler valueForKey:@"tapConfirmationTimer"]);
        }
        settings.holdTouchpadEnabled = NO;
        settings.delayLeftClick = NO;
        handler = [[AbsoluteTouchHandler alloc] initWithView:view andSettings:settings];
        presses = 0;
        down(100, 100);
        assert(presses == 1 && ![handler valueForKey:@"longPressTimer"]);
        lift();
        assert(![handler hasPendingHoldTap]);
        puts("Single Point hold touchpad tests passed");
    }
    return 0;
}
