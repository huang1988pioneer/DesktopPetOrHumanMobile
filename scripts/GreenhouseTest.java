package com.pioneer.desktoppetorhumanmobile;

import android.content.pm.PackageManager;
import java.io.File;
import javax.imageio.ImageIO;

// From the repository root, compile with CharacterRoster.java and OverlayLaunch.java
// against android.jar, then run com.pioneer.desktoppetorhumanmobile.GreenhouseTest with -ea.
public class GreenhouseTest {
    public static void main(String[] args) throws Exception {
        if (!GreenhouseTest.class.desiredAssertionStatus()) throw new IllegalStateException("Use -ea");
        int[] granted = {PackageManager.PERMISSION_GRANTED};
        assert OverlayLaunch.allowed(granted, true);
        assert !OverlayLaunch.allowed(granted, false);
        assert !OverlayLaunch.allowed(new int[]{PackageManager.PERMISSION_DENIED}, true);
        assert !OverlayLaunch.allowed(new int[0], true);

        int count = CharacterRoster.IDS.length;
        assert count == CharacterRoster.NAMES.length;
        assert CharacterRoster.clampIndex(-1) == 0;
        assert CharacterRoster.clampIndex(count) == count - 1;
        for (int i = 0; i < count; i++) {
            assert CharacterRoster.clampIndex(i) == i;
            File preview = new File("app/src/main/res/drawable-nodpi", CharacterRoster.IDS[i] + "_idle.png");
            assert ImageIO.read(preview) != null : preview;
        }
        System.out.println("Passed permission checks and " + count + " previews");
    }
}
