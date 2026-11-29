// bp — tiny, instant client for BarPanel: posts "args…" as the command notification.
// (The full barpanel binary loads SwiftUI just to post this, which added visible lag.)
#include <CoreFoundation/CoreFoundation.h>
#include <string.h>
int main(int argc, char **argv) {
  if (argc < 2) return 1;
  char buf[1024] = {0};
  for (int i = 1; i < argc; i++) {
    if (i > 1) strlcat(buf, " ", sizeof buf);
    strlcat(buf, argv[i], sizeof buf);
  }
  CFStringRef obj = CFStringCreateWithCString(NULL, buf, kCFStringEncodingUTF8);
  CFNotificationCenterPostNotification(CFNotificationCenterGetDistributedCenter(),
      CFSTR("local.barpanel.command"), obj, NULL, true);
  CFRelease(obj);
  return 0;
}
