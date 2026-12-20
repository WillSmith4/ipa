//
//  OSCProfile.m
//  Moonlight
//
//  Created by Long Le on 12/22/22.
//  Copyright © 2022 Moonlight Game Streaming Project. All rights reserved.
//
//  Modified by True砖家 since 2024.6.24
//  Copyright © 2024 True砖家 @ Bilibili. All rights reserved.
//

#import "OSCProfile.h"
#import <math.h>
#import "VoidLink-Swift.h"

@implementation OSCProfileControls

+ (BOOL)supportsSecureCoding { return YES; }

- (instancetype)init {
    if ((self = [super init])) {
        _enablePinch = _holdTouchpadEnabled = _alwaysHideStatusBar = YES;
        _scrollSensitivity = _touchpadPinchSensitivity = _singlePointPinchSensitivity = 1;
        _twoFingerSlideSensitivity = _rotationSensitivity = 1;
        _doubleTapDragAction = @"MOUSE_LEFT";
        _twoFingerTapAction = @"MOUSE_RIGHT";
        _swipeAction = @"NONE";
        _pinchInAction = @"SCROLL_DOWN";
        _pinchOutAction = @"SCROLL_UP";
        _rotationAction = @"MOUSE_MIDDLE";
    }
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeBool:self.enablePinch forKey:@"enablePinch"];
    [coder encodeBool:self.touchpadCtrlDownForPinch forKey:@"touchpadCtrlDownForPinch"];
    [coder encodeBool:self.singlePointCtrlDownForPinch forKey:@"singlePointCtrlDownForPinch"];
    [coder encodeBool:self.passthroughGestures forKey:@"passthroughGestures"];
    [coder encodeBool:self.holdTouchpadEnabled forKey:@"holdTouchpadEnabled"];
    [coder encodeBool:self.alwaysHideStatusBar forKey:@"alwaysHideStatusBar"];
    [coder encodeDouble:self.scrollSensitivity forKey:@"scrollSensitivity"];
    [coder encodeDouble:self.touchpadPinchSensitivity forKey:@"touchpadPinchSensitivity"];
    [coder encodeDouble:self.singlePointPinchSensitivity forKey:@"singlePointPinchSensitivity"];
    [coder encodeDouble:self.twoFingerSlideSensitivity forKey:@"twoFingerSlideSensitivity"];
    [coder encodeDouble:self.rotationSensitivity forKey:@"rotationSensitivity"];
    [coder encodeObject:self.doubleTapDragAction forKey:@"doubleTapDragAction"];
    [coder encodeObject:self.twoFingerTapAction forKey:@"twoFingerTapAction"];
    [coder encodeObject:self.swipeAction forKey:@"swipeAction"];
    [coder encodeObject:self.pinchInAction forKey:@"pinchInAction"];
    [coder encodeObject:self.pinchOutAction forKey:@"pinchOutAction"];
    [coder encodeObject:self.rotationAction forKey:@"rotationAction"];
}

static double DecodeSensitivity(NSCoder *coder, NSString *key) {
    double value = [coder containsValueForKey:key] ? [coder decodeDoubleForKey:key] : 1;
    return isfinite(value) ? MIN(3, MAX(0, value)) : 1;
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    if ((self = [self init])) {
        if ([coder containsValueForKey:@"enablePinch"]) _enablePinch = [coder decodeBoolForKey:@"enablePinch"];
        if ([coder containsValueForKey:@"touchpadCtrlDownForPinch"]) _touchpadCtrlDownForPinch = [coder decodeBoolForKey:@"touchpadCtrlDownForPinch"];
        if ([coder containsValueForKey:@"singlePointCtrlDownForPinch"]) _singlePointCtrlDownForPinch = [coder decodeBoolForKey:@"singlePointCtrlDownForPinch"];
        if ([coder containsValueForKey:@"passthroughGestures"]) _passthroughGestures = [coder decodeBoolForKey:@"passthroughGestures"];
        if ([coder containsValueForKey:@"holdTouchpadEnabled"]) _holdTouchpadEnabled = [coder decodeBoolForKey:@"holdTouchpadEnabled"];
        if ([coder containsValueForKey:@"alwaysHideStatusBar"]) _alwaysHideStatusBar = [coder decodeBoolForKey:@"alwaysHideStatusBar"];
        _scrollSensitivity = DecodeSensitivity(coder, @"scrollSensitivity");
        _touchpadPinchSensitivity = DecodeSensitivity(coder, @"touchpadPinchSensitivity");
        _singlePointPinchSensitivity = DecodeSensitivity(coder, @"singlePointPinchSensitivity");
        _twoFingerSlideSensitivity = DecodeSensitivity(coder, @"twoFingerSlideSensitivity");
        _rotationSensitivity = DecodeSensitivity(coder, @"rotationSensitivity");
        if ([coder containsValueForKey:@"doubleTapDragAction"]) self.doubleTapDragAction = [coder decodeObjectOfClass:NSString.class forKey:@"doubleTapDragAction"] ?: _doubleTapDragAction;
        if ([coder containsValueForKey:@"twoFingerTapAction"]) self.twoFingerTapAction = [coder decodeObjectOfClass:NSString.class forKey:@"twoFingerTapAction"] ?: _twoFingerTapAction;
        if ([coder containsValueForKey:@"swipeAction"]) self.swipeAction = [coder decodeObjectOfClass:NSString.class forKey:@"swipeAction"] ?: _swipeAction;
        if ([coder containsValueForKey:@"pinchInAction"]) self.pinchInAction = [coder decodeObjectOfClass:NSString.class forKey:@"pinchInAction"] ?: _pinchInAction;
        if ([coder containsValueForKey:@"pinchOutAction"]) self.pinchOutAction = [coder decodeObjectOfClass:NSString.class forKey:@"pinchOutAction"] ?: _pinchOutAction;
        if ([coder containsValueForKey:@"rotationAction"]) self.rotationAction = [coder decodeObjectOfClass:NSString.class forKey:@"rotationAction"] ?: _rotationAction;
    }
    return self;
}

- (BOOL)isEqual:(id)object {
    if (object == self) return YES;
    if (![object isKindOfClass:OSCProfileControls.class]) return NO;
    OSCProfileControls *other = object;
    return self.enablePinch == other.enablePinch &&
           self.touchpadCtrlDownForPinch == other.touchpadCtrlDownForPinch &&
           self.singlePointCtrlDownForPinch == other.singlePointCtrlDownForPinch &&
           self.passthroughGestures == other.passthroughGestures &&
           self.holdTouchpadEnabled == other.holdTouchpadEnabled &&
           self.alwaysHideStatusBar == other.alwaysHideStatusBar &&
           (float)self.scrollSensitivity == (float)other.scrollSensitivity &&
           (float)self.touchpadPinchSensitivity == (float)other.touchpadPinchSensitivity &&
           (float)self.singlePointPinchSensitivity == (float)other.singlePointPinchSensitivity &&
           (float)self.twoFingerSlideSensitivity == (float)other.twoFingerSlideSensitivity &&
           (float)self.rotationSensitivity == (float)other.rotationSensitivity &&
           [self.doubleTapDragAction isEqualToString:other.doubleTapDragAction] &&
           [self.twoFingerTapAction isEqualToString:other.twoFingerTapAction] &&
           [self.swipeAction isEqualToString:other.swipeAction] &&
           [self.pinchInAction isEqualToString:other.pinchInAction] &&
           [self.pinchOutAction isEqualToString:other.pinchOutAction] &&
           [self.rotationAction isEqualToString:other.rotationAction];
}

- (NSUInteger)hash {
    return self.swipeAction.hash ^ self.rotationAction.hash ^ self.pinchInAction.hash;
}

- (id)copyWithZone:(NSZone *)zone {
    OSCProfileControls *copy = [[OSCProfileControls allocWithZone:zone] init];
    copy.enablePinch = self.enablePinch;
    copy.touchpadCtrlDownForPinch = self.touchpadCtrlDownForPinch;
    copy.singlePointCtrlDownForPinch = self.singlePointCtrlDownForPinch;
    copy.passthroughGestures = self.passthroughGestures;
    copy.holdTouchpadEnabled = self.holdTouchpadEnabled;
    copy.alwaysHideStatusBar = self.alwaysHideStatusBar;
    copy.scrollSensitivity = self.scrollSensitivity;
    copy.touchpadPinchSensitivity = self.touchpadPinchSensitivity;
    copy.singlePointPinchSensitivity = self.singlePointPinchSensitivity;
    copy.twoFingerSlideSensitivity = self.twoFingerSlideSensitivity;
    copy.rotationSensitivity = self.rotationSensitivity;
    copy.doubleTapDragAction = self.doubleTapDragAction;
    copy.twoFingerTapAction = self.twoFingerTapAction;
    copy.swipeAction = self.swipeAction;
    copy.pinchInAction = self.pinchInAction;
    copy.pinchOutAction = self.pinchOutAction;
    copy.rotationAction = self.rotationAction;
    return copy;
}

@end

@implementation OSCProfile

- (instancetype)init {
    if ((self = [super init])) _controls = [OSCProfileControls new];
    return self;
}

- (id) initWithName:(NSString*)name buttonStates:(NSMutableArray*)buttonStates isSelected:(BOOL)isSelected {
    if ((self = [self init])) {
        self.name = name;
        self.profileIdentifier = NSUUID.UUID.UUIDString;
        self.buttonStatesEncoded = buttonStates;
        self.isSelected = isSelected;
    }
    
    return self;
}

+ (BOOL) supportsSecureCoding {
    return YES;
}

- (void) encodeWithCoder:(NSCoder*)encoder {
    [encoder encodeObject:self.name forKey:@"name"];
    [encoder encodeObject:self.profileIdentifier forKey:@"profileIdentifier"];
    [encoder encodeObject:self.buttonStatesEncoded forKey:@"buttonStates"];
    [encoder encodeInt32:self.unfoldedExclusiveFolderSequence forKey:@"unfoldedExclusiveFolderSequence"];
    [encoder encodeObject:self.postExclusiveUnfoldedSequences forKey:@"postExclusiveUnfoldedSequences"];
    [encoder encodeBool:self.isSelected forKey:@"isSelected"];
    [encoder encodeBool:self.useBuiltinGyro forKey:@"useBuiltinGyro"];
    [encoder encodeBool:self.swapYawAndRoll forKey:@"swapYawAndRoll"];
    [encoder encodeInt64:self.mapGyroTo forKey:@"mapGyroTo"];
    [encoder encodeBool:self.yawPitchToRightStick forKey:@"yawPitchToRightStick"];
    [encoder encodeBool:self.rollToLeftStick forKey:@"rollToLeftStick"];
    [encoder encodeBool:self.synthesizePhysicalStick forKey:@"synthesizePhysicalStick"];
    [encoder encodeFloat:self.gyroSensitivityYaw forKey:@"gyroSensitivityYaw"];
    [encoder encodeFloat:self.gyroSensitivityPitch forKey:@"gyroSensitivityPitch"];
    [encoder encodeFloat:self.gyroSensitivityRoll forKey:@"gyroSensitivityRoll"];
    [encoder encodeFloat:self.accelSensitivityX forKey:@"accelSensitivityX"];
    [encoder encodeFloat:self.accelSensitivityY forKey:@"accelSensitivityY"];
    [encoder encodeFloat:self.accelSensitivityZ forKey:@"accelSensitivityZ"];
    [encoder encodeDouble:self.gyroToStickMinOffset forKey:@"gyroToStickMinOffset"];
    [encoder encodeDouble:self.physicalLeftStickMinOffset forKey:@"physicalLeftStickMinOffset"];
    [encoder encodeDouble:self.physicalRightStickMinOffset forKey:@"physicalRightStickMinOffset"];
    [encoder encodeInt:self.controllerGyroSwitchMode forKey:@"controllerGyroSwitchMode"];
    [encoder encodeBool:self.reverseGyroHoldButton forKey:@"reverseGyroHoldButton"];
    [encoder encodeInt:self.controllerGyroSwitchHold forKey:@"controllerGyroSwitchHold"];
    [encoder encodeInt:self.controllerGyroSwitchToggle forKey:@"controllerGyroSwitchToggle"];
    [encoder encodeFloat:self.pointerVelocityModeDivider forKey:@"pointerVelocityModeDivider"];
    [encoder encodeInt:self.touchMode forKey:@"touchMode"];
    [encoder encodeObject:self.controls forKey:@"profileControls"];
    [encoder encodeFloat:self.touchPointerVelocityFactor forKey:@"touchPointerVelocityFactor"];
    [encoder encodeCGPoint:self.normalizedStreamViewOffset forKey:@"normalizedStreamViewOffset"];
    [encoder encodeFloat:self.streamViewScale forKey:@"streamViewScale"];
    [encoder encodeFloat:self.dualSenseTransient forKey:@"dualSenseTransient"];
    [encoder encodeBool:self.gamepadOverlayEnabled forKey:@"gamepadOverlayEnabled"];
    
    [encoder encodeObject:self.pressureCurvePoints forKey:@"pressureCurvePoints"];
    // [encoder encodeObject:self.initialTouchPressureCurvePoints forKey:@"initialTouchPressureCurvePoints"];
    [encoder encodeInt:self.phase1StrokeSampleIndexEnd forKey:@"phase1StrokeSampleIndexEnd"];
    [encoder encodeInt:self.phase2StrokeSampleIndexEnd forKey:@"phase2StrokeSampleIndexEnd"];
    [encoder encodeDouble:self.strokeEqualizationStrength forKey:@"strokeEqualizationStrength"];
    [encoder encodeBool:self.pressureCurveEnabled forKey:@"pressureCurveEnabled"];
    [encoder encodeBool:self.doubleTapShorcutEnabled forKey:@"doubleTapShorcutEnabled"];
    [encoder encodeObject:self.brushShortcut forKey:@"brushShortcut"];
    [encoder encodeObject:self.eraserShortcut forKey:@"eraserShortcut"];
    [encoder encodeBool:self.squeezeShorcutEnabled forKey:@"squeezeShorcutEnabled"];
    [encoder encodeObject:self.squeezeStartShortcut forKey:@"squeezeStartShortcut"];
    [encoder encodeObject:self.squeezeEndShortcut forKey:@"squeezeEndShortcut"];
    [encoder encodeBool:self.pencilPausesNativeTouch forKey:@"pencilPausesNativeTouch"];
    [encoder encodeBool:self.disablePencilSlideGestures forKey:@"disablePencilSlideGestures"];
    [encoder encodeInt64:self.pencilAndHoverMode forKey:@"pencilHoverMode"];
}

- (id) initWithCoder:(NSCoder*)decoder {
    if (self = [super init]) {
        if ([decoder containsValueForKey:@"profileControls"]) {
            _controls = [decoder decodeObjectOfClass:OSCProfileControls.class forKey:@"profileControls"];
        }
        _needsControlsMigration = _controls == nil;
        if (_needsControlsMigration) _controls = [OSCProfileControls new];
        self.profileIdentifier = [decoder containsValueForKey:@"profileIdentifier"] ?
            [decoder decodeObjectOfClass:NSString.class forKey:@"profileIdentifier"] : nil;
        self.name =
            [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                    [NSString class],
                    nil]
                                       forKey:@"name"];
        self.buttonStatesEncoded =
            [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                    [NSMutableArray class],
                    [NSArray class],
                    [NSData class],
                    nil]
                                       forKey:@"buttonStates"];
        self.unfoldedExclusiveFolderSequence = [decoder containsValueForKey:@"unfoldedExclusiveFolderSequence"] ? [decoder decodeInt32ForKey:@"unfoldedExclusiveFolderSequence"] : -1;
        self.postExclusiveUnfoldedSequences = [decoder containsValueForKey:@"postExclusiveUnfoldedSequences"] ?
            [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                 [NSMutableSet class],
                 [NSSet class],
                 [NSNumber class],
                    nil]
                                    forKey:@"postExclusiveUnfoldedSequences"] :
            [NSSet set];
        self.isSelected = [decoder decodeBoolForKey:@"isSelected"];
        self.useBuiltinGyro = [decoder containsValueForKey:@"useBuiltinGyro"] ? [decoder decodeBoolForKey:@"useBuiltinGyro"] : true;
        self.swapYawAndRoll = [decoder containsValueForKey:@"swapYawAndRoll"] ? [decoder decodeBoolForKey:@"swapYawAndRoll"] : false;
        self.mapGyroTo = [decoder containsValueForKey:@"mapGyroTo"] ? [decoder decodeInt64ForKey:@"mapGyroTo"] : mapGyroToMouse;
        self.yawPitchToRightStick = [decoder containsValueForKey:@"yawPitchToRightStick"] ? [decoder decodeBoolForKey:@"yawPitchToRightStick"] : true;
        self.rollToLeftStick = [decoder containsValueForKey:@"rollToLeftStick"] ? [decoder decodeBoolForKey:@"rollToLeftStick"] : false;
        self.synthesizePhysicalStick = [decoder containsValueForKey:@"synthesizePhysicalStick"] ? [decoder decodeBoolForKey:@"synthesizePhysicalStick"] : true;
        self.gyroSensitivityYaw = [decoder containsValueForKey:@"gyroSensitivityYaw"] ? [decoder decodeFloatForKey:@"gyroSensitivityYaw"] : 1.0;
        self.gyroSensitivityPitch = [decoder containsValueForKey:@"gyroSensitivityPitch"] ? [decoder decodeFloatForKey:@"gyroSensitivityPitch"] : 1.0;
        self.gyroSensitivityRoll = [decoder containsValueForKey:@"gyroSensitivityRoll"] ? [decoder decodeFloatForKey:@"gyroSensitivityRoll"] : 1.0;
        self.accelSensitivityX = [decoder containsValueForKey:@"accelSensitivityX"] ? [decoder decodeFloatForKey:@"accelSensitivityX"] : 1.0;
        self.accelSensitivityY = [decoder containsValueForKey:@"accelSensitivityY"] ? [decoder decodeFloatForKey:@"accelSensitivityY"] : 1.0;
        self.accelSensitivityZ = [decoder containsValueForKey:@"accelSensitivityZ"] ? [decoder decodeFloatForKey:@"accelSensitivityZ"] : 1.0;
        self.gyroToStickMinOffset = [decoder containsValueForKey:@"gyroToStickMinOffset"] ? [decoder decodeDoubleForKey:@"gyroToStickMinOffset"] : 0;
        self.physicalLeftStickMinOffset = [decoder containsValueForKey:@"physicalLeftStickMinOffset"] ? [decoder decodeDoubleForKey:@"physicalLeftStickMinOffset"] : 0;
        self.physicalRightStickMinOffset = [decoder containsValueForKey:@"physicalRightStickMinOffset"] ? [decoder decodeDoubleForKey:@"physicalRightStickMinOffset"] : 0;
        self.controllerGyroSwitchMode = [decoder containsValueForKey:@"controllerGyroSwitchMode"] ? [decoder decodeIntForKey:@"controllerGyroSwitchMode"] : ControllerGyroSwitchDisabled;
        self.reverseGyroHoldButton = [decoder containsValueForKey:@"reverseGyroHoldButton"] ? [decoder decodeBoolForKey:@"reverseGyroHoldButton"] : false;
        self.controllerGyroSwitchHold = [decoder containsValueForKey:@"controllerGyroSwitchHold"] ? [decoder decodeIntForKey:@"controllerGyroSwitchHold"] : ControllerElementNull;
        self.controllerGyroSwitchToggle = [decoder containsValueForKey:@"controllerGyroSwitchToggle"] ? [decoder decodeIntForKey:@"controllerGyroSwitchToggle"] : ControllerElementNull;
        
        self.touchMode = [decoder containsValueForKey:@"touchMode"] ? [decoder decodeIntForKey:@"touchMode"] : NativeTouch;
        if(self.touchMode == NativeTouchOnly) self.touchMode = NativeTouch;
        
        self.pointerVelocityModeDivider = [decoder containsValueForKey:@"pointerVelocityModeDivider"] ? [decoder decodeFloatForKey:@"pointerVelocityModeDivider"] : 0.5;
        self.touchPointerVelocityFactor = [decoder containsValueForKey:@"touchPointerVelocityFactor"] ? [decoder decodeFloatForKey:@"touchPointerVelocityFactor"] : 1.0;
        
        self.normalizedStreamViewOffset = [decoder containsValueForKey:@"normalizedStreamViewOffset"] ? [decoder decodeCGPointForKey:@"normalizedStreamViewOffset"] : CGPointZero;
        self.streamViewScale = [decoder containsValueForKey:@"streamViewScale"] ? [decoder decodeFloatForKey:@"streamViewScale"] : 1.0;
        self.dualSenseTransient = [decoder containsValueForKey:@"dualSenseTransient"] ? [decoder decodeFloatForKey:@"dualSenseTransient"] : 1.0;

        self.gamepadOverlayEnabled = [decoder containsValueForKey:@"gamepadOverlayEnabled"] ? [decoder decodeBoolForKey:@"gamepadOverlayEnabled"] : false;

        self.pressureCurvePoints =
            [decoder containsValueForKey:@"pressureCurvePoints"]
            ? [decoder decodeObjectOfClasses:
                    [NSSet setWithObjects:
                    [NSArray class],
                    [NSNumber class],
                                    nil]
                                            forKey:@"pressureCurvePoints"]
            : @[@0.0, @0.0, @1.0, @1.0];
        
        /* self.initialTouchPressureCurvePoints =
            [decoder containsValueForKey:@"initialTouchPressureCurvePoints"]
            ? [decoder decodeObjectOfClasses:
                    [NSSet setWithObjects:
                    [NSArray class],
                    [NSNumber class],
                                    nil]
                                            forKey:@"initialTouchPressureCurvePoints"]
            : @[@0.0, @0.0, @1.0, @1.0]; */
        
        self.phase1StrokeSampleIndexEnd = [decoder containsValueForKey:@"phase1StrokeSampleIndexEnd"] ? [decoder decodeIntForKey:@"phase1StrokeSampleIndexEnd"] : 10;
        self.phase2StrokeSampleIndexEnd = [decoder containsValueForKey:@"phase2StrokeSampleIndexEnd"] ? [decoder decodeIntForKey:@"phase2StrokeSampleIndexEnd"] : 24;
        self.strokeEqualizationStrength = [decoder containsValueForKey:@"strokeEqualizationStrength"] ? [decoder decodeFloatForKey:@"strokeEqualizationStrength"] : 1.0;

        self.pressureCurveEnabled = [decoder containsValueForKey:@"pressureCurveEnabled"] ? [decoder decodeBoolForKey:@"pressureCurveEnabled"] : false;
        
        self.doubleTapShorcutEnabled = [decoder containsValueForKey:@"doubleTapShorcutEnabled"] ? [decoder decodeBoolForKey:@"doubleTapShorcutEnabled"] : false;
        self.brushShortcut =
        [decoder containsValueForKey:@"brushShortcut"]
        ? [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                    [NSString class],
                    nil]
                                       forKey:@"brushShortcut"]
        : @"";
        
        self.eraserShortcut =
        [decoder containsValueForKey:@"eraserShortcut"]
        ? [decoder decodeObjectOfClasses:
            [NSSet setWithObjects:
                [NSString class],
                nil]
                                   forKey:@"eraserShortcut"]
        : @"";
        
        self.squeezeShorcutEnabled = [decoder containsValueForKey:@"squeezeShorcutEnabled"] ? [decoder decodeBoolForKey:@"squeezeShorcutEnabled"] : false;
        self.squeezeStartShortcut =
        [decoder containsValueForKey:@"squeezeStartShortcut"]
        ? [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                    [NSString class],
                    nil]
                                       forKey:@"squeezeStartShortcut"]
        : @"";
        
        self.squeezeEndShortcut =
        [decoder containsValueForKey:@"squeezeEndShortcut"]
        ? [decoder decodeObjectOfClasses:
                [NSSet setWithObjects:
                    [NSString class],
                    nil]
                                       forKey:@"squeezeEndShortcut"]
        : @"";

        self.pencilPausesNativeTouch = [decoder containsValueForKey:@"pencilPausesNativeTouch"] ? [decoder decodeBoolForKey:@"pencilPausesNativeTouch"] : false;
        self.disablePencilSlideGestures = [decoder containsValueForKey:@"disablePencilSlideGestures"] ? [decoder decodeBoolForKey:@"disablePencilSlideGestures"] : false;
        self.pencilAndHoverMode = [decoder containsValueForKey:@"pencilHoverMode"] ? [decoder decodeInt64ForKey:@"pencilHoverMode"] : pencilOnly;
    }
    
    return self;
}

- (nonnull id)mutableCopyWithZone:(nullable NSZone *)zone {
    OSCProfile *copy = [[[self class] allocWithZone:zone] init];
    copy.profileIdentifier = self.profileIdentifier;
    copy.name = [self.name mutableCopy]; // NSString → NSMutableString
    copy.buttonStatesEncoded = [[NSMutableArray alloc] initWithArray:self.buttonStatesEncoded copyItems:YES];
    copy.unfoldedExclusiveFolderSequence = self.unfoldedExclusiveFolderSequence;
    copy.postExclusiveUnfoldedSequences = [self.postExclusiveUnfoldedSequences copy];
    copy.isSelected = self.isSelected;
    copy.useBuiltinGyro = self.useBuiltinGyro;
    copy.swapYawAndRoll = self.swapYawAndRoll;
    copy.mapGyroTo = self.mapGyroTo;
    copy.yawPitchToRightStick = self.yawPitchToRightStick;
    copy.rollToLeftStick = self.rollToLeftStick;
    copy.synthesizePhysicalStick = self.synthesizePhysicalStick;
    copy.gyroSensitivityYaw = self.gyroSensitivityYaw;
    copy.gyroSensitivityPitch = self.gyroSensitivityPitch;
    copy.gyroSensitivityRoll = self.gyroSensitivityRoll;
    copy.accelSensitivityX = self.accelSensitivityX;
    copy.accelSensitivityY = self.accelSensitivityY;
    copy.accelSensitivityZ = self.accelSensitivityZ;
    copy.gyroToStickMinOffset = self.gyroToStickMinOffset;
    copy.physicalLeftStickMinOffset = self.physicalLeftStickMinOffset;
    copy.physicalRightStickMinOffset = self.physicalRightStickMinOffset;
    copy.controllerGyroSwitchMode = self.controllerGyroSwitchMode;
    copy.reverseGyroHoldButton = self.reverseGyroHoldButton;
    copy.controllerGyroSwitchHold = self.controllerGyroSwitchHold;
    copy.controllerGyroSwitchToggle = self.controllerGyroSwitchToggle;
    copy.touchMode = self.touchMode;
    copy.controls = [self.controls copy];
    copy.pointerVelocityModeDivider = self.pointerVelocityModeDivider;
    copy.touchPointerVelocityFactor = self.touchPointerVelocityFactor;
    copy.normalizedStreamViewOffset = self.normalizedStreamViewOffset;
    copy.streamViewScale = self.streamViewScale;
    copy.gamepadOverlayEnabled = self.gamepadOverlayEnabled;
    copy.pressureCurvePoints = [[NSMutableArray alloc] initWithArray:self.pressureCurvePoints copyItems:YES];
    // copy.initialTouchPressureCurvePoints = [[NSMutableArray alloc] initWithArray:self.initialTouchPressureCurvePoints copyItems:YES];
    copy.phase1StrokeSampleIndexEnd = self.phase1StrokeSampleIndexEnd;
    copy.phase2StrokeSampleIndexEnd = self.phase2StrokeSampleIndexEnd;
    copy.strokeEqualizationStrength = self.strokeEqualizationStrength;
    copy.pressureCurveEnabled = self.pressureCurveEnabled;
    copy.doubleTapShorcutEnabled = self.doubleTapShorcutEnabled;
    copy.brushShortcut = [self.brushShortcut mutableCopy]; // NSString → NSMutableString
    copy.eraserShortcut = [self.eraserShortcut mutableCopy]; // NSString → NSMutableString
    copy.squeezeShorcutEnabled = self.squeezeShorcutEnabled;
    copy.squeezeStartShortcut = [self.squeezeStartShortcut mutableCopy]; // NSString → NSMutableString
    copy.squeezeEndShortcut = [self.squeezeEndShortcut mutableCopy]; // NSString → NSMutableString
    copy.pencilPausesNativeTouch = self.pencilPausesNativeTouch;
    copy.disablePencilSlideGestures = self.disablePencilSlideGestures;
    copy.pencilAndHoverMode = self.pencilAndHoverMode;
    return copy;
}

@end
