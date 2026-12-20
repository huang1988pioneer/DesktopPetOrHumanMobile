package com.pioneer.desktoppetorhumanmobile;

import android.content.pm.PackageManager;

final class OverlayLaunch {
    private OverlayLaunch() {}

    static boolean allowed(int[] notificationResults, boolean canDrawOverlays) {
        return canDrawOverlays && notificationResults.length == 1
                && notificationResults[0] == PackageManager.PERMISSION_GRANTED;
    }
}
