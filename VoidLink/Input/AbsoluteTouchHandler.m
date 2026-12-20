//
//  AbsoluteTouchHandler.m
//  Moonlight
//
//  Created by Cameron Gutman on 11/1/20.
//  Copyright © 2020 Moonlight Game Streaming Project. All rights reserved
//
//  Modified by True砖家 since 2024.6.1
//  Copyright © 2024 True砖家 @ Bilibili. All rights reserved
//

#import "AbsoluteTouchHandler.h"
#import "VoidLink-Swift.h"

#include <Limelight.h>
#include "../../moonlight-common/OrderedMousePosition.h"

// How long the finger must be stationary to start relative pointer movement
#define LONG_PRESS_ACTIVATION_DELAY 0.650f

// How far the finger can move before it cancels the pending hold
#define LONG_PRESS_ACTIVATION_DELTA 0.02f

// How long the double tap deadzone stays in effect between touch up and touch down
#define DOUBLE_TAP_DEAD_ZONE_DELAY 0.250f

// How far the finger can move before it can override the double tap deadzone
#define DOUBLE_TAP_DEAD_ZONE_DELTA 0.025f

static int mouseButtonForCursorMove = BUTTON_LEFT;

@implementation AbsoluteTouchHandler {
    NSUInteger inputGeneration;
    __weak StreamView* streamView;
    
    bool multiTouchesDetected;
    bool passthroughGestures;
    
    NSTimer* longPressTimer;
    UITouch* lastTouchDown;
    CGPoint lastTouchDownLocation;
    UITouch* lastTouchUp;
    CGPoint lastTouchUpLocation;
    
    UITouch* capturedTouch;
    
    CGPoint touchBeganLocation;
    CGPoint movingTouchLocation;

    NSTimeInterval touchBeganTimeStamp;
    NSTimeInterval leftClickTimeThreshold;
    
    // upper screen edge check
    bool touchPointSpawnedAtUpperScreenEdge;
    CGFloat slideGestureVerticalThreshold;
    CGFloat screenWidthWithThreshold;
    CGFloat _edgeTolerance;
    
    bool _delayMouseLeftClick;
    NSTimeInterval leftClickDelay;
    
    bool dragButtonDown;
    UInt8 currentTouchesCount;
    
    bool longPressTriggered;
    BOOL holdTouchpadEnabled;
    CGPoint previousSample, holdCursor;
    NSUInteger holdTargetRevision;
    // A completed hold survives other gestures. Only a confirmed single tap
    // consumes it. Keep the in-progress hold separate in case UIKit cancels it.
    BOOL hasHoldTarget, tapCandidate, possibleDoubleDrag;
    CGPoint holdTarget;
    NSTimer *tapConfirmationTimer;
    NSTimer *holdClickRelease;
    GestureDoubleTapDragAction *doubleTapDragAction;
    NSTimeInterval doubleTapTimestamp;
    CGPoint doubleTapLocation;
    BOOL pendingLeftClick;
    BOOL pendingLeftRelease;
}

- (id)initWithView:(StreamView*)view andSettings:(TemporarySettings*)settings {
    self = [self init];
    self->streamView = view;
    
    multiTouchesDetected = false;
    passthroughGestures = settings.passthroughGestures;
    
    _delayMouseLeftClick = settings.delayLeftClick;
    holdTouchpadEnabled = settings.holdTouchpadEnabled;
    doubleTapDragAction = [[GestureDoubleTapDragAction alloc] initWithAction:settings.doubleTapDragAction ?: @"MOUSE_LEFT"];
    // _delayMouseLeftClick = true;
    dragButtonDown = false;
    
    leftClickTimeThreshold = 0.1;
    
    // upper screen check
    _edgeTolerance = settings.edgeSlidingSensitivity.floatValue;
    slideGestureVerticalThreshold = CGRectGetHeight([[UIScreen mainScreen] bounds]) * 0.4;
    screenWidthWithThreshold = CGRectGetWidth([[UIScreen mainScreen] bounds]) - _edgeTolerance;
    self->touchPointSpawnedAtUpperScreenEdge = false;
        
    leftClickDelay = ((CGFloat)settings.leftClickDelayMs.intValue)/1000;
    
    return self;
}

- (BOOL)isDoubleTapDragging {
    return doubleTapDragAction.dragging || possibleDoubleDrag;
}

- (void)beginDoubleTapDrag {
    // Complete a delayed first click before starting the second touch's input.
    // Its queued release must never interrupt the new drag or custom chord.
    if (pendingLeftClick) LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
    if (pendingLeftClick || pendingLeftRelease) LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
    pendingLeftClick = pendingLeftRelease = NO;
    inputGeneration++;
    [longPressTimer invalidate];
    longPressTimer = nil;
    [doubleTapDragAction begin];
}

- (BOOL)isHoldTouchpadActive {
    return longPressTriggered;
}

- (BOOL)hasPendingHoldTap {
    return hasHoldTarget;
}

- (void)resetHoldTouchpad {
    hasHoldTarget = NO;
    [tapConfirmationTimer invalidate];
    tapConfirmationTimer = nil;
    [holdClickRelease fire];
}

- (void)sendOrderedHoldPosition:(CGPoint)point {
    CGSize size = streamView.streamPixelSize;
    LiSendMousePositionEventOrdered(point.x, point.y, size.width, size.height);
}

- (void)onLongPressStart:(NSTimer*)timer {
    if (timer != longPressTimer || !holdTouchpadEnabled || !capturedTouch ||
        multiTouchesDetected || dragButtonDown || ![self touchDidntMoveOnScreen:movingTouchLocation]) return;

    longPressTriggered = true;
    doubleTapTimestamp = 0;
    previousSample = movingTouchLocation;
    if (hasHoldTarget) {
        // Touch down was deferred in case this was the one-shot tap. A new
        // hold starts at the new finger, before its first relative movement.
        [streamView updateSwipeDragCursorLocation:previousSample];
    }
    CGPoint point = [streamView adjustCoordinatesForVideoArea:previousSample];
    CGSize area = [streamView getVideoAreaSize];
    CGSize size = streamView.streamPixelSize;
    holdCursor = CGPointMake(round(MIN(1, floor(point.x) / MAX(1, floor(area.width) - 1)) * (size.width - 1)),
                             round(MIN(1, floor(point.y) / MAX(1, floor(area.height) - 1)) * (size.height - 1)));
}

- (void)moveHoldTouchpad:(CGPoint)point {
    // Original Moonlight trackpad scaling. Keep the last emitted sample so
    // sub-pixel movement accumulates until at least one axis has a whole step.
    CGSize bounds = streamView.bounds.size;
    if (bounds.width <= 0 || bounds.height <= 0) return;
    int dx = (point.x - previousSample.x) * (1280.0 / bounds.width);
    int dy = (point.y - previousSample.y) * (720.0 / bounds.height);
    if (!dx && !dy) return;
    LiSendMouseMoveEvent(dx, dy);
    previousSample = point;

    // Only needed if another gesture repositions the pointer before the tap.
    // The host applies its own acceleration and doesn't report its final point.
    CGSize size = streamView.streamPixelSize;
    holdCursor.x = MIN(size.width - 1, MAX(0, holdCursor.x + dx));
    holdCursor.y = MIN(size.height - 1, MAX(0, holdCursor.y + dy));
}

- (void)confirmHoldTap {
    [tapConfirmationTimer invalidate];
    tapConfirmationTimer = nil;
    if (!hasHoldTarget) return;
    hasHoldTarget = NO;
    doubleTapTimestamp = 0;
    lastTouchUp = nil;
    // A direct tap must click the actual host cursor without any warp.
    if (streamView.cursorPositionRevision != holdTargetRevision) {
        [self sendOrderedHoldPosition:holdTarget];
    }
    LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
    holdClickRelease = [NSTimer timerWithTimeInterval:0.03 target:self
        selector:@selector(releaseHoldClick:) userInfo:nil repeats:NO];
    [[NSRunLoop mainRunLoop] addTimer:holdClickRelease forMode:NSRunLoopCommonModes];
}

- (void)releaseHoldClick:(NSTimer *)timer {
    holdClickRelease = nil;
    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
}

- (void)startPendingDoubleDrag {
    [tapConfirmationTimer invalidate];
    tapConfirmationTimer = nil;
    possibleDoubleDrag = tapCandidate = NO;
    [streamView updateSwipeDragCursorLocation:touchBeganLocation];
    pendingLeftClick = YES;
    [self beginDoubleTapDrag];
}

- (void)resolveHoldTap:(NSTimer *)timer {
    if (possibleDoubleDrag) [self startPendingDoubleDrag];
    else [self confirmHoldTap];
}

- (void)scheduleHoldTapResolution:(NSTimeInterval)delay {
    if (delay <= 0) {
        [self confirmHoldTap];
        return;
    }
    tapConfirmationTimer = [NSTimer timerWithTimeInterval:delay target:self
        selector:@selector(resolveHoldTap:) userInfo:nil repeats:NO];
    [[NSRunLoop mainRunLoop] addTimer:tapConfirmationTimer forMode:NSRunLoopCommonModes];
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    if (!touches.count) return;
    [holdClickRelease fire];
    longPressTriggered = false;

    if([UITouchUtil touchesIn:streamView from:event].count>=2){
        [tapConfirmationTimer invalidate];
        tapConfirmationTimer = nil;
        possibleDoubleDrag = tapCandidate = NO;
        [doubleTapDragAction cancel];
        doubleTapTimestamp = 0;
        multiTouchesDetected = true;
        [longPressTimer invalidate];
        longPressTimer = nil;
        return;
    }
    
    CGPoint initialPoint = [[touches anyObject] locationInView:streamView];
    if(initialPoint.y < slideGestureVerticalThreshold && (initialPoint.x < _edgeTolerance || initialPoint.x > screenWidthWithThreshold)) {
        self->touchPointSpawnedAtUpperScreenEdge = true;
        return; // we're done here. this touch event will not be sent to the remote PC.
    }
    
    touchPointSpawnedAtUpperScreenEdge = false; // reset this flag immediately if we get a touch event passing the check above, this fixes irresponsive touch after closing the command tool menu.

    // Ignore touch down events with more than one finger
    /*
    if ([[event allTouches] count] > 1) {
        return;
    }*/
    
    capturedTouch = [touches anyObject];
    CGPoint touchLocation = [capturedTouch locationInView:streamView];
    NSTimeInterval now = CACurrentMediaTime();
    BOOL doubleTapDrag = doubleTapDragAction.enabled &&
        [GestureDoubleTapDetection isQuickTapFrom:doubleTapLocation to:touchLocation elapsed:now - doubleTapTimestamp];
    if (tapConfirmationTimer) {
        [tapConfirmationTimer invalidate];
        tapConfirmationTimer = nil;
        if (doubleTapDrag) {
            // A second quick tap may still end without dragging. Give a
            // sustained second touch or movement priority over a single tap.
            possibleDoubleDrag = YES;
            [self scheduleHoldTapResolution:leftClickTimeThreshold];
        } else {
            [self confirmHoldTap];
            [holdClickRelease fire];
        }
    }
    tapCandidate = hasHoldTarget;
    doubleTapTimestamp = now;
    doubleTapLocation = touchLocation;
    
    touchBeganTimeStamp = capturedTouch.timestamp;
    
    // Don't reposition for finger down events within the deadzone. This makes double-clicking easier.
    if (!tapCandidate && (capturedTouch.timestamp - lastTouchUp.timestamp > DOUBLE_TAP_DEAD_ZONE_DELAY ||
        sqrt(pow((touchLocation.x / streamView.bounds.size.width) - (lastTouchUpLocation.x / streamView.bounds.size.width), 2) +
             pow((touchLocation.y / streamView.bounds.size.height) - (lastTouchUpLocation.y / streamView.bounds.size.height), 2)) > DOUBLE_TAP_DEAD_ZONE_DELTA)) {
       if(!multiTouchesDetected) [streamView updateCursorLocation:touchLocation isMouse:NO];
    }
    
    // Press the left button down
    if(doubleTapDrag && !possibleDoubleDrag) {
        [self beginDoubleTapDrag];
    }
    else if(!_delayMouseLeftClick && !holdTouchpadEnabled){
        LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT); //deprecated
    }
    
    // Off disables the existing stationary-hold timer.
    if (holdTouchpadEnabled && !doubleTapDrag) {
        longPressTimer = [NSTimer timerWithTimeInterval:LONG_PRESS_ACTIVATION_DELAY
                                                        target:self
                                                      selector:@selector(onLongPressStart:)
                                                      userInfo:nil
                                                       repeats:NO];
        // Keep the hold deadline active while the enclosing scroll view tracks
        // the finger, instead of waiting for the default run-loop mode to resume.
        [[NSRunLoop mainRunLoop] addTimer:longPressTimer forMode:NSRunLoopCommonModes];
    }
    
    lastTouchDown = capturedTouch;
    lastTouchDownLocation = touchLocation;
    movingTouchLocation = touchLocation;
    touchBeganLocation = touchLocation;
    currentTouchesCount = [UITouchUtil touchesIn:streamView from:event].count;
}

- (void)pauseLeftButtonDrag{
    if(dragButtonDown){
        LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
        dispatch_time_t delay = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC));
        dispatch_after(delay, dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, mouseButtonForCursorMove);
        });
    }
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
    
    if(touchPointSpawnedAtUpperScreenEdge) return; // we're done here. this touch event will not be sent to the remote PC.
    
    // Ignore touch move events with more than one finger
    /*
    if ([[event allTouches] count] > 1) {
        return;
    }*/
    
    NSSet* currentTouches = [UITouchUtil touchesIn:streamView from:event];
    currentTouchesCount = currentTouches.count;
    
    if(currentTouchesCount == 2){
        if(mouseButtonForCursorMove!=BUTTON_LEFT) LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, mouseButtonForCursorMove);
        if(passthroughGestures) [TouchPadGestureHandler handleGestureIn:streamView with:event];
    }
     
    if(currentTouchesCount > 1 || multiTouchesDetected) return;
    
    if(![currentTouches containsObject:capturedTouch]) return;
    
    movingTouchLocation = [capturedTouch locationInView:streamView];
    if (longPressTriggered) {
        [self moveHoldTouchpad:movingTouchLocation];
        return;
    }
    if (tapCandidate) {
        if ([self touchDidntMoveOnScreen:movingTouchLocation]) return;
        if (possibleDoubleDrag) [self startPendingDoubleDrag];
        else {
            tapCandidate = NO;
            doubleTapTimestamp = 0;
            [streamView updateSwipeDragCursorLocation:touchBeganLocation];
        }
    }
    if (doubleTapDragAction.dragging) {
        // Single Point keeps absolute pointer movement, with the selected drag
        // input already held. Do not start a second long-press/swipe action.
        [streamView updateCursorLocation:movingTouchLocation isMouse:NO];
        return;
    }
    
    // With immediate clicks enabled, defer the down only until this finger
    // becomes a drag or lifts. A stationary hold must never press a button.
    if (holdTouchpadEnabled && !_delayMouseLeftClick && !dragButtonDown &&
        ![self touchDidntMoveOnScreen:movingTouchLocation]) {
        [longPressTimer invalidate];
        longPressTimer = nil;
        LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
        dragButtonDown = true;
    }

    if (sqrt(pow((movingTouchLocation.x / streamView.bounds.size.width) - (lastTouchDownLocation.x / streamView.bounds.size.width), 2) +
             pow((movingTouchLocation.y / streamView.bounds.size.height) - (lastTouchDownLocation.y / streamView.bounds.size.height), 2)) > LONG_PRESS_ACTIVATION_DELTA) {
        // Moved too far since touch down. Cancel the long press timer.
        [longPressTimer invalidate];
        longPressTimer = nil;
        
        NSTimeInterval dragDelay = mouseButtonForCursorMove == BUTTON_LEFT ? leftClickTimeThreshold : 0;
        
        if(_delayMouseLeftClick && (CACurrentMediaTime()-touchBeganTimeStamp>dragDelay) && !dragButtonDown){
            LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, mouseButtonForCursorMove);
            dragButtonDown = true;
        }
    }
    
    [streamView updateCursorLocation:movingTouchLocation isMouse:NO];
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    [longPressTimer invalidate];
    longPressTimer = nil;
    if (doubleTapDragAction.dragging && [touches containsObject:capturedTouch]) {
        [doubleTapDragAction cancel];
        if (hasHoldTarget) doubleTapTimestamp = 0;
        lastTouchUp = capturedTouch;
        lastTouchUpLocation = [capturedTouch locationInView:streamView];
        capturedTouch = nil;
        dragButtonDown = false;
        return;
    }
    
    
    if(touchPointSpawnedAtUpperScreenEdge) return; // we're done here. this touch event will not be sent to the remote PC.
    
    if(multiTouchesDetected) {
        if([UITouchUtil touchesIn:streamView from:event].count == touches.count) multiTouchesDetected = false;
        return;
    };
    
    if([UITouchUtil touchesIn:streamView from:event].count == touches.count) multiTouchesDetected = false;
    
    // Only fire this logic if all touches have ended
    if ([touches containsObject:capturedTouch]) {
        // Cancel the long press timer
        [longPressTimer invalidate];
        longPressTimer = nil;
        
        // Remember this last touch for touch-down deadzoning
        CGPoint touchEndLocation = [capturedTouch locationInView:streamView];
        
        if (longPressTriggered) {
            holdTarget = holdCursor;
            holdTargetRevision = streamView.cursorPositionRevision;
            hasHoldTarget = YES;
            longPressTriggered = tapCandidate = NO;
            capturedTouch = nil;
            return;
        }
        if (tapCandidate) {
            tapCandidate = NO;
            if (possibleDoubleDrag) {
                possibleDoubleDrag = NO;
                [self confirmHoldTap];
                [holdClickRelease fire];
                [streamView updateSwipeDragCursorLocation:touchEndLocation];
            } else {
                if ((!_delayMouseLeftClick || CACurrentMediaTime() - touchBeganTimeStamp < leftClickTimeThreshold) &&
                    [self touchDidntMoveOnScreen:touchEndLocation]) {
                    // Only this one tap needs to rule out double-tap drag.
                    NSTimeInterval remaining = GestureDoubleTapDetection.interval - (CACurrentMediaTime() - doubleTapTimestamp);
                    [self scheduleHoldTapResolution:doubleTapDragAction.enabled ? remaining : 0];
                } else {
                    doubleTapTimestamp = 0;
                }
                capturedTouch = nil;
                return;
            }
        }
        if(_delayMouseLeftClick){
            if(CACurrentMediaTime()-touchBeganTimeStamp<leftClickTimeThreshold) {
                if(CACurrentMediaTime()-lastTouchUp.timestamp<0.15
                   && ![self isAdjacentPoints:touchEndLocation from:lastTouchUpLocation tolerance:30]) [streamView updateCursorLocation:touchEndLocation isMouse:NO];
                if([self touchDidntMoveOnScreen:touchEndLocation]) [self sendShortMouseLeftButtonClickEvent];
            }
            else{
                    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
                    if(mouseButtonForCursorMove!=BUTTON_LEFT) LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, mouseButtonForCursorMove);
                    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_RIGHT);
            }
        }
        else{
            if (holdTouchpadEnabled && !dragButtonDown) {
                LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
            }
            // Left button up on finger up
            LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);

            LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_RIGHT);
        }
                
        lastTouchUp = [touches anyObject];
        lastTouchUpLocation = [lastTouchUp locationInView:streamView];
        
        dragButtonDown = false;
    }
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    inputGeneration++;
    [tapConfirmationTimer invalidate];
    tapConfirmationTimer = nil;
    [holdClickRelease fire];
    longPressTriggered = possibleDoubleDrag = tapCandidate = NO;
    [doubleTapDragAction cancel];
    doubleTapTimestamp = 0;
    pendingLeftClick = pendingLeftRelease = NO;
    // Recognition of a camera gesture is a cancellation, never a click.
    [longPressTimer invalidate];
    longPressTimer = nil;
    [TouchPadGestureHandler cancel];
    multiTouchesDetected = false;
    dragButtonDown = false;
    capturedTouch = nil;
    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, mouseButtonForCursorMove);
    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_RIGHT);
}

- (void)sendShortMouseLeftButtonClickEvent{
    NSUInteger generation = inputGeneration;
    pendingLeftClick = YES;
    dispatch_time_t delayShort = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(leftClickDelay * NSEC_PER_SEC));
    dispatch_time_t delayLong = dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.03 * NSEC_PER_SEC));
    dispatch_after(delayShort, dispatch_get_main_queue(), ^{
        if (generation != self->inputGeneration) return;
        self->pendingLeftClick = NO;
        self->pendingLeftRelease = YES;
        LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
        dispatch_after(delayLong, dispatch_get_main_queue(), ^{
            if (generation != self->inputGeneration) return;
            self->pendingLeftRelease = NO;
            LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
            LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_RIGHT);
        });
    });
}

- (bool)touchDidntMoveOnScreen:(CGPoint)touchLocation{
    return [self isAdjacentPoints:touchLocation from:touchBeganLocation tolerance:3];
}

- (BOOL)isAdjacentPoints:(CGPoint)currentPoint from:(CGPoint)originalPoint tolerance:(CGFloat)tolerance {
    bool isAdjacent = hypotf(originalPoint.x - currentPoint.x, originalPoint.y - currentPoint.y) <= hypot(tolerance, tolerance);
    return isAdjacent;
}

+ (int)mouseButtonForCursorMove {
    return mouseButtonForCursorMove;
}

+ (void)setMouseButtonForCursorMove:(int)button {
    mouseButtonForCursorMove = button;
}

@end

