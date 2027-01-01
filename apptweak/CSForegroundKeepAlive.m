#define CS_TAG "keepalive"

#import "CSAppInternal.h"
#import "CSLog.h"
#import "CSRuntime.h"

// Single-window compatibility apps (no UIApplicationSceneManifest) run in
// transplant mode: their only root view controller is moved from the phone
// window onto the car window, but the process still follows the phone scene's
// lifecycle. When the phone locks, UIApplication drops to Inactive/Background
// and players such as Douyin pause themselves on that signal even though the
// head unit scene is still live and the car screen is still rendering.
//
// While a bridged car scene is present, report Active to app code that queries
// -[UIApplication applicationState], so the player does not pause on lock.
// Strictly gated on a live car scene: phone-only apps are never affected.
static UIApplicationState (*orig_applicationState)(id, SEL);

static UIApplicationState cs_applicationState(id self, SEL _cmd) {
    UIApplicationState state = orig_applicationState(self, _cmd);
    if (state == UIApplicationStateActive) return state;
    if (!CSIsBridgingForCar() || !CSHasActiveCarScene()) return state;
    CSLog("keepalive: reporting Active instead of %ld while a car scene is live",
          (long)state);
    return UIApplicationStateActive;
}

void CSInstallForegroundKeepAlive(void) {
    BOOL ok = CSSwizzleInstanceMethod(UIApplication.class,
                                      @selector(applicationState),
                                      (IMP)cs_applicationState,
                                      (IMP *)&orig_applicationState);
    CSLog("foreground keepalive installed=%d", ok);
}
