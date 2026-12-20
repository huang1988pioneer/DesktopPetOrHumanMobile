package com.pioneer.desktoppetorhumanmobile;

import static com.pioneer.desktoppetorhumanmobile.Greenhouse.*;
import static android.view.ViewGroup.LayoutParams.MATCH_PARENT;
import static android.view.ViewGroup.LayoutParams.WRAP_CONTENT;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.AppOpsManager;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.res.ColorStateList;
import android.graphics.Matrix;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.ImageButton;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Switch;
import android.widget.TextView;
import java.beans.PropertyChangeListener;

public class MainActivity extends Activity {
    private static final int NOTIFICATION_REQUEST = 12;
    private final int[] art = new int[CharacterRoster.IDS.length];
    private final LinearLayout[] tiles = new LinearLayout[art.length];
    private final TextView[] checks = new TextView[art.length];
    private PetPreferences preferences;
    private LinearLayout content;
    private HorizontalScrollView rail;
    private ImageView hero;
    private TextView name, status, position, accessState;
    private Button primary, restricted;
    private Switch pin;

    private final PropertyChangeListener serviceChanges = event -> refresh();
    private final SharedPreferences.OnSharedPreferenceChangeListener selectionChanges = (prefs, key) -> {
        if (PetPreferences.CHARACTER_INDEX.equals(key) || PetPreferences.STAY_ON_TOP.equals(key)) {
            refresh();
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        preferences = new PetPreferences(this);
        for (int i = 0; i < art.length; i++) {
            art[i] = getResources().getIdentifier(CharacterRoster.IDS[i] + "_idle", "drawable", getPackageName());
        }
        buildLauncher();
    }

    @Override
    protected void onStart() {
        super.onStart();
        preferences.listen(selectionChanges);
        OverlayPetService.stateChanges.addPropertyChangeListener(serviceChanges);
    }

    @Override protected void onResume() { super.onResume(); refresh(); }

    @Override protected void onStop() {
        OverlayPetService.stateChanges.removePropertyChangeListener(serviceChanges);
        preferences.unlisten(selectionChanges);
        super.onStop();
    }

    private void buildLauncher() {
        getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR
                | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR | View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        getWindow().setNavigationBarColor(PAPER);
        getWindow().setStatusBarColor(PAPER);
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(PAPER);
        scroll.setFillViewport(true);
        scroll.setVerticalScrollBarEnabled(false);
        scroll.setOnApplyWindowInsetsListener((view, insets) -> {
            view.setPadding(insets.getSystemWindowInsetLeft(), insets.getSystemWindowInsetTop(),
                    insets.getSystemWindowInsetRight(), insets.getSystemWindowInsetBottom());
            return insets;
        });
        content = column();
        content.setPadding(dp(20), dp(18), dp(20), dp(28));
        FrameLayout center = new FrameLayout(this);
        int width = Math.min(getResources().getDisplayMetrics().widthPixels, dp(600));
        center.addView(content, new FrameLayout.LayoutParams(width, WRAP_CONTENT, Gravity.TOP | Gravity.CENTER_HORIZONTAL));
        scroll.addView(center);
        setContentView(scroll);
        buildHeader();
        buildHero();
        buildRoster();
        buildSettings();
    }

    private void buildHeader() {
        LinearLayout header = row();
        ImageView mark = new ImageView(this);
        mark.setImageResource(R.drawable.ic_greenhouse);
        mark.setScaleType(ImageView.ScaleType.CENTER);
        mark.setBackground(shape(FOREST, 13, 0));
        header.addView(mark, new LinearLayout.LayoutParams(dp(43), dp(43)));
        TextView title = label("桌寵溫室", 25, INK, true);
        title.setPadding(dp(11), 0, 0, 0);
        header.addView(title, flexible());
        ImageButton guide = new ImageButton(this);
        guide.setImageResource(R.drawable.ic_guide);
        guide.setContentDescription("互動指南");
        guide.setBackground(ripple(SURFACE, 24, LINE));
        guide.setOnClickListener(v -> new AlertDialog.Builder(this)
                .setTitle("互動指南")
                .setMessage("輕點夥伴，聽牠說話。連點兩下，和牠玩耍。\n\n拖曳可以移動位置，雙指張合可以調整大小。\n\n長按夥伴開啟選單，可以換角色、餵食或讓牠休息。")
                .setPositiveButton("知道了", null).show());
        header.addView(guide, new LinearLayout.LayoutParams(dp(48), dp(48)));
        content.addView(header);
    }

    private void buildHero() {
        LinearLayout card = column();
        card.setBackground(shape(FOREST, 22, 0));
        card.setClipToOutline(true);
        content.addView(card, section(18));
        FrameLayout stage = new FrameLayout(this);
        ImageView backdrop = new ImageView(this);
        backdrop.setImageResource(R.drawable.greenhouse_scene);
        backdrop.setScaleType(ImageView.ScaleType.CENTER_CROP);
        stage.addView(backdrop, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
        hero = new ImageView(this);
        hero.setScaleType(ImageView.ScaleType.FIT_CENTER);
        hero.setPadding(0, dp(14), 0, dp(9));
        stage.addView(hero, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
        status = label("", 12, FOREST, true);
        status.setPadding(dp(10), dp(4), dp(10), dp(4));
        status.setBackground(shape(SURFACE, 16, 0));
        FrameLayout.LayoutParams badge = new FrameLayout.LayoutParams(WRAP_CONTENT, WRAP_CONTENT, Gravity.TOP | Gravity.START);
        badge.setMargins(dp(12), dp(12), dp(12), 0);
        stage.addView(status, badge);
        card.addView(stage, new LinearLayout.LayoutParams(MATCH_PARENT, dp(228)));
        LinearLayout footer = row();
        footer.setPadding(dp(16), dp(12), dp(14), dp(14));
        LinearLayout identity = column();
        identity.addView(label("目前夥伴", 12, MINT, false));
        name = label("", 25, SURFACE, true);
        identity.addView(name);
        footer.addView(identity, flexible());
        primary = button("", MINT, FOREST, 0);
        primary.setOnClickListener(v -> handlePrimary());
        footer.addView(primary);
        card.addView(footer);
    }

    private void buildRoster() {
        LinearLayout heading = row();
        heading.addView(label("夥伴圖鑑", 21, INK, true), flexible());
        position = label("", 13, MUTED, true);
        position.setTypeface(Typeface.MONOSPACE);
        heading.addView(position);
        content.addView(heading, section(24));
        rail = new HorizontalScrollView(this);
        rail.setHorizontalScrollBarEnabled(false);
        LinearLayout strip = row();
        for (int i = 0; i < art.length; i++) {
            final int index = i;
            LinearLayout tile = column();
            tiles[i] = tile;
            tile.setGravity(Gravity.CENTER_HORIZONTAL);
            tile.setPadding(dp(4), dp(4), dp(4), dp(5));
            tile.setContentDescription(CharacterRoster.NAMES[i]);
            tile.setFocusable(true);
            tile.setOnClickListener(v -> preferences.saveCharacterIndex(index));
            FrameLayout portrait = new FrameLayout(this);
            portrait.setBackground(shape(PORTRAITS[i % PORTRAITS.length], 11, 0));
            portrait.setClipToOutline(true);
            ImageView image = new ImageView(this);
            image.setImageResource(art[i]);
            image.setScaleType(ImageView.ScaleType.MATRIX);
            image.addOnLayoutChangeListener((view, l, t, r, b, ol, ot, or, ob) -> {
                float scale = (r - l) * 2f / image.getDrawable().getIntrinsicWidth();
                Matrix crop = new Matrix();
                crop.setScale(scale, scale);
                crop.postTranslate(-(r - l) / 2f, dp(1));
                image.setImageMatrix(crop);
            });
            portrait.addView(image, new FrameLayout.LayoutParams(MATCH_PARENT, MATCH_PARENT));
            TextView check = label("✓", 12, SURFACE, true);
            checks[i] = check;
            check.setGravity(Gravity.CENTER);
            check.setBackground(shape(FOREST, 12, 0));
            FrameLayout.LayoutParams mark = new FrameLayout.LayoutParams(dp(21), dp(21), Gravity.BOTTOM | Gravity.END);
            mark.setMargins(0, 0, dp(3), dp(3));
            portrait.addView(check, mark);
            tile.addView(portrait, new LinearLayout.LayoutParams(MATCH_PARENT, dp(65)));
            TextView caption = label(CharacterRoster.NAMES[i], 13, INK, true);
            caption.setGravity(Gravity.CENTER);
            tile.addView(caption, section(5));
            LinearLayout.LayoutParams cell = new LinearLayout.LayoutParams(dp(84), WRAP_CONTENT);
            cell.setMarginEnd(i == art.length - 1 ? 0 : dp(7));
            strip.addView(tile, cell);
        }
        rail.addView(strip);
        content.addView(rail, section(10));
    }

    private void buildSettings() {
        content.addView(label("桌面設定", 21, INK, true), section(24));
        LinearLayout settings = column();
        settings.setBackground(shape(SURFACE, 16, LINE));
        settings.setPadding(dp(15), dp(3), dp(15), dp(5));
        content.addView(settings, section(10));

        pin = new Switch(this);
        pin.setText("浮窗置頂");
        pin.setTextSize(16);
        pin.setTextColor(INK);
        pin.setMinHeight(dp(54));
        pin.setOnCheckedChangeListener((view, checked) -> {
            if (checked == preferences.isStayOnTop()) return;
            preferences.saveStayOnTop(checked);
            if (OverlayPetService.running) {
                Intent intent = new Intent(this, OverlayPetService.class);
                intent.setAction(OverlayPetService.ACTION_SET_STAY_ON_TOP);
                intent.putExtra(OverlayPetService.EXTRA_STAY_ON_TOP, checked);
                startService(intent);
            }
        });
        settings.addView(pin);
        View divider = new View(this);
        divider.setBackgroundColor(LINE);
        settings.addView(divider, new LinearLayout.LayoutParams(MATCH_PARENT, dp(1)));
        LinearLayout usage = row();
        usage.setPadding(0, dp(11), 0, dp(11));
        usage.setBackground(ripple(SURFACE, 6, 0));
        usage.setFocusable(true);
        usage.setOnClickListener(v -> requestUsageAccess());
        LinearLayout info = column();
        info.addView(label("切換 App 時聊天", 16, INK, true));
        info.addView(label("選用，需要使用量資料存取權", 13, MUTED, false));
        usage.addView(info, flexible());
        accessState = label("", 13, FOREST, true);
        usage.addView(accessState);
        settings.addView(usage);
        restricted = button("權限受限？開啟應用程式資訊", PAPER, MUTED, LINE);
        restricted.setSingleLine(false);
        restricted.setHorizontallyScrolling(false);
        restricted.setOnClickListener(v -> new AlertDialog.Builder(this)
                .setTitle("允許受限制的設定")
                .setMessage("在應用程式資訊右上角點選 ⋮，選擇「允許受限制的設定」，再回來開啟使用量資料存取。")
                .setPositiveButton("前往設定", (d, w) -> openAppDetailsSettings())
                .setNegativeButton("取消", null).show());
        content.addView(restricted, section(8));
    }

    private void refresh() {
        int index = CharacterRoster.clampIndex(preferences.characterIndex());
        hero.setImageResource(art[index]);
        name.setText(CharacterRoster.NAMES[index]);
        position.setText(String.format(java.util.Locale.ROOT, "%02d / %02d", index + 1, art.length));
        for (int i = 0; i < tiles.length; i++) {
            boolean selected = i == index;
            tiles[i].setSelected(selected);
            tiles[i].setBackground(ripple(selected ? MINT : SURFACE, 15, selected ? FOREST : LINE));
            checks[i].setVisibility(selected ? View.VISIBLE : View.INVISIBLE);
        }
        // Keep the current portrait in view when the overlay picker or a restored selection changes it.
        rail.post(() -> {
            View tile = tiles[index];
            int left = tile.getLeft();
            int right = tile.getRight() - rail.getWidth();
            rail.scrollTo(Math.max(right, Math.min(rail.getScrollX(), left)), 0);
        });
        boolean running = OverlayPetService.running;
        boolean pinned = preferences.isStayOnTop();
        status.setText(running ? (pinned ? "●  陪伴中" : "●  已隱藏") : "○  待機中");
        primary.setText(running ? "停止桌寵" : hasOverlayPermission() ? "啟動桌寵" : "允許浮窗");
        pin.setChecked(pinned);
        boolean access = hasUsageAccess();
        accessState.setText(access ? "已開啟  ›" : "設定  ›");
        restricted.setVisibility(access ? View.GONE : View.VISIBLE);
    }

    private void handlePrimary() {
        if (OverlayPetService.running) {
            stopService(new Intent(this, OverlayPetService.class));
        } else if (!hasOverlayPermission()) {
            openPermissionSettings(new Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + getPackageName())));
        } else if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED && !getPreferences(MODE_PRIVATE).getBoolean("notificationAsked", false)) {
            requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, NOTIFICATION_REQUEST);
        } else {
            startPetOverlay();
        }
    }

    @Override
    public void onRequestPermissionsResult(int code, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(code, permissions, results);
        if (code != NOTIFICATION_REQUEST || results.length == 0) return;
        // After denial, allow a later explicit start without optional notifications.
        getPreferences(MODE_PRIVATE).edit().putBoolean("notificationAsked", true).apply();
        if (OverlayLaunch.allowed(results, hasOverlayPermission())) startPetOverlay();
    }

    private boolean hasOverlayPermission() { return Settings.canDrawOverlays(this); }

    private boolean hasUsageAccess() {
        AppOpsManager ops = (AppOpsManager) getSystemService(APP_OPS_SERVICE);
        return ops != null && ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS,
                android.os.Process.myUid(), getPackageName()) == AppOpsManager.MODE_ALLOWED;
    }

    private void requestUsageAccess() {
        openPermissionSettings(new Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS));
    }

    private void openPermissionSettings(Intent intent) {
        try {
            startActivity(intent);
        } catch (android.content.ActivityNotFoundException | SecurityException e) {
            openAppDetailsSettings();
        }
    }

    private void openAppDetailsSettings() {
        try {
            startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName())));
        } catch (android.content.ActivityNotFoundException | SecurityException e) {
            android.widget.Toast.makeText(this, "無法開啟設定，請手動前往系統設定", android.widget.Toast.LENGTH_LONG).show();
        }
    }

    private void startPetOverlay() {
        startForegroundService(new Intent(this, OverlayPetService.class));
        moveTaskToBack(true);
    }

    private LinearLayout column() {
        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        return layout;
    }

    private LinearLayout row() {
        LinearLayout layout = new LinearLayout(this);
        layout.setGravity(Gravity.CENTER_VERTICAL);
        return layout;
    }

    private TextView label(String text, int size, int color, boolean bold) {
        TextView view = new TextView(this);
        view.setText(text);
        view.setTextSize(size);
        view.setTextColor(color);
        view.setTypeface(bold ? Typeface.DEFAULT_BOLD : Typeface.DEFAULT);
        return view;
    }

    private Button button(String text, int fill, int color, int stroke) {
        Button button = new Button(this);
        button.setText(text);
        button.setTextSize(15);
        button.setTextColor(color);
        button.setAllCaps(false);
        button.setMinHeight(dp(48));
        button.setPadding(dp(16), dp(6), dp(16), dp(6));
        button.setStateListAnimator(null);
        button.setBackground(ripple(fill, 15, stroke));
        return button;
    }

    private GradientDrawable shape(int color, int radius, int stroke) {
        GradientDrawable shape = new GradientDrawable();
        shape.setColor(color);
        shape.setCornerRadius(dp(radius));
        if (stroke != 0) shape.setStroke(dp(1), stroke);
        return shape;
    }

    private RippleDrawable ripple(int fill, int radius, int stroke) {
        return new RippleDrawable(ColorStateList.valueOf(0x29244d3e), shape(fill, radius, stroke), null);
    }

    private LinearLayout.LayoutParams flexible() { return new LinearLayout.LayoutParams(0, WRAP_CONTENT, 1); }

    private LinearLayout.LayoutParams section(int margin) {
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT);
        params.topMargin = dp(margin);
        return params;
    }

    private int dp(int value) { return Math.round(value * getResources().getDisplayMetrics().density); }
}
