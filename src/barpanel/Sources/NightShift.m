#import "Bridge.h"
#include <objc/message.h>
typedef struct { int hour; int minute; } NSTime;
typedef struct { NSTime fromTime; NSTime toTime; } NSSchedule;
typedef struct { BOOL active; BOOL enabled; BOOL sunSchedulePermitted; int mode; NSSchedule schedule; unsigned long long disableFlags; BOOL available; } NSStatus;

static id client(void) {
  static id c = nil;
  if (!c) {
    [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/CoreBrightness.framework"] load];
    Class C = NSClassFromString(@"CBBlueLightClient");
    if (C) c = [[C alloc] init];
  }
  return c;
}
BOOL NSGetStatus(BOOL *enabled, float *strength) {
  id c = client(); if (!c) return NO;
  NSStatus s = {0};
  if (!((BOOL(*)(id,SEL,NSStatus*))objc_msgSend)(c, NSSelectorFromString(@"getBlueLightStatus:"), &s)) return NO;
  if (enabled) *enabled = s.enabled;
  if (strength) ((BOOL(*)(id,SEL,float*))objc_msgSend)(c, NSSelectorFromString(@"getStrength:"), strength);
  return s.available;
}
BOOL NSSetEnabled(BOOL enabled) {
  id c = client(); if (!c) return NO;
  return ((BOOL(*)(id,SEL,BOOL))objc_msgSend)(c, NSSelectorFromString(@"setEnabled:"), enabled);
}
BOOL NSSetStrength(float strength) {
  id c = client(); if (!c) return NO;
  return ((BOOL(*)(id,SEL,float,BOOL))objc_msgSend)(c, NSSelectorFromString(@"setStrength:commit:"), strength, YES);
}

// MARK: - Keyboard backlight (CoreBrightness KeyboardBrightnessClient, private)
static id kbClient(void) {
  static id c = nil;
  if (!c) {
    [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/CoreBrightness.framework"] load];
    Class C = NSClassFromString(@"KeyboardBrightnessClient");
    if (C) c = [[C alloc] init];
  }
  return c;
}
static unsigned long long kbID(id c) {
  SEL s = NSSelectorFromString(@"copyKeyboardBacklightIDs");
  if (![c respondsToSelector:s]) return 1;
  NSArray *ids = ((NSArray *(*)(id, SEL))objc_msgSend)(c, s);
  return ids.count ? [ids[0] unsignedLongLongValue] : 1;
}
float KBGetBrightness(void) {
  id c = kbClient(); if (!c) return -1;
  SEL s = NSSelectorFromString(@"brightnessForKeyboard:");
  if (![c respondsToSelector:s]) return -1;
  return ((float (*)(id, SEL, unsigned long long))objc_msgSend)(c, s, kbID(c));
}
BOOL KBSetBrightness(float level) {
  id c = kbClient(); if (!c) return NO;
  SEL s = NSSelectorFromString(@"setBrightness:forKeyboard:");
  if (![c respondsToSelector:s]) return NO;
  if (level < 0) level = 0; if (level > 1) level = 1;
  // turn off "adjust in low light" so manual levels stick
  SEL a = NSSelectorFromString(@"enableAutoBrightness:forKeyboard:");
  if ([c respondsToSelector:a]) ((void (*)(id, SEL, BOOL, unsigned long long))objc_msgSend)(c, a, NO, kbID(c));
  return ((BOOL (*)(id, SEL, float, unsigned long long))objc_msgSend)(c, s, level, kbID(c));
}
