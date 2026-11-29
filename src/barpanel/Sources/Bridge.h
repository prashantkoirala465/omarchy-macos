// Private macOS APIs used by barpanel (Night Shift).
#import <Foundation/Foundation.h>
BOOL NSGetStatus(BOOL *enabled, float *strength);
BOOL NSSetEnabled(BOOL enabled);
BOOL NSSetStrength(float strength);
// Keyboard backlight (CoreBrightness KeyboardBrightnessClient). Returns -1 if unavailable.
float KBGetBrightness(void);
BOOL KBSetBrightness(float level);
