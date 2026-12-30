package vn.edu.vhu.ltdd.appadminproject;

import android.Manifest;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.MediaStore;
import android.text.InputType;
import android.text.TextUtils;
import android.view.Gravity;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.Button;
import android.widget.EditText;
import android.widget.GridLayout;
import android.widget.HorizontalScrollView;
import android.widget.ImageButton;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.Spinner;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.camera.view.PreviewView;
import androidx.core.content.ContextCompat;
import androidx.core.view.GravityCompat;
import androidx.drawerlayout.widget.DrawerLayout;

import com.google.android.material.bottomnavigation.BottomNavigationView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.OutputStream;
import java.text.NumberFormat;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class MainActivity extends AppCompatActivity {

    private static class ParkingLotItem {
        int id;
        String name;
        String address;
        String status;
        int totalSlots;
        int freeSlots;
    }

    private static class RemoteSlot {
        int id;
        String code;
        String vehicleType;
        String status;
        int activeSessionId;
        String activePlate;
    }

    private static class RecentActivityItem {
        int id;
        String plate;
        String status;
        String lotName;
        String slotCode;
        String timeText;
        long sortKey;
    }

    private static class ActiveSessionLookup {
        int sessionId;
        String plate;
        int lotId;
        String slotCode;
    }

    private static class CameraChannel {
        final String code;
        final String location;
        final String streamHint;
        boolean online = true;
        boolean recording = true;
        int fps = 25;
        int latencyMs = 42;
        String lastPlate = "59A1-12345";

        CameraChannel(String code, String location, String streamHint) {
            this.code = code;
            this.location = location;
            this.streamHint = streamHint;
        }
    }

    private DrawerLayout drawerLayout;
    private LinearLayout drawerMenuContainer;
    private BottomNavigationView bottomNav;
    private ImageButton btnTabBack;
    private TextView tvTopTitle, tvRoleBadge, tvSummaryStats, tvMapHeader, tvMiniMapTitle;
    private TextView tvQrStatus, tvQrResultTitle, tvQrResultDetail;
    private LinearLayout boxQrResultCard;
    private LinearLayout sectionDashboard, sectionMap, sectionQr, sectionVehicles, sectionTickets, boxOccupancy;
    private GridLayout gridSlots, gridMiniSlots, gridCameras;
    private PreviewView previewView;
    private EditText edtPlateQr;
    private Spinner spVehicleType;
    private Button btnModeIn, btnModeOut, btnConfirmQr, btnToggleTorch, btnSwitchCamera;
    private View btnQuickStaff, btnQuickPricing;

    private TextView tvRevenueCard;
    private LinearLayout recentActivityContainer;
    private long latestRevenueToday = 0L;

    private boolean opsGroupExpanded = true;
    private boolean sysGroupExpanded = true;

    private final List<CameraChannel> cameraChannels = new ArrayList<>();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private Runnable camTickerRunnable;

    private LinearLayout lotSelectorContainer;
    private final List<ParkingLotItem> remoteLots = new ArrayList<>();
    private final List<RemoteSlot> remoteSlots = new ArrayList<>();
    private int selectedLotId = -1;
    private String selectedLotName = "";
    private String currentTab = "dashboard";
    private String qrMode = "IN";
    private boolean qrBusy = false;

    private boolean retriedAuthOnce = false;
    private boolean redirectingToLogin = false;

    private OccupancyRingView occupancyRingView;
    private QrScannerController qrScannerController;
    private TokenManager tokenManager;
    private ParkingStore parkingStore;
    private String role = "STAFF";
    private String actor = "nv01";

    private final ActivityResultLauncher<String> cameraPermLauncher =
            registerForActivityResult(new ActivityResultContracts.RequestPermission(), granted -> {
                if (granted) startQrScanner();
                else Toast.makeText(this, "Vui lòng cấp quyền camera để quét QR", Toast.LENGTH_SHORT).show();
            });

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        tokenManager = new TokenManager(this);
        parkingStore = new ParkingStore(this);

        role = tokenManager.getRole();
        if (role == null || role.trim().isEmpty()) role = getIntent().getStringExtra("USER_ROLE");
        if (role == null || role.trim().isEmpty()) role = "STAFF";

        actor = tokenManager.getUsername();
        if (actor == null || actor.trim().isEmpty()) actor = getIntent().getStringExtra("USER_NAME");
        if (actor == null || actor.trim().isEmpty()) actor = isAdminRole() ? "admin" : "nv01";

        bindViews();
        initCameraChannels();
        ensureLotSelectorBar();
        ensureQrStatusAndResultCard();
        hideDashboardQuickBarsAndCameras();
        ensureRevenueAndRecentSections();

        tvRoleBadge.setText(isAdminRole() ? "Quản trị" : "Nhân sự");
        buildCompactDrawerMenu();
        setupOccupancyChart();
        setupCameraGrid();

        ArrayAdapter<String> typeAdapter = new ArrayAdapter<>(
                this, android.R.layout.simple_spinner_dropdown_item, new String[]{"CAR", "MOTO"});
        spVehicleType.setAdapter(typeAdapter);

        qrScannerController = new QrScannerController(
                this,
                this,
                previewView,
                new QrScannerController.OnQrDetectedListener() {
                    @Override
                    public void onQrDetected(String rawValue) {
                        if (qrBusy) return;
                        applyQrPayload(rawValue);
                        String plate = parsePlateFromQr(rawValue);
                        if (plate.isEmpty()) {
                            setQrStatus("QR không có biển số hợp lệ");
                            renderQrResultCard(false, "QR không hợp lệ", rawValue);
                            return;
                        }
                        edtPlateQr.setText(plate);
                        qrScannerController.setPaused(true);
                        if ("OUT".equals(qrMode)) {
                            resolveAndCheckOutByPlate(plate, true, true);
                        } else {
                            confirmRemoteCheckIn(plate, -1, true);
                        }
                    }

                    @Override
                    public void onScannerError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        setQrStatus("Lỗi camera: " + message);
                        renderQrResultCard(false, "Lỗi camera", message);
                        Toast.makeText(MainActivity.this, message, Toast.LENGTH_SHORT).show();
                    }
                }
        );

        wireEvents();
        attachGenerateQrButton();
        setQrMode("IN");
        switchTab("dashboard");
    }

    private void ensureQrStatusAndResultCard() {
        if (sectionQr == null) return;

        if (tvQrStatus == null) {
            tvQrStatus = new TextView(this);
            tvQrStatus.setText("Sẵn sàng quét QR • Chế độ XE VÀO");
            tvQrStatus.setTextSize(12f);
            tvQrStatus.setTypeface(null, Typeface.BOLD);
            tvQrStatus.setTextColor(Color.parseColor("#1D4ED8"));
            tvQrStatus.setPadding(dp(4), dp(8), dp(4), dp(2));
            sectionQr.addView(tvQrStatus, Math.min(sectionQr.getChildCount(), 1));
        }

        if (boxQrResultCard == null && sectionQr.findViewWithTag("box_qr_result_card") == null) {
            boxQrResultCard = new LinearLayout(this);
            boxQrResultCard.setTag("box_qr_result_card");
            boxQrResultCard.setOrientation(LinearLayout.VERTICAL);
            boxQrResultCard.setBackgroundResource(R.drawable.bg_card_light);
            boxQrResultCard.setPadding(dp(14), dp(12), dp(14), dp(12));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(12);
            boxQrResultCard.setLayoutParams(lp);

            tvQrResultTitle = new TextView(this);
            tvQrResultTitle.setText("Chưa có giao dịch QR gần nhất");
            tvQrResultTitle.setTextColor(Color.parseColor("#0F172A"));
            tvQrResultTitle.setTypeface(null, Typeface.BOLD);
            tvQrResultTitle.setTextSize(13f);
            boxQrResultCard.addView(tvQrResultTitle);

            tvQrResultDetail = new TextView(this);
            tvQrResultDetail.setText("Quét mã QR hoặc bấm Tạo mã QR thật để kiểm tra đồng bộ server.");
            tvQrResultDetail.setTextColor(Color.parseColor("#475569"));
            tvQrResultDetail.setTextSize(12f);
            tvQrResultDetail.setPadding(0, dp(4), 0, dp(8));
            boxQrResultCard.addView(tvQrResultDetail);

            Button btnOpenMap = new Button(this);
            btnOpenMap.setText("Xem sơ đồ bãi");
            btnOpenMap.setAllCaps(false);
            btnOpenMap.setTextSize(12f);
            btnOpenMap.setBackgroundResource(R.drawable.bg_chip_idle);
            btnOpenMap.setTextColor(Color.parseColor("#0F172A"));
            btnOpenMap.setOnClickListener(v -> bottomNav.setSelectedItemId(R.id.nav_map));
            boxQrResultCard.addView(btnOpenMap);

            sectionQr.addView(boxQrResultCard);
        }
    }

    private void renderQrResultCard(boolean ok, String title, String detail) {
        ensureQrStatusAndResultCard();
        if (boxQrResultCard != null) {
            boxQrResultCard.setBackgroundResource(ok ? R.drawable.bg_slot_free : R.drawable.bg_card_light);
        }
        if (tvQrResultTitle != null) {
            tvQrResultTitle.setText((ok ? "✓ " : "! ") + title);
            tvQrResultTitle.setTextColor(Color.parseColor(ok ? "#166534" : "#991B1B"));
        }
        if (tvQrResultDetail != null) {
            tvQrResultDetail.setText(detail);
        }
    }

    private void setQrStatus(String text) {
        if (tvQrStatus != null) {
            tvQrStatus.setText(text);
        }
    }

    private void resumeScannerAfterDelay(long delayMs) {
        mainHandler.postDelayed(() -> {
            if (isFinishing() || isDestroyed()) return;
            qrBusy = false;
            if (qrScannerController != null && "qr".equals(currentTab)) {
                qrScannerController.setPaused(false);
            }
        }, delayMs);
    }

    private String readServerError(Response<?> response, String fallback) {
        if (response == null) return fallback;
        String base = fallback + " (HTTP " + response.code() + ")";
        try (ResponseBody err = response.errorBody()) {
            if (err == null) return base;
            String raw = err.string().trim();
            if (raw.isEmpty()) return base;
            if (raw.startsWith("{")) {
                JSONObject obj = new JSONObject(raw);
                String msg = obj.optString("message", obj.optString("detail", obj.optString("error", "")));
                if (!msg.isEmpty()) return msg + " (" + response.code() + ")";
            }
            return raw.length() > 140 ? raw.substring(0, 140) + "..." : raw;
        } catch (Exception ignored) {
            return base;
        }
    }

    private void initCameraChannels() {
        cameraChannels.clear();
        cameraChannels.add(new CameraChannel("CAM-01", "Cổng Vào chính", "Chưa cấu hình RTSP/HLS • Chế độ mô phỏng NVR"));
        cameraChannels.add(new CameraChannel("CAM-02", "Cổng Ra soát vé", "Chưa cấu hình RTSP/HLS • Chế độ mô phỏng NVR"));
        cameraChannels.add(new CameraChannel("CAM-03", "Khu A (Ô tô)", "Chưa cấu hình RTSP/HLS • Chế độ mô phỏng NVR"));
        cameraChannels.add(new CameraChannel("CAM-04", "Khu B (Xe máy)", "Chưa cấu hình RTSP/HLS • Chế độ mô phỏng NVR"));
    }

    private boolean isAdminRole() {
        String r = role == null ? "" : role.trim().toLowerCase(Locale.ROOT);
        return "admin".equals(r) || "quan_tri".equals(r) || "quan_tri_vien".equals(r);
    }

    private boolean isExplicitOfflineDemo() {
        return !isAdminRole() && tokenManager != null && tokenManager.isOfflineDemo();
    }

    private boolean hasAuthToken() {
        String t = tokenManager != null ? tokenManager.getToken() : null;
        return t != null && !t.trim().isEmpty();
    }

    private void ensureDemoOperationalData() {
        if (remoteLots.isEmpty()) {
            ParkingLotItem lot1 = new ParkingLotItem();
            lot1.id = 1;
            lot1.name = "Bãi xe A - Khu vực chính";
            lot1.address = "Cổng 1";
            lot1.status = "hoat_dong";
            lot1.totalSlots = 8;
            lot1.freeSlots = 5;
            remoteLots.add(lot1);

            ParkingLotItem lot2 = new ParkingLotItem();
            lot2.id = 2;
            lot2.name = "Bãi xe B - Ô tô & VIP";
            lot2.address = "Cổng 2";
            lot2.status = "hoat_dong";
            lot2.totalSlots = 6;
            lot2.freeSlots = 4;
            remoteLots.add(lot2);
        }

        if (selectedLotId <= 0) {
            selectedLotId = remoteLots.get(0).id;
            selectedLotName = remoteLots.get(0).name;
        }

        if (remoteSlots.isEmpty()) {
            String[] codes = {"A-01", "A-02", "A-03", "A-04", "A-05", "A-06", "A-07", "A-08"};
            String[] plates = {"", "59A1-67890", "", "59C2-11223", "", "", "59P1-44556", ""};
            for (int i = 0; i < codes.length; i++) {
                RemoteSlot s = new RemoteSlot();
                s.id = i + 1;
                s.code = codes[i];
                s.vehicleType = i < 2 ? "o_to" : "xe_may";
                s.activePlate = plates[i];
                s.activeSessionId = plates[i].isEmpty() ? -1 : (100 + i);
                s.status = plates[i].isEmpty() ? "trong" : "dang_gui";
                remoteSlots.add(s);
            }
        }
    }

    private void recalculateLotCountsFromSlots() {
        if (remoteLots.isEmpty() || remoteSlots.isEmpty()) return;
        int busy = 0;
        for (RemoteSlot s : remoteSlots) {
            if (s.activeSessionId > 0 || !"trong".equalsIgnoreCase(s.status)) busy++;
        }
        ParkingLotItem first = remoteLots.get(0);
        first.totalSlots = remoteSlots.size();
        first.freeSlots = Math.max(0, first.totalSlots - busy);
    }

    private List<RecentActivityItem> buildDemoActivities() {
        List<RecentActivityItem> list = new ArrayList<>();
        RecentActivityItem a1 = new RecentActivityItem();
        a1.id = 102;
        a1.plate = "59P1-44556";
        a1.status = "dang_gui";
        a1.lotName = "Bãi xe A";
        a1.slotCode = "A-07";
        a1.timeText = "09:58";
        a1.sortKey = 102;

        RecentActivityItem a2 = new RecentActivityItem();
        a2.id = 101;
        a2.plate = "59C2-11223";
        a2.status = "dang_gui";
        a2.lotName = "Bãi xe A";
        a2.slotCode = "A-04";
        a2.timeText = "09:42";
        a2.sortKey = 101;

        RecentActivityItem a3 = new RecentActivityItem();
        a3.id = 100;
        a3.plate = "59A1-67890";
        a3.status = "da_tra";
        a3.lotName = "Bãi xe A";
        a3.slotCode = "A-02";
        a3.timeText = "09:15";
        a3.sortKey = 100;

        list.add(a1);
        list.add(a2);
        list.add(a3);
        return list;
    }

    private void bindViews() {
        drawerLayout = findViewById(R.id.drawerLayout);
        drawerMenuContainer = findViewById(R.id.drawerMenuContainer);
        bottomNav = findViewById(R.id.bottomNav);
        btnTabBack = findViewById(R.id.btnTabBack);
        tvTopTitle = findViewById(R.id.tvTopTitle);
        tvRoleBadge = findViewById(R.id.tvRoleBadge);
        tvSummaryStats = findViewById(R.id.tvSummaryStats);
        tvMapHeader = findViewById(R.id.tvMapHeader);
        tvMiniMapTitle = findViewById(R.id.tvMiniMapTitle);
        boxOccupancy = findViewById(R.id.boxOccupancy);
        gridMiniSlots = findViewById(R.id.gridMiniSlots);
        gridCameras = findViewById(R.id.gridCameras);

        sectionDashboard = findViewById(R.id.sectionDashboard);
        sectionMap = findViewById(R.id.sectionMap);
        sectionQr = findViewById(R.id.sectionQr);
        sectionVehicles = findViewById(R.id.sectionVehicles);
        sectionTickets = findViewById(R.id.sectionTickets);

        gridSlots = findViewById(R.id.gridSlots);
        previewView = findViewById(R.id.previewView);
        edtPlateQr = findViewById(R.id.edtPlateQr);
        spVehicleType = findViewById(R.id.spVehicleType);
        btnModeIn = findViewById(R.id.btnModeIn);
        btnModeOut = findViewById(R.id.btnModeOut);
        btnConfirmQr = findViewById(R.id.btnConfirmQr);
        btnToggleTorch = findViewById(R.id.btnToggleTorch);
        btnSwitchCamera = findViewById(R.id.btnSwitchCamera);
        btnQuickStaff = findViewById(R.id.btnQuickStaff);
        btnQuickPricing = findViewById(R.id.btnQuickPricing);
    }

    private void hideDashboardQuickBarsAndCameras() {
        int[] quickIds = {R.id.btnQuickReports, R.id.btnQuickAudit, R.id.btnQuickStaff, R.id.btnQuickPricing};
        for (int id : quickIds) {
            View v = findViewById(id);
            if (v != null) {
                v.setVisibility(View.GONE);
                View parent = (View) v.getParent();
                if (parent != null && parent != sectionDashboard && parent.getId() != R.id.boxOccupancy) {
                    boolean allGone = true;
                    if (parent instanceof ViewGroup) {
                        ViewGroup vg = (ViewGroup) parent;
                        for (int i = 0; i < vg.getChildCount(); i++) {
                            if (vg.getChildAt(i).getVisibility() != View.GONE) {
                                allGone = false;
                                break;
                            }
                        }
                    }
                    if (allGone) parent.setVisibility(View.GONE);
                }
            }
        }
        if (gridCameras != null) {
            gridCameras.setVisibility(View.GONE);
            if (gridCameras.getParent() instanceof ViewGroup) {
                ViewGroup camParent = (ViewGroup) gridCameras.getParent();
                if (camParent != sectionDashboard && camParent.getChildCount() == 1) {
                    camParent.setVisibility(View.GONE);
                }
            }
        }
    }

    private void ensureRevenueAndRecentSections() {
        if (sectionDashboard == null) return;

        if (tvRevenueCard == null && boxOccupancy != null && boxOccupancy.getParent() instanceof ViewGroup) {
            ViewGroup occParent = (ViewGroup) boxOccupancy.getParent();
            tvRevenueCard = new TextView(this);
            tvRevenueCard.setTag("tv_revenue_today");
            tvRevenueCard.setText("Doanh thu hôm nay: 0 đ");
            tvRevenueCard.setTextColor(Color.parseColor("#0F172A"));
            tvRevenueCard.setTypeface(null, Typeface.BOLD);
            tvRevenueCard.setTextSize(13f);
            tvRevenueCard.setBackgroundResource(R.drawable.bg_card_light);
            tvRevenueCard.setPadding(dp(14), dp(10), dp(14), dp(10));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = dp(8);
            lp.bottomMargin = dp(8);
            tvRevenueCard.setLayoutParams(lp);
            int idx = occParent.indexOfChild(boxOccupancy);
            occParent.addView(tvRevenueCard, Math.min(occParent.getChildCount(), idx + 1));
        }

        if (recentActivityContainer == null && sectionDashboard.findViewWithTag("box_recent_activities") == null) {
            LinearLayout card = new LinearLayout(this);
            card.setTag("box_recent_activities");
            card.setOrientation(LinearLayout.VERTICAL);
            card.setBackgroundResource(R.drawable.bg_card_light);
            card.setPadding(dp(14), dp(12), dp(14), dp(12));
            LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            cardLp.topMargin = dp(12);
            card.setLayoutParams(cardLp);

            LinearLayout headerRow = new LinearLayout(this);
            headerRow.setOrientation(LinearLayout.HORIZONTAL);
            headerRow.setGravity(Gravity.CENTER_VERTICAL);

            TextView tvTitle = new TextView(this);
            tvTitle.setText("Hoạt động gần đây");
            tvTitle.setTextColor(Color.parseColor("#0F172A"));
            tvTitle.setTypeface(null, Typeface.BOLD);
            tvTitle.setTextSize(14f);
            headerRow.addView(tvTitle, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

            TextView tvReload = new TextView(this);
            tvReload.setText("Cập nhật");
            tvReload.setTextColor(Color.parseColor("#1D4ED8"));
            tvReload.setTypeface(null, Typeface.BOLD);
            tvReload.setTextSize(12f);
            tvReload.setOnClickListener(v -> fetchRecentActivities());
            headerRow.addView(tvReload);

            card.addView(headerRow);

            recentActivityContainer = new LinearLayout(this);
            recentActivityContainer.setOrientation(LinearLayout.VERTICAL);
            recentActivityContainer.setPadding(0, dp(8), 0, 0);
            card.addView(recentActivityContainer);

            int insertIndex = sectionDashboard.getChildCount();
            if (gridMiniSlots != null && gridMiniSlots.getParent() instanceof ViewGroup) {
                View miniHolder = (View) gridMiniSlots.getParent();
                while (miniHolder.getParent() != null && miniHolder.getParent() != sectionDashboard) {
                    miniHolder = (View) miniHolder.getParent();
                }
                if (miniHolder.getParent() == sectionDashboard) {
                    insertIndex = sectionDashboard.indexOfChild(miniHolder) + 1;
                }
            }
            sectionDashboard.addView(card, Math.min(sectionDashboard.getChildCount(), insertIndex));
            renderRecentPlaceholder("Đang đồng bộ hoạt động từ máy chủ...");
        }
    }

    private void wireEvents() {
        findViewById(R.id.btnMenu).setOnClickListener(v -> {
            buildCompactDrawerMenu();
            drawerLayout.openDrawer(GravityCompat.START);
        });
        btnTabBack.setOnClickListener(v -> bottomNav.setSelectedItemId(R.id.nav_dashboard));
        bottomNav.setOnItemSelectedListener(this::onBottomItemSelected);

        findViewById(R.id.btnQuickReports).setOnClickListener(v -> {
            parkingStore.addLogWithActor(actor, "MỞ MÀN", "Báo cáo & Biểu đồ");
            startActivity(new Intent(this, ReportActivity.class));
        });
        findViewById(R.id.btnQuickAudit).setOnClickListener(v -> startActivity(new Intent(this, AuditLogActivity.class)));
        btnQuickStaff.setOnClickListener(v -> openAdminScreen(StaffListActivity.class));
        btnQuickPricing.setOnClickListener(v -> {
            if (!isAdminRole()) {
                Toast.makeText(this, "Chỉ Quản trị mới được truy cập mục này", Toast.LENGTH_SHORT).show();
                return;
            }
            parkingStore.addLogWithActor(actor, "MỞ MÀN", "Cài đặt bảng giá");
            Intent i = new Intent(this, PricingConfigActivity.class);
            i.putExtra("USER_NAME", actor);
            startActivity(i);
        });
        findViewById(R.id.btnOpenVehicleActivity).setOnClickListener(v -> {
            parkingStore.addLogWithActor(actor, "MỞ MÀN", "Danh sách xe");
            startActivity(new Intent(this, VehicleListActivity.class));
        });
        findViewById(R.id.btnOpenTickets).setOnClickListener(v -> {
            parkingStore.addLogWithActor(actor, "MỞ MÀN", "Vé tháng");
            startActivity(new Intent(this, MonthlyTicketActivity.class));
        });

        btnModeIn.setOnClickListener(v -> setQrMode("IN"));
        btnModeOut.setOnClickListener(v -> setQrMode("OUT"));
        btnToggleTorch.setOnClickListener(v -> {
            boolean on = qrScannerController.toggleTorch();
            btnToggleTorch.setText(on ? "Tắt flash" : "Flash");
        });
        btnSwitchCamera.setOnClickListener(v -> {
            boolean front = qrScannerController.switchCamera();
            btnSwitchCamera.setText(front ? "Cam sau" : "Đổi cam");
        });
        btnConfirmQr.setOnClickListener(v -> {
            String raw = edtPlateQr.getText().toString();
            applyQrPayload(raw);
            String plate = parsePlateFromQr(raw);
            if (plate.isEmpty()) {
                edtPlateQr.setError("Nhập hoặc quét biển số");
                return;
            }
            if ("OUT".equals(qrMode)) resolveAndCheckOutByPlate(plate, false, true);
            else confirmRemoteCheckIn(plate, -1, false);
        });

        findViewById(R.id.btnCheckIn).setOnClickListener(v -> handleCheckIn());
        findViewById(R.id.btnCheckOut).setOnClickListener(v -> handleCheckoutDialog());
    }

    private void attachGenerateQrButton() {
        if (btnConfirmQr == null || !(btnConfirmQr.getParent() instanceof ViewGroup)) return;
        ViewGroup parent = (ViewGroup) btnConfirmQr.getParent();
        if (parent.findViewWithTag("btn_gen_qr_real") != null) return;

        Button btnGenQr = new Button(this);
        btnGenQr.setTag("btn_gen_qr_real");
        btnGenQr.setText("Tạo mã QR thật");
        btnGenQr.setAllCaps(false);
        btnGenQr.setBackgroundResource(R.drawable.bg_chip_active);
        btnGenQr.setTextColor(Color.parseColor("#1D4ED8"));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = dp(8);
        btnGenQr.setLayoutParams(lp);
        btnGenQr.setOnClickListener(v -> showGeneratedQrDialog());
        parent.addView(btnGenQr);
    }

    private void showGeneratedQrDialog() {
        String rawPlate = parsePlateFromQr(edtPlateQr.getText().toString());
        final String plate = rawPlate.isEmpty() ? "59A1-12345" : rawPlate;
        String vehicleType = spVehicleType != null && spVehicleType.getSelectedItem() != null
                ? spVehicleType.getSelectedItem().toString()
                : "MOTO";
        int lotId = selectedLotId > 0 ? selectedLotId : 1;

        String payload = QrCodeGenerator.buildTicketPayload(plate, vehicleType, lotId);
        final Bitmap qrBitmap = QrCodeGenerator.generateQrBitmap(payload, 640);
        if (qrBitmap == null) {
            Toast.makeText(this, "Không tạo được mã QR", Toast.LENGTH_SHORT).show();
            return;
        }

        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(dp(18), dp(18), dp(18), dp(12));

        ImageView img = new ImageView(this);
        img.setImageBitmap(qrBitmap);
        img.setAdjustViewBounds(true);
        box.addView(img, new LinearLayout.LayoutParams(dp(240), dp(240)));

        TextView tvInfo = new TextView(this);
        tvInfo.setText("Biển số: " + plate + " • " + vehicleType + " • Bãi #" + lotId + "\n" + payload);
        tvInfo.setTextSize(12f);
        tvInfo.setTextColor(Color.parseColor("#334155"));
        tvInfo.setPadding(0, dp(10), 0, 0);
        box.addView(tvInfo);

        new AlertDialog.Builder(this)
                .setTitle("Mã QR xe (quét trực tiếp)")
                .setView(box)
                .setPositiveButton("Lưu ảnh QR", (d, w) -> saveQrBitmapToGallery(qrBitmap, plate))
                .setNegativeButton("Đóng", null)
                .show();
    }

    private void saveQrBitmapToGallery(Bitmap bitmap, String plate) {
        try {
            ContentValues values = new ContentValues();
            values.put(MediaStore.Images.Media.DISPLAY_NAME, "QR_" + plate.replaceAll("[^A-Za-z0-9_-]", "") + "_" + System.currentTimeMillis() + ".png");
            values.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/BaiGiuXeQR");
            }
            Uri uri = getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
            if (uri == null) {
                Toast.makeText(this, "Không lưu được ảnh QR", Toast.LENGTH_SHORT).show();
                return;
            }
            try (OutputStream out = getContentResolver().openOutputStream(uri)) {
                if (out != null) {
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out);
                    parkingStore.addLogWithActor(actor, "QR", "Lưu ảnh QR biển " + plate);
                    Toast.makeText(this, "Đã lưu mã QR vào Thư viện", Toast.LENGTH_SHORT).show();
                }
            }
        } catch (Exception e) {
            Toast.makeText(this, "Lỗi lưu ảnh QR", Toast.LENGTH_SHORT).show();
        }
    }

    private void applyQrPayload(String raw) {
        if (raw == null) return;
        String s = raw.trim();
        if (!s.startsWith("{")) return;
        try {
            JSONObject obj = new JSONObject(s);
            String type = obj.optString("loai_xe", "").trim().toUpperCase(Locale.ROOT);
            if (spVehicleType != null && spVehicleType.getAdapter() != null) {
                if ("CAR".equals(type) || type.contains("O_TO")) {
                    spVehicleType.setSelection(0);
                } else if ("MOTO".equals(type) || type.contains("XE_MAY")) {
                    spVehicleType.setSelection(1);
                }
            }
            int lotId = obj.optInt("bai_xe_id", -1);
            if (lotId > 0) {
                selectedLotId = lotId;
            }
        } catch (Exception ignored) { }
    }

    private void setQrMode(String mode) {
        qrMode = "OUT".equals(mode) ? "OUT" : "IN";
        boolean isIn = "IN".equals(qrMode);
        btnModeIn.setBackgroundResource(isIn ? R.drawable.bg_btn_primary : android.R.color.transparent);
        btnModeIn.setTextColor(Color.parseColor(isIn ? "#FFFFFF" : "#64748B"));
        btnModeOut.setBackgroundResource(!isIn ? R.drawable.bg_btn_primary : android.R.color.transparent);
        btnModeOut.setTextColor(Color.parseColor(!isIn ? "#FFFFFF" : "#64748B"));
        qrBusy = false;
        setQrStatus(isIn ? "Sẵn sàng quét QR • Chế độ XE VÀO" : "Sẵn sàng quét QR • Chế độ XE RA");
        if (qrScannerController != null) {
            qrScannerController.resetDedup();
            qrScannerController.setPaused(false);
        }
    }

    private void ensureLotSelectorBar() {
        if (sectionMap == null || lotSelectorContainer != null || gridSlots == null) return;
        HorizontalScrollView scroll = new HorizontalScrollView(this);
        scroll.setHorizontalScrollBarEnabled(false);

        lotSelectorContainer = new LinearLayout(this);
        lotSelectorContainer.setOrientation(LinearLayout.HORIZONTAL);
        lotSelectorContainer.setPadding(0, 8, 0, 8);
        scroll.addView(lotSelectorContainer);

        ViewGroup parent = (ViewGroup) gridSlots.getParent();
        if (parent != null) {
            int idx = parent.indexOfChild(gridSlots);
            parent.addView(scroll, Math.max(0, idx));
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshSummaryAndStats();
        fetchRemoteLotsAndSlots(false);
        fetchRecentActivities();
        if ("qr".equals(currentTab)) ensureCameraAndScan();
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (qrScannerController != null) qrScannerController.setPaused(true);
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        mainHandler.removeCallbacksAndMessages(null);
        if (qrScannerController != null) qrScannerController.release();
    }

    private void ensureCameraAndScan() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA)
                == PackageManager.PERMISSION_GRANTED) {
            startQrScanner();
        } else {
            cameraPermLauncher.launch(Manifest.permission.CAMERA);
        }
    }

    private void startQrScanner() {
        if (qrScannerController != null) {
            qrBusy = false;
            qrScannerController.setPaused(false);
            qrScannerController.start();
        }
    }

    private void buildCompactDrawerMenu() {
        boolean isAdmin = isAdminRole();
        btnQuickStaff.setVisibility(View.GONE);
        btnQuickPricing.setVisibility(View.GONE);

        if (drawerMenuContainer.getParent() instanceof ViewGroup) {
            ViewGroup drawerPanel = (ViewGroup) drawerMenuContainer.getParent();
            ViewGroup.LayoutParams lp = drawerPanel.getLayoutParams();
            if (lp != null) {
                int screenW = getResources().getDisplayMetrics().widthPixels;
                lp.width = Math.min(dp(310), (int) (screenW * 0.84f));
                lp.height = ViewGroup.LayoutParams.MATCH_PARENT;
                drawerPanel.setLayoutParams(lp);
            }
            drawerPanel.setBackgroundColor(Color.parseColor("#1E3A8A"));
            drawerPanel.setPadding(0, 0, 0, 0);
        }

        drawerMenuContainer.removeAllViews();
        drawerMenuContainer.setOrientation(LinearLayout.VERTICAL);
        drawerMenuContainer.setBackgroundColor(Color.parseColor("#1E3A8A"));
        drawerMenuContainer.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        drawerMenuContainer.setPadding(dp(14), dp(18), dp(14), dp(16));

        LinearLayout brandRow = new LinearLayout(this);
        brandRow.setOrientation(LinearLayout.HORIZONTAL);
        brandRow.setGravity(Gravity.CENTER_VERTICAL);
        brandRow.setPadding(dp(4), dp(2), dp(4), dp(14));

        TextView logoBadge = new TextView(this);
        logoBadge.setText("PG");
        logoBadge.setTextColor(Color.parseColor("#1E3A8A"));
        logoBadge.setTypeface(null, Typeface.BOLD);
        logoBadge.setTextSize(13f);
        logoBadge.setGravity(Gravity.CENTER);
        logoBadge.setBackground(makeRoundDrawable(Color.WHITE, dp(10)));
        brandRow.addView(logoBadge, new LinearLayout.LayoutParams(dp(36), dp(36)));

        LinearLayout brandTexts = new LinearLayout(this);
        brandTexts.setOrientation(LinearLayout.VERTICAL);
        brandTexts.setPadding(dp(10), 0, 0, 0);
        TextView tvBrand = new TextView(this);
        tvBrand.setText("Bãi Giữ Xe");
        tvBrand.setTextColor(Color.WHITE);
        tvBrand.setTypeface(null, Typeface.BOLD);
        tvBrand.setTextSize(15f);
        brandTexts.addView(tvBrand);

        TextView tvSub = new TextView(this);
        tvSub.setText("Bảng điều khiển");
        tvSub.setTextColor(Color.parseColor("#BFDBFE"));
        tvSub.setTextSize(11f);
        brandTexts.addView(tvSub);
        brandRow.addView(brandTexts);

        drawerMenuContainer.addView(brandRow);
        drawerMenuContainer.addView(makeDivider());

        ScrollView scroll = new ScrollView(this);
        scroll.setVerticalScrollBarEnabled(false);
        LinearLayout scrollContent = new LinearLayout(this);
        scrollContent.setOrientation(LinearLayout.VERTICAL);
        scrollContent.setPadding(0, dp(8), 0, dp(12));
        scroll.addView(scrollContent);

        addDrawerGroupHeader(scrollContent, "VẬN HÀNH", opsGroupExpanded, () -> {
            opsGroupExpanded = !opsGroupExpanded;
            buildCompactDrawerMenu();
        });
        if (opsGroupExpanded) {
            addDrawerNavItem(scrollContent, "▪", "Tổng quan", null, "dashboard",
                    () -> bottomNav.setSelectedItemId(R.id.nav_dashboard));
            addDrawerNavItem(scrollContent, "▫", "Sơ đồ bãi", null, "map",
                    () -> bottomNav.setSelectedItemId(R.id.nav_map));
            addDrawerNavItem(scrollContent, "▫", "Quét QR", null, "qr",
                    () -> bottomNav.setSelectedItemId(R.id.nav_qr));
            addDrawerNavItem(scrollContent, "▫", "Xe trong bãi", null, "vehicles",
                    () -> bottomNav.setSelectedItemId(R.id.nav_vehicles));
            addDrawerNavItem(scrollContent, "▫", "Vé tháng", null, "tickets",
                    () -> bottomNav.setSelectedItemId(R.id.nav_tickets));
            addDrawerNavItem(scrollContent, "◉", "Camera giám sát", "4", null, this::showCameraDialog);
        }

        scrollContent.addView(makeDivider());

        addDrawerGroupHeader(scrollContent, "HỆ THỐNG", sysGroupExpanded, () -> {
            sysGroupExpanded = !sysGroupExpanded;
            buildCompactDrawerMenu();
        });
        if (sysGroupExpanded) {
            addDrawerNavItem(scrollContent, "◔", "Báo cáo & Biểu đồ", null, null, () -> {
                parkingStore.addLogWithActor(actor, "MỞ MÀN", "Báo cáo & Biểu đồ");
                startActivity(new Intent(this, ReportActivity.class));
            });
            addDrawerNavItem(scrollContent, "☰", "Nhật ký thao tác", null, null,
                    () -> startActivity(new Intent(this, AuditLogActivity.class)));

            if (isAdmin) {
                addDrawerNavItem(scrollContent, "⚙", "Nhân sự & Ca trực", null, null,
                        () -> openAdminScreen(StaffListActivity.class));
                addDrawerNavItem(scrollContent, "₫", "Cài đặt bảng giá", null, null, () -> {
                    parkingStore.addLogWithActor(actor, "MỞ MÀN", "Cài đặt bảng giá");
                    Intent i = new Intent(this, PricingConfigActivity.class);
                    i.putExtra("USER_NAME", actor);
                    startActivity(i);
                });
            }
        }

        drawerMenuContainer.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        drawerMenuContainer.addView(makeDivider());
        LinearLayout footer = new LinearLayout(this);
        footer.setOrientation(LinearLayout.HORIZONTAL);
        footer.setGravity(Gravity.CENTER_VERTICAL);
        footer.setBackground(makeRoundDrawable(Color.parseColor("#2549A8"), dp(12)));
        footer.setPadding(dp(12), dp(10), dp(12), dp(10));
        LinearLayout.LayoutParams footerLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        footerLp.topMargin = dp(10);
        footer.setLayoutParams(footerLp);

        LinearLayout userCol = new LinearLayout(this);
        userCol.setOrientation(LinearLayout.VERTICAL);
        TextView tvName = new TextView(this);
        tvName.setText(actor);
        tvName.setTextColor(Color.WHITE);
        tvName.setTypeface(null, Typeface.BOLD);
        tvName.setTextSize(13f);
        userCol.addView(tvName);

        TextView tvRole = new TextView(this);
        tvRole.setText(isAdmin ? "Quản trị viên" : "Nhân sự trực");
        tvRole.setTextColor(Color.parseColor("#DBEAFE"));
        tvRole.setTextSize(11f);
        userCol.addView(tvRole);
        footer.addView(userCol, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView btnLogout = new TextView(this);
        btnLogout.setText("Đăng xuất");
        btnLogout.setTextColor(Color.WHITE);
        btnLogout.setTypeface(null, Typeface.BOLD);
        btnLogout.setTextSize(12f);
        btnLogout.setBackground(makeRoundDrawable(Color.parseColor("#1D4ED8"), dp(8)));
        btnLogout.setPadding(dp(10), dp(6), dp(10), dp(6));
        btnLogout.setOnClickListener(v -> {
            drawerLayout.closeDrawer(GravityCompat.START);
            parkingStore.addLogWithActor(actor, "ĐĂNG XUẤT", "Thoát phiên " + role);
            tokenManager.clear();
            RetrofitClient.reset();
            startActivity(new Intent(this, LoginActivity.class));
            finish();
        });
        footer.addView(btnLogout);

        drawerMenuContainer.addView(footer);
    }

    private void addDrawerGroupHeader(LinearLayout parent, String title, boolean expanded, Runnable onToggle) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(6), dp(10), dp(6), dp(6));

        TextView tv = new TextView(this);
        tv.setText(title);
        tv.setTextColor(Color.parseColor("#BFDBFE"));
        tv.setTypeface(null, Typeface.BOLD);
        tv.setTextSize(11f);
        row.addView(tv, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView toggle = new TextView(this);
        toggle.setText(expanded ? "−" : "+");
        toggle.setTextColor(Color.WHITE);
        toggle.setTypeface(null, Typeface.BOLD);
        toggle.setTextSize(15f);
        toggle.setPadding(dp(8), 0, dp(4), 0);
        row.addView(toggle);

        row.setOnClickListener(v -> onToggle.run());
        parent.addView(row);
    }

    private void addDrawerNavItem(LinearLayout parent, String icon, String label, String badge,
                                  String matchTab, Runnable action) {
        boolean active = matchTab != null && matchTab.equals(currentTab);

        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(12), dp(11), dp(12), dp(11));
        if (active) {
            row.setBackground(makeRoundDrawable(Color.parseColor("#3B63CC"), dp(10)));
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = dp(4);
        row.setLayoutParams(lp);

        TextView tvIcon = new TextView(this);
        tvIcon.setText(icon);
        tvIcon.setTextColor(active ? Color.WHITE : Color.parseColor("#DBEAFE"));
        tvIcon.setTextSize(13f);
        tvIcon.setPadding(0, 0, dp(10), 0);
        row.addView(tvIcon);

        TextView tvLabel = new TextView(this);
        tvLabel.setText(label);
        tvLabel.setTextColor(Color.WHITE);
        tvLabel.setTypeface(null, active ? Typeface.BOLD : Typeface.NORMAL);
        tvLabel.setTextSize(13.5f);
        tvLabel.setSingleLine(true);
        tvLabel.setEllipsize(TextUtils.TruncateAt.END);
        row.addView(tvLabel, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        if (badge != null && !badge.isEmpty()) {
            TextView tvBadge = new TextView(this);
            tvBadge.setText(badge);
            tvBadge.setTextColor(Color.parseColor("#1E3A8A"));
            tvBadge.setTypeface(null, Typeface.BOLD);
            tvBadge.setTextSize(11f);
            tvBadge.setGravity(Gravity.CENTER);
            tvBadge.setBackground(makeRoundDrawable(Color.WHITE, dp(10)));
            tvBadge.setPadding(dp(8), dp(2), dp(8), dp(2));
            row.addView(tvBadge);
        }

        row.setOnClickListener(v -> {
            drawerLayout.closeDrawer(GravityCompat.START);
            action.run();
        });
        parent.addView(row);
    }

    private View makeDivider() {
        View div = new View(this);
        div.setBackgroundColor(Color.parseColor("#3B5EC4"));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(1));
        lp.topMargin = dp(8);
        lp.bottomMargin = dp(8);
        div.setLayoutParams(lp);
        return div;
    }

    private GradientDrawable makeRoundDrawable(int color, int radiusPx) {
        GradientDrawable gd = new GradientDrawable();
        gd.setColor(color);
        gd.setCornerRadius(radiusPx);
        return gd;
    }

    private void showCameraDialog() {
        if (cameraChannels.isEmpty()) initCameraChannels();
        parkingStore.addLogWithActor(actor, "MỞ MÀN", "Camera giám sát");

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(16), dp(12), dp(16), dp(8));

        final CameraChannel[] active = {cameraChannels.get(0)};

        LinearLayout monitor = new LinearLayout(this);
        monitor.setOrientation(LinearLayout.VERTICAL);
        monitor.setBackgroundColor(Color.parseColor("#0B1220"));
        monitor.setPadding(dp(14), dp(12), dp(14), dp(12));

        final TextView tvFeedHeader = new TextView(this);
        tvFeedHeader.setTextColor(Color.WHITE);
        tvFeedHeader.setTypeface(Typeface.MONOSPACE, Typeface.BOLD);
        tvFeedHeader.setTextSize(13f);
        monitor.addView(tvFeedHeader);

        final TextView tvFeedMeta = new TextView(this);
        tvFeedMeta.setTextColor(Color.parseColor("#94A3B8"));
        tvFeedMeta.setTextSize(11f);
        tvFeedMeta.setPadding(0, dp(4), 0, dp(10));
        monitor.addView(tvFeedMeta);

        final TextView tvFeedScreen = new TextView(this);
        tvFeedScreen.setGravity(Gravity.CENTER);
        tvFeedScreen.setTextColor(Color.parseColor("#E2E8F0"));
        tvFeedScreen.setBackgroundColor(Color.parseColor("#1E293B"));
        tvFeedScreen.setPadding(dp(12), dp(28), dp(12), dp(28));
        tvFeedScreen.setTextSize(12f);
        monitor.addView(tvFeedScreen);

        root.addView(monitor);

        GridLayout camGrid = new GridLayout(this);
        camGrid.setColumnCount(2);
        camGrid.setPadding(0, dp(10), 0, dp(6));

        final List<Button> camButtons = new ArrayList<>();
        final Runnable refreshUi = () -> {
            String clock = new SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(new Date());
            CameraChannel ch = active[0];
            tvFeedHeader.setText((ch.online ? "● LIVE " : "○ OFFLINE ") + ch.code + " • " + ch.location);
            tvFeedMeta.setText(clock + "  |  " + (ch.online ? ch.fps + " FPS • " + ch.latencyMs + "ms" : "Mất tín hiệu")
                    + (ch.recording ? "  |  REC" : ""));
            tvFeedScreen.setText(ch.online
                    ? "Luồng khung hình mô phỏng\nBiển số gần nhất: " + ch.lastPlate + "\n" + ch.streamHint
                    : "NO SIGNAL — Kiểm tra nguồn cấp hoặc gateway RTSP/HLS");

            for (int i = 0; i < cameraChannels.size(); i++) {
                CameraChannel item = cameraChannels.get(i);
                Button b = camButtons.get(i);
                boolean sel = item == ch;
                b.setText((item.online ? "● " : "○ ") + item.code + "\n" + item.location);
                b.setAllCaps(false);
                b.setTextSize(11f);
                b.setBackgroundResource(sel ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
                b.setTextColor(Color.parseColor(sel ? "#1D4ED8" : "#0F172A"));
            }
        };

        for (CameraChannel ch : cameraChannels) {
            Button b = new Button(this);
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(dp(4), dp(4), dp(4), dp(4));
            b.setLayoutParams(lp);
            b.setOnClickListener(v -> {
                active[0] = ch;
                refreshUi.run();
            });
            camButtons.add(b);
            camGrid.addView(b);
        }
        root.addView(camGrid);

        LinearLayout actionRow = new LinearLayout(this);
        actionRow.setOrientation(LinearLayout.HORIZONTAL);
        actionRow.setPadding(0, dp(4), 0, 0);

        Button btnToggleSignal = new Button(this);
        btnToggleSignal.setAllCaps(false);
        btnToggleSignal.setText("Bật/Tắt cam");
        btnToggleSignal.setTextSize(12f);
        btnToggleSignal.setOnClickListener(v -> {
            active[0].online = !active[0].online;
            parkingStore.addLogWithActor(actor, "CAMERA", active[0].code + (active[0].online ? " bật" : " tắt"));
            refreshUi.run();
        });
        actionRow.addView(btnToggleSignal, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        Button btnSnap = new Button(this);
        btnSnap.setAllCaps(false);
        btnSnap.setText("Chụp lưu ảnh");
        btnSnap.setTextSize(12f);
        btnSnap.setOnClickListener(v -> saveCameraSnapshot(active[0]));
        actionRow.addView(btnSnap, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        Button btnToQr = new Button(this);
        btnToQr.setAllCaps(false);
        btnToQr.setText("Đối chiếu QR");
        btnToQr.setTextSize(12f);
        btnToQr.setOnClickListener(v -> {
            if (edtPlateQr != null) edtPlateQr.setText(active[0].lastPlate);
            bottomNav.setSelectedItemId(R.id.nav_qr);
        });
        actionRow.addView(btnToQr, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        root.addView(actionRow);

        mainHandler.removeCallbacksAndMessages(null);
        camTickerRunnable = new Runnable() {
            @Override
            public void run() {
                refreshUi.run();
                mainHandler.postDelayed(this, 1000L);
            }
        };
        refreshUi.run();
        mainHandler.postDelayed(camTickerRunnable, 1000L);

        new AlertDialog.Builder(this)
                .setTitle("Camera giám sát")
                .setView(root)
                .setNegativeButton("Đóng", (d, w) -> mainHandler.removeCallbacksAndMessages(null))
                .setOnDismissListener(d -> mainHandler.removeCallbacksAndMessages(null))
                .show();
    }

    private void saveCameraSnapshot(CameraChannel ch) {
        if (!ch.online) {
            Toast.makeText(this, ch.code + " đang mất tín hiệu", Toast.LENGTH_SHORT).show();
            return;
        }
        Bitmap bmp = Bitmap.createBitmap(960, 540, Bitmap.Config.ARGB_8888);
        Canvas c = new Canvas(bmp);
        c.drawColor(Color.parseColor("#0F172A"));

        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        p.setColor(Color.WHITE);
        p.setTextSize(34f);
        p.setTypeface(Typeface.create(Typeface.MONOSPACE, Typeface.BOLD));
        c.drawText(ch.code + " • " + ch.location, 36, 78, p);

        p.setTextSize(24f);
        p.setColor(Color.parseColor("#7CE8FF"));
        String ts = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.getDefault()).format(new Date());
        c.drawText("SNAP: " + ts + "  |  PLATE: " + ch.lastPlate, 36, 126, p);

        try {
            ContentValues values = new ContentValues();
            values.put(MediaStore.Images.Media.DISPLAY_NAME, ch.code + "_" + System.currentTimeMillis() + ".png");
            values.put(MediaStore.Images.Media.MIME_TYPE, "image/png");
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                values.put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/BaiGiuXeCam");
            }
            Uri uri = getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values);
            if (uri != null) {
                try (OutputStream out = getContentResolver().openOutputStream(uri)) {
                    if (out != null) {
                        bmp.compress(Bitmap.CompressFormat.PNG, 95, out);
                        parkingStore.addLogWithActor(actor, "CAMERA", "Chụp ảnh " + ch.code + " (" + ch.lastPlate + ")");
                        Toast.makeText(this, "Đã lưu ảnh chụp " + ch.code, Toast.LENGTH_SHORT).show();
                    }
                }
            }
        } catch (Exception e) {
            Toast.makeText(this, "Không lưu được ảnh chụp", Toast.LENGTH_SHORT).show();
        } finally {
            bmp.recycle();
        }
    }

    private void setupOccupancyChart() {
        occupancyRingView = new OccupancyRingView(this);
        boxOccupancy.removeAllViews();
        boxOccupancy.addView(occupancyRingView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    }

    private void setupCameraGrid() {
        if (gridCameras == null) return;
        gridCameras.removeAllViews();
    }

    private void openAdminScreen(Class<?> cls) {
        if (!isAdminRole()) {
            Toast.makeText(this, "Chỉ Quản trị mới được truy cập mục này", Toast.LENGTH_SHORT).show();
            return;
        }
        parkingStore.addLogWithActor(actor, "MỞ MÀN", cls.getSimpleName());
        startActivity(new Intent(this, cls));
    }

    private boolean onBottomItemSelected(@NonNull MenuItem item) {
        int id = item.getItemId();
        if (id == R.id.nav_dashboard) switchTab("dashboard");
        else if (id == R.id.nav_map) switchTab("map");
        else if (id == R.id.nav_qr) switchTab("qr");
        else if (id == R.id.nav_vehicles) switchTab("vehicles");
        else if (id == R.id.nav_tickets) switchTab("tickets");
        return true;
    }

    private void switchTab(String tab) {
        currentTab = tab;
        parkingStore.addLogWithActor(actor, "MỞ MÀN", "Tab " + tab);
        sectionDashboard.setVisibility("dashboard".equals(tab) ? View.VISIBLE : View.GONE);
        sectionMap.setVisibility("map".equals(tab) ? View.VISIBLE : View.GONE);
        sectionQr.setVisibility("qr".equals(tab) ? View.VISIBLE : View.GONE);
        sectionVehicles.setVisibility("vehicles".equals(tab) ? View.VISIBLE : View.GONE);
        sectionTickets.setVisibility("tickets".equals(tab) ? View.VISIBLE : View.GONE);

        btnTabBack.setVisibility("dashboard".equals(tab) ? View.GONE : View.VISIBLE);

        if ("dashboard".equals(tab)) {
            tvTopTitle.setText("Tổng quan");
            refreshSummaryAndStats();
            fetchRemoteLotsAndSlots(false);
            fetchRecentActivities();
        } else if ("map".equals(tab)) {
            tvTopTitle.setText(selectedLotId > 0 ? selectedLotName : "Sơ đồ bãi");
            if (isExplicitOfflineDemo()) {
                ensureDemoOperationalData();
                recalculateLotCountsFromSlots();
                tvMapHeader.setText(selectedLotName + " • Chế độ mẫu NV");
                renderLotSelectorButtons();
                renderRemoteSlotGrid();
            } else {
                tvMapHeader.setText("Đang đồng bộ danh sách bãi từ máy chủ...");
                fetchRemoteLotsAndSlots(true);
            }
        } else if ("qr".equals(tab)) {
            tvTopTitle.setText("Quét QR vào/ra");
            ensureCameraAndScan();
        } else if ("vehicles".equals(tab)) {
            tvTopTitle.setText("Xe trong bãi");
        } else if ("tickets".equals(tab)) {
            tvTopTitle.setText("Vé tháng");
        }
    }

    private String formatCurrencyVnd(long amount) {
        NumberFormat nf = NumberFormat.getInstance(new Locale("vi", "VN"));
        return nf.format(Math.max(0L, amount)) + " đ";
    }

    private void applyOverviewStats(int lots, int total, int free, int busy, long revenue) {
        latestRevenueToday = revenue;
        if (tvSummaryStats != null) {
            tvSummaryStats.setText(lots + " bãi • Trống " + free + "/" + total + " • Đang gửi " + busy);
        }
        if (tvRevenueCard != null) {
            tvRevenueCard.setText("Doanh thu hôm nay: " + formatCurrencyVnd(revenue));
        }
        if (occupancyRingView != null) {
            occupancyRingView.setData(busy, total, revenue);
        }
        if (tvMiniMapTitle != null) {
            tvMiniMapTitle.setText("Tổng bãi xe");
        }
        renderMiniSlotsFromRemote();
    }

    private void refreshSummaryAndStats() {
        if (isExplicitOfflineDemo()) {
            ensureDemoOperationalData();
            recalculateLotCountsFromSlots();
            int total = 0, free = 0;
            for (ParkingLotItem lot : remoteLots) {
                total += lot.totalSlots;
                free += lot.freeSlots;
            }
            applyOverviewStats(remoteLots.size(), total, free, Math.max(0, total - free), Math.max(420000L, latestRevenueToday));
            return;
        }

        RetrofitClient.getApiService(this).getOverviewStats().enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (!response.isSuccessful() || response.body() == null) {
                    if (response.code() == 401) {
                        handleUnauthorized();
                    }
                    if (!isAdminRole() && (response.code() == 401 || response.code() == 403)) {
                        ensureDemoOperationalData();
                        applyOverviewStats(remoteLots.size(), 14, 9, 5, 420000L);
                    }
                    return;
                }
                retriedAuthOnce = false;
                try (ResponseBody rb = response.body()) {
                    JSONObject raw = new JSONObject(rb.string());
                    JSONObject data = raw.optJSONObject("data") != null ? raw.optJSONObject("data") : raw;
                    int lots = data.optInt("so_bai_xe", remoteLots.size());
                    int total = data.optInt("tong_cho", 0);
                    int free = data.optInt("cho_trong", 0);
                    int busy = data.optInt("xe_dang_gui", Math.max(0, total - free));
                    long revenue = data.optLong("doanh_thu_hom_nay",
                            data.optLong("doanh_thu", data.optLong("revenue_today", 0L)));
                    applyOverviewStats(lots, total, free, busy, revenue);
                } catch (Exception ignored) { }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                if (!isAdminRole()) {
                    ensureDemoOperationalData();
                    applyOverviewStats(remoteLots.size(), 14, 9, 5, 420000L);
                }
            }
        });
    }

    private void fetchRecentActivities() {
        if (recentActivityContainer == null) return;
        if (isExplicitOfflineDemo()) {
            List<RecentActivityItem> demo = buildDemoActivities();
            syncLatestPlateToCameras(demo);
            renderRecentActivities(demo);
            return;
        }

        RetrofitClient.getApiService(this)
                .getSessions(null, null, 20, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;
                        if (response.isSuccessful() && response.body() != null) {
                            try (ResponseBody rb = response.body()) {
                                JSONArray arr = extractArray(rb.string(), "luot_gui");
                                List<RecentActivityItem> items = parseRecentSessions(arr);
                                syncLatestPlateToCameras(items);
                                renderRecentActivities(items);
                                return;
                            } catch (Exception ignored) { }
                        }
                        if (response.code() == 401) {
                            handleUnauthorized();
                        }
                        fetchRecentActivitiesFallback();
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        fetchRecentActivitiesFallback();
                    }
                });
    }

    private void syncLatestPlateToCameras(List<RecentActivityItem> items) {
        if (items.isEmpty() || cameraChannels.isEmpty()) return;
        String latest = items.get(0).plate;
        if (latest != null && !latest.isEmpty()) {
            for (CameraChannel ch : cameraChannels) {
                ch.lastPlate = latest;
            }
        }
    }

    private void fetchRecentActivitiesFallback() {
        if (isExplicitOfflineDemo() || (!isAdminRole() && !hasAuthToken())) {
            renderRecentActivities(buildDemoActivities());
            return;
        }
        final List<RecentActivityItem> merged = new ArrayList<>();
        final int[] pending = {2};

        Callback<ResponseBody> cb = new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (!isFinishing() && !isDestroyed() && response.isSuccessful() && response.body() != null) {
                    try (ResponseBody rb = response.body()) {
                        merged.addAll(parseRecentSessions(extractArray(rb.string(), "luot_gui")));
                    } catch (Exception ignored) { }
                }
                doneOne();
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                doneOne();
            }

            private void doneOne() {
                pending[0]--;
                if (pending[0] <= 0 && !isFinishing() && !isDestroyed()) {
                    syncLatestPlateToCameras(merged);
                    renderRecentActivities(merged);
                }
            }
        };

        RetrofitClient.getApiService(this).getSessions("dang_gui", null, 10, 0).enqueue(cb);
        RetrofitClient.getApiService(this).getSessions("da_tra", null, 10, 0).enqueue(cb);
    }

    private List<RecentActivityItem> parseRecentSessions(JSONArray arr) {
        List<RecentActivityItem> list = new ArrayList<>();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            RecentActivityItem item = new RecentActivityItem();
            item.id = o.optInt("id", i + 1);
            item.plate = o.optString("bien_so", o.optString("plate", "N/A")).trim().toUpperCase(Locale.ROOT);
            item.status = o.optString("trang_thai", "dang_gui").trim().toLowerCase(Locale.ROOT);
            item.lotName = o.optString("ten_bai_xe", "");
            if (item.lotName.isEmpty()) {
                int lotId = o.optInt("bai_xe_id", -1);
                item.lotName = lotId > 0 ? "Bãi #" + lotId : "Bãi xe";
            }
            item.slotCode = o.optString("ma_cho", "");
            String timeOut = o.optString("thoi_gian_ra", "");
            String timeIn = o.optString("thoi_gian_vao", o.optString("created_at", ""));
            item.timeText = !timeOut.isEmpty() && ("da_tra".equals(item.status) || "da_xuat".equals(item.status))
                    ? timeOut : timeIn;
            item.sortKey = item.id;
            list.add(item);
        }
        Collections.sort(list, Comparator.comparingLong((RecentActivityItem a) -> a.sortKey).reversed());
        return list;
    }

    private void renderRecentActivities(List<RecentActivityItem> items) {
        if (recentActivityContainer == null) return;
        recentActivityContainer.removeAllViews();

        if (items.isEmpty()) {
            renderRecentPlaceholder("Chưa có lượt xe vào/ra gần đây");
            return;
        }

        int limit = Math.min(items.size(), 6);
        for (int i = 0; i < limit; i++) {
            RecentActivityItem item = items.get(i);
            boolean isOut = "da_tra".equals(item.status) || "da_xuat".equals(item.status) || "out".equals(item.status);

            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(0, dp(7), 0, dp(7));

            TextView badge = new TextView(this);
            badge.setText(isOut ? "XE RA" : "XE VÀO");
            badge.setTextSize(10f);
            badge.setTypeface(null, Typeface.BOLD);
            badge.setTextColor(Color.parseColor(isOut ? "#991B1B" : "#166534"));
            badge.setBackgroundResource(isOut ? R.drawable.bg_slot_occupied : R.drawable.bg_slot_free);
            badge.setPadding(dp(8), dp(4), dp(8), dp(4));
            row.addView(badge);

            TextView info = new TextView(this);
            String slotPart = item.slotCode.isEmpty() ? "" : " • Ô " + item.slotCode;
            info.setText("  " + item.plate + "  •  " + item.lotName + slotPart);
            info.setTextColor(Color.parseColor("#0F172A"));
            info.setTypeface(null, Typeface.BOLD);
            info.setTextSize(12f);
            info.setSingleLine(true);
            info.setEllipsize(TextUtils.TruncateAt.END);
            row.addView(info, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

            if (!item.timeText.isEmpty()) {
                TextView time = new TextView(this);
                String shortTime = item.timeText.length() > 16 ? item.timeText.substring(11, 16) : item.timeText;
                time.setText(shortTime);
                time.setTextColor(Color.parseColor("#64748B"));
                time.setTextSize(11f);
                row.addView(time);
            }

            recentActivityContainer.addView(row);
        }
    }

    private void renderRecentPlaceholder(String text) {
        if (recentActivityContainer == null) return;
        recentActivityContainer.removeAllViews();
        TextView tv = new TextView(this);
        tv.setText(text);
        tv.setTextColor(Color.parseColor("#64748B"));
        tv.setTextSize(12f);
        tv.setPadding(0, dp(6), 0, dp(4));
        recentActivityContainer.addView(tv);
    }

    private void renderMiniSlotsFromRemote() {
        if (gridMiniSlots == null) return;
        gridMiniSlots.removeAllViews();
        gridMiniSlots.setColumnCount(2);

        int limit = Math.min(remoteLots.size(), 6);
        for (int i = 0; i < limit; i++) {
            ParkingLotItem lot = remoteLots.get(i);
            String shortName = lot.name == null ? "" : lot.name.trim();
            if (shortName.toLowerCase(Locale.ROOT).startsWith("bãi xe ")) {
                shortName = shortName.substring(7).trim();
            }

            TextView tile = new TextView(this);
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(dp(5), dp(5), dp(5), dp(5));
            tile.setLayoutParams(lp);
            tile.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
            tile.setTextSize(12f);
            tile.setTypeface(null, Typeface.BOLD);
            tile.setMaxLines(2);
            tile.setEllipsize(TextUtils.TruncateAt.END);
            tile.setPadding(dp(12), dp(10), dp(12), dp(10));
            tile.setBackgroundResource(lot.freeSlots > 0 ? R.drawable.bg_slot_free : R.drawable.bg_slot_occupied);
            tile.setTextColor(Color.parseColor(lot.freeSlots > 0 ? "#166534" : "#991B1B"));
            tile.setText(shortName + "\nTrống " + lot.freeSlots + "/" + lot.totalSlots);
            tile.setOnClickListener(v -> {
                selectedLotId = lot.id;
                selectedLotName = lot.name;
                bottomNav.setSelectedItemId(R.id.nav_map);
            });
            gridMiniSlots.addView(tile);
        }
    }

    private void fetchRemoteLotsAndSlots(boolean showErrorToast) {
        if (isExplicitOfflineDemo()) {
            ensureDemoOperationalData();
            recalculateLotCountsFromSlots();
            renderLotSelectorButtons();
            renderMiniSlotsFromRemote();
            if ("map".equals(currentTab)) {
                tvTopTitle.setText(selectedLotName + " (" + remoteLots.size() + " bãi)");
                tvMapHeader.setText(selectedLotName + " • Chế độ mẫu NV");
            }
            renderRemoteSlotGrid();
            return;
        }

        RetrofitClient.getApiService(this).getParkingLots(null).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (!response.isSuccessful() || response.body() == null) {
                    if (response.code() == 401) {
                        handleUnauthorized();
                    }
                    if (!isAdminRole() && (response.code() == 401 || response.code() == 403)) {
                        ensureDemoOperationalData();
                        renderLotSelectorButtons();
                        renderMiniSlotsFromRemote();
                        renderRemoteSlotGrid();
                        if ("map".equals(currentTab)) {
                            tvMapHeader.setText(selectedLotName + " • Fallback NV (HTTP " + response.code() + ")");
                        }
                        return;
                    }
                    if (showErrorToast) {
                        Toast.makeText(MainActivity.this, "Lỗi tải danh sách bãi (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                    }
                    if ("map".equals(currentTab)) {
                        tvMapHeader.setText("Không tải được bãi từ API (HTTP " + response.code() + ")");
                    }
                    return;
                }
                retriedAuthOnce = false;
                try (ResponseBody rb = response.body()) {
                    JSONArray arr = extractArray(rb.string(), "bai_xe");
                    remoteLots.clear();
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject o = arr.getJSONObject(i);
                        ParkingLotItem lot = new ParkingLotItem();
                        lot.id = o.optInt("id", i + 1);
                        lot.name = o.optString("ten", "Bãi xe #" + lot.id);
                        lot.address = o.optString("dia_chi", "");
                        lot.status = o.optString("trang_thai", "hoat_dong");
                        lot.totalSlots = o.optInt("tong_cho", 0);
                        lot.freeSlots = o.optInt("cho_trong", 0);
                        remoteLots.add(lot);
                    }

                    renderLotSelectorButtons();
                    renderMiniSlotsFromRemote();

                    if (remoteLots.isEmpty()) {
                        selectedLotId = -1;
                        selectedLotName = "";
                        remoteSlots.clear();
                        gridSlots.removeAllViews();
                        tvMapHeader.setText("Chưa có bãi xe nào trên máy chủ");
                        if ("map".equals(currentTab)) tvTopTitle.setText("Sơ đồ bãi (0)");
                        return;
                    }

                    boolean found = false;
                    for (ParkingLotItem lot : remoteLots) {
                        if (lot.id == selectedLotId) {
                            selectedLotName = lot.name;
                            found = true;
                            break;
                        }
                    }
                    if (!found) {
                        selectedLotId = remoteLots.get(0).id;
                        selectedLotName = remoteLots.get(0).name;
                    }

                    renderLotSelectorButtons();
                    if ("map".equals(currentTab)) {
                        tvTopTitle.setText(selectedLotName + " (" + remoteLots.size() + " bãi)");
                    }
                    fetchSlotsForSelectedLot(showErrorToast);
                } catch (Exception e) {
                    if (showErrorToast) {
                        Toast.makeText(MainActivity.this, "Lỗi đọc dữ liệu bãi xe", Toast.LENGTH_SHORT).show();
                    }
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                if (!isAdminRole()) {
                    ensureDemoOperationalData();
                    renderLotSelectorButtons();
                    renderMiniSlotsFromRemote();
                    renderRemoteSlotGrid();
                    tvMapHeader.setText(selectedLotName + " • Fallback NV (mất mạng)");
                    return;
                }
                if (showErrorToast) {
                    Toast.makeText(MainActivity.this, "Không kết nối được API bai-giu-xe.onrender.com", Toast.LENGTH_SHORT).show();
                }
                if ("map".equals(currentTab)) {
                    tvMapHeader.setText("Mất kết nối API — kiểm tra mạng");
                }
            }
        });
    }

    private void handleUnauthorized() {
        if (redirectingToLogin || isFinishing() || isDestroyed()) return;
        if (!hasAuthToken()) return;

        if (retriedAuthOnce) {
            redirectingToLogin = true;
            parkingStore.addLogWithActor(actor, "API", "Phiên đăng nhập hết hạn (401)");
            if (tokenManager != null) tokenManager.clear();
            RetrofitClient.reset();
            Toast.makeText(this, "Phiên đăng nhập hết hạn, vui lòng đăng nhập lại", Toast.LENGTH_SHORT).show();
            Intent i = new Intent(this, LoginActivity.class);
            i.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_NEW_TASK);
            startActivity(i);
            finish();
            return;
        }

        retriedAuthOnce = true;
        RetrofitClient.reset();
        RetrofitClient.getApiService(this).getMe().enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (response.isSuccessful()) {
                    retriedAuthOnce = false;
                    fetchRemoteLotsAndSlots(true);
                } else {
                    handleUnauthorized();
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                handleUnauthorized();
            }
        });
    }

    private void renderLotSelectorButtons() {
        if (lotSelectorContainer == null) return;
        lotSelectorContainer.removeAllViews();

        for (ParkingLotItem lot : remoteLots) {
            Button btn = new Button(this);
            btn.setAllCaps(false);
            boolean active = lot.id == selectedLotId;
            btn.setText(lot.name + " (" + lot.freeSlots + "/" + lot.totalSlots + ")");
            btn.setTextSize(12f);
            btn.setTypeface(null, Typeface.BOLD);
            btn.setBackgroundResource(active ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
            btn.setTextColor(Color.parseColor(active ? "#1D4ED8" : "#0F172A"));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = 10;
            btn.setLayoutParams(lp);
            btn.setOnClickListener(v -> {
                selectedLotId = lot.id;
                selectedLotName = lot.name;
                if ("map".equals(currentTab)) tvTopTitle.setText(selectedLotName);
                renderLotSelectorButtons();
                fetchSlotsForSelectedLot(true);
            });
            lotSelectorContainer.addView(btn);
        }

        Button btnRefresh = new Button(this);
        btnRefresh.setAllCaps(false);
        btnRefresh.setText("Làm mới");
        btnRefresh.setTextSize(12f);
        btnRefresh.setBackgroundResource(R.drawable.bg_chip_idle);
        btnRefresh.setTextColor(Color.parseColor("#0F172A"));
        btnRefresh.setOnClickListener(v -> fetchRemoteLotsAndSlots(true));
        lotSelectorContainer.addView(btnRefresh);
    }

    private void fetchSlotsForSelectedLot(boolean showErrorToast) {
        if (selectedLotId <= 0) return;
        if (isExplicitOfflineDemo()) {
            ensureDemoOperationalData();
            renderRemoteSlotGrid();
            return;
        }
        RetrofitClient.getApiService(this)
                .getParkingSlots(selectedLotId, null, null)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;
                        if (!response.isSuccessful() || response.body() == null) {
                            if (response.code() == 401) {
                                handleUnauthorized();
                                return;
                            }
                            if (showErrorToast) {
                                Toast.makeText(MainActivity.this, "Lỗi tải chỗ đỗ (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                            }
                            return;
                        }
                        try (ResponseBody rb = response.body()) {
                            JSONArray arr = extractArray(rb.string(), "cho_do");
                            List<RemoteSlot> loaded = new ArrayList<>();
                            for (int i = 0; i < arr.length(); i++) {
                                JSONObject o = arr.getJSONObject(i);
                                RemoteSlot s = new RemoteSlot();
                                s.id = o.optInt("id", i + 1);
                                s.code = o.optString("ma_cho", "O-" + s.id);
                                s.vehicleType = o.optString("loai_xe", "xe_may");
                                s.status = o.optString("trang_thai", "trong");
                                loaded.add(s);
                            }
                            attachActiveSessions(loaded);
                        } catch (Exception ignored) { }
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        if (showErrorToast) {
                            Toast.makeText(MainActivity.this, "Lỗi mạng khi tải chỗ đỗ", Toast.LENGTH_SHORT).show();
                        }
                    }
                });
    }

    private void attachActiveSessions(List<RemoteSlot> loaded) {
        RetrofitClient.getApiService(this)
                .getSessions("dang_gui", selectedLotId, 200, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;
                        Map<Integer, Integer> slotSessionMap = new HashMap<>();
                        Map<Integer, String> slotPlateMap = new HashMap<>();
                        if (response.isSuccessful() && response.body() != null) {
                            try (ResponseBody rb = response.body()) {
                                JSONArray arr = extractArray(rb.string(), "luot_gui");
                                for (int i = 0; i < arr.length(); i++) {
                                    JSONObject o = arr.getJSONObject(i);
                                    int slotId = o.optInt("cho_do_id", -1);
                                    int sessionId = o.optInt("id", -1);
                                    String plate = o.optString("bien_so", "");
                                    if (slotId > 0 && sessionId > 0) {
                                        slotSessionMap.put(slotId, sessionId);
                                        slotPlateMap.put(slotId, plate);
                                    }
                                }
                            } catch (Exception ignored) { }
                        }

                        remoteSlots.clear();
                        int busyCount = 0;
                        for (RemoteSlot s : loaded) {
                            Integer sid = slotSessionMap.get(s.id);
                            s.activeSessionId = sid != null ? sid : -1;
                            s.activePlate = slotPlateMap.getOrDefault(s.id, "");
                            remoteSlots.add(s);
                            if (s.activeSessionId > 0 || !"trong".equalsIgnoreCase(s.status)) busyCount++;
                        }

                        int total = remoteSlots.size();
                        int free = Math.max(0, total - busyCount);
                        tvMapHeader.setText(selectedLotName + " • Trống " + free + " • Đỗ " + busyCount + " / " + total);
                        renderRemoteSlotGrid();
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        remoteSlots.clear();
                        remoteSlots.addAll(loaded);
                        tvMapHeader.setText(selectedLotName + " • " + remoteSlots.size() + " chỗ");
                        renderRemoteSlotGrid();
                    }
                });
    }

    private void renderRemoteSlotGrid() {
        gridSlots.removeAllViews();
        if (remoteSlots.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText("Bãi này chưa có chỗ đỗ trên máy chủ");
            empty.setTextColor(Color.parseColor("#64748B"));
            empty.setPadding(12, 24, 12, 24);
            gridSlots.addView(empty);
            return;
        }

        for (RemoteSlot s : remoteSlots) {
            TextView tile = new TextView(this);
            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = 116;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(5, 5, 5, 5);
            tile.setLayoutParams(lp);
            tile.setGravity(Gravity.CENTER);
            tile.setTextSize(11f);
            tile.setTypeface(null, Typeface.BOLD);

            boolean isFree = "trong".equalsIgnoreCase(s.status) && s.activeSessionId <= 0;
            if (isFree) {
                tile.setBackgroundResource(R.drawable.bg_slot_free);
                tile.setTextColor(Color.parseColor("#166534"));
                tile.setText(s.code + "\nTrống");
                tile.setOnClickListener(v -> showRemoteCheckInDialog(s));
            } else if ("da_dat".equalsIgnoreCase(s.status)) {
                tile.setBackgroundResource(R.drawable.bg_slot_reserved);
                tile.setTextColor(Color.parseColor("#92400E"));
                tile.setText(s.code + "\nĐã đặt");
            } else {
                tile.setBackgroundResource(R.drawable.bg_slot_occupied);
                tile.setTextColor(Color.parseColor("#991B1B"));
                String label = !s.activePlate.isEmpty() ? s.activePlate : s.status;
                tile.setText(s.code + "\n" + label);
                tile.setOnClickListener(v -> {
                    if (s.activeSessionId > 0) {
                        new AlertDialog.Builder(this)
                                .setTitle("Xuất xe " + s.activePlate)
                                .setMessage("Ô " + s.code + " • Xác nhận cho xe ra?")
                                .setPositiveButton("Cho xe ra", (d, w) -> checkOutRemote(s.activeSessionId, s.activePlate, s.code, false))
                                .setNegativeButton("Hủy", null)
                                .show();
                    }
                });
            }
            gridSlots.addView(tile);
        }
    }

    private void showRemoteCheckInDialog(RemoteSlot slot) {
        EditText edt = new EditText(this);
        edt.setHint("Nhập biển số (VD: 59A1-12345)");
        edt.setInputType(InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS);
        new AlertDialog.Builder(this)
                .setTitle("Cho xe vào ô " + slot.code)
                .setView(edt)
                .setPositiveButton("Xác nhận vào", (d, w) -> {
                    String plate = parsePlateFromQr(edt.getText().toString());
                    if (plate.isEmpty()) {
                        Toast.makeText(this, "Chưa nhập biển số", Toast.LENGTH_SHORT).show();
                        return;
                    }
                    confirmRemoteCheckIn(plate, slot.id, false);
                })
                .setNegativeButton("Hủy", null)
                .show();
    }

    private void handleCheckIn() {
        String raw = edtPlateQr.getText().toString();
        applyQrPayload(raw);
        String plate = parsePlateFromQr(raw);
        if (plate.isEmpty()) {
            Toast.makeText(this, "Nhập biển số trước khi cho xe vào", Toast.LENGTH_SHORT).show();
            return;
        }
        confirmRemoteCheckIn(plate, -1, false);
    }

    private void handleCheckoutDialog() {
        String raw = edtPlateQr.getText().toString();
        applyQrPayload(raw);
        String plate = parsePlateFromQr(raw);
        resolveAndCheckOutByPlate(plate, false, false);
    }

    private void resolveAndCheckOutByPlate(String plate, boolean fromScanner, boolean confirmFirst) {
        for (RemoteSlot s : remoteSlots) {
            if (s.activeSessionId > 0 && (plate.isEmpty() || plate.equalsIgnoreCase(s.activePlate))) {
                ActiveSessionLookup match = new ActiveSessionLookup();
                match.sessionId = s.activeSessionId;
                match.plate = s.activePlate;
                match.lotId = selectedLotId > 0 ? selectedLotId : 1;
                match.slotCode = s.code;
                proceedCheckoutMatch(match, fromScanner, confirmFirst);
                return;
            }
        }

        if (plate.isEmpty()) {
            setQrStatus("Nhập hoặc quét biển số để xuất xe");
            renderQrResultCard(false, "Thiếu biển số", "Nhập hoặc quét mã QR của xe đang gửi.");
            resumeScannerAfterDelay(1200L);
            return;
        }

        if (isExplicitOfflineDemo()) {
            setQrStatus("Không tìm thấy lượt gửi đang đỗ cho " + plate);
            renderQrResultCard(false, "Không tìm thấy lượt gửi", "Biển số " + plate + " chưa có lượt đang gửi (mẫu NV).");
            Toast.makeText(this, "Không tìm thấy lượt gửi đang đỗ khớp biển số", Toast.LENGTH_SHORT).show();
            resumeScannerAfterDelay(1500L);
            return;
        }

        qrBusy = true;
        setQrStatus("Đang tìm lượt gửi của " + plate + "...");
        RetrofitClient.getApiService(this)
                .getSessions("dang_gui", null, 100, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;
                        if (response.isSuccessful() && response.body() != null) {
                            try (ResponseBody rb = response.body()) {
                                JSONArray arr = extractArray(rb.string(), "luot_gui");
                                for (int i = 0; i < arr.length(); i++) {
                                    JSONObject o = arr.optJSONObject(i);
                                    if (o == null) continue;
                                    String p = o.optString("bien_so", "").trim().toUpperCase(Locale.ROOT);
                                    int sid = o.optInt("id", -1);
                                    if (sid > 0 && plate.equalsIgnoreCase(p)) {
                                        ActiveSessionLookup match = new ActiveSessionLookup();
                                        match.sessionId = sid;
                                        match.plate = p;
                                        match.lotId = o.optInt("bai_xe_id", selectedLotId > 0 ? selectedLotId : 1);
                                        match.slotCode = o.optString("ma_cho", "");
                                        proceedCheckoutMatch(match, fromScanner, confirmFirst);
                                        return;
                                    }
                                }
                            } catch (Exception ignored) { }
                        }
                        qrBusy = false;
                        String msg = response.isSuccessful()
                                ? "Không có lượt đang gửi cho " + plate
                                : readServerError(response, "Không tra được lượt gửi");
                        setQrStatus(msg);
                        renderQrResultCard(false, "Chưa thể xuất xe " + plate, msg);
                        Toast.makeText(MainActivity.this, msg, Toast.LENGTH_SHORT).show();
                        resumeScannerAfterDelay(1800L);
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        qrBusy = false;
                        setQrStatus("Lỗi mạng khi tra lượt gửi");
                        renderQrResultCard(false, "Lỗi mạng", "Không kết nối được máy chủ để tra lượt gửi.");
                        Toast.makeText(MainActivity.this, "Lỗi mạng khi tra lượt gửi", Toast.LENGTH_SHORT).show();
                        resumeScannerAfterDelay(1800L);
                    }
                });
    }

    private void proceedCheckoutMatch(ActiveSessionLookup match, boolean fromScanner, boolean confirmFirst) {
        if (!confirmFirst) {
            checkOutRemote(match.sessionId, match.plate, match.slotCode, fromScanner);
            return;
        }
        String slotInfo = (match.slotCode == null || match.slotCode.isEmpty()) ? "" : " • Ô " + match.slotCode;
        new AlertDialog.Builder(this)
                .setTitle("Xác nhận xuất xe " + match.plate)
                .setMessage("Lượt #" + match.sessionId + " • Bãi #" + match.lotId + slotInfo)
                .setPositiveButton("Cho xe ra", (d, w) -> checkOutRemote(match.sessionId, match.plate, match.slotCode, true))
                .setNegativeButton("Hủy", (d, w) -> {
                    setQrStatus("Đã hủy xuất xe " + match.plate);
                    resumeScannerAfterDelay(1000L);
                })
                .setOnCancelListener(d -> resumeScannerAfterDelay(1000L))
                .show();
    }

    private void confirmRemoteCheckIn(String plate, int slotId, boolean fromScanner) {
        final int targetLotId = selectedLotId > 0 ? selectedLotId : 1;
        qrBusy = true;
        setQrStatus("Đang lưu XE VÀO " + plate + " (Bãi #" + targetLotId + ")...");

        if (isExplicitOfflineDemo()) {
            ensureDemoOperationalData();
            String assignedCode = "";
            for (RemoteSlot s : remoteSlots) {
                if ((slotId > 0 && s.id == slotId) || (slotId <= 0 && "trong".equalsIgnoreCase(s.status) && s.activeSessionId <= 0)) {
                    s.status = "dang_gui";
                    s.activePlate = plate;
                    s.activeSessionId = (int) (System.currentTimeMillis() % 100000);
                    assignedCode = s.code;
                    break;
                }
            }
            recalculateLotCountsFromSlots();
            parkingStore.addLogWithActor(actor, "XE VÀO", "Biển " + plate + " vào bãi #" + targetLotId + " (mẫu NV)");
            setQrStatus("Đã cho xe " + plate + " vào (mẫu NV)");
            renderQrResultCard(true, "XE VÀO • " + plate,
                    "Bãi #" + targetLotId + (assignedCode.isEmpty() ? "" : " • Ô " + assignedCode) + " • Chế độ mẫu NV");
            Toast.makeText(this, "Đã cho xe " + plate + " vào (Chế độ mẫu NV)", Toast.LENGTH_SHORT).show();
            if (edtPlateQr != null) edtPlateQr.setText("");
            refreshSummaryAndStats();
            renderLotSelectorButtons();
            renderRemoteSlotGrid();
            fetchRecentActivities();
            resumeScannerAfterDelay(fromScanner ? 2000L : 500L);
            return;
        }

        Map<String, Object> body = new HashMap<>();
        body.put("bien_so", plate);
        body.put("bai_xe_id", targetLotId);
        if (slotId > 0) body.put("cho_do_id", slotId);

        RetrofitClient.getApiService(this).checkInSession(body).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (response.isSuccessful()) {
                    String extra = parseMutationSummary(response.body(), "Bãi #" + targetLotId);
                    parkingStore.addLogWithActor(actor, "XE VÀO", "Biển " + plate + " vào bãi #" + targetLotId);
                    setQrStatus("Đã lưu XE VÀO " + plate + " • Đang cập nhật bãi...");
                    renderQrResultCard(true, "XE VÀO • " + plate, extra + " • Đã đồng bộ server");
                    Toast.makeText(MainActivity.this, "Đã cho xe " + plate + " vào bãi #" + targetLotId, Toast.LENGTH_SHORT).show();
                    if (edtPlateQr != null) edtPlateQr.setText("");
                    syncAllAfterQrMutation();
                    resumeScannerAfterDelay(fromScanner ? 2000L : 500L);
                } else if (response.code() == 401) {
                    qrBusy = false;
                    handleUnauthorized();
                } else {
                    String errMsg = readServerError(response, "Lỗi cho xe vào");
                    parkingStore.addLogWithActor(actor, "API", "Lỗi cho xe " + plate + " vào: " + errMsg);
                    setQrStatus(errMsg);
                    renderQrResultCard(false, "XE VÀO thất bại • " + plate, errMsg);
                    Toast.makeText(MainActivity.this, errMsg, Toast.LENGTH_SHORT).show();
                    resumeScannerAfterDelay(1800L);
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                parkingStore.addLogWithActor(actor, "API", "Lỗi mạng khi cho xe " + plate + " vào");
                setQrStatus("Mất kết nối khi lưu XE VÀO");
                renderQrResultCard(false, "Lỗi mạng • " + plate, "Không gọi được API cho xe vào.");
                Toast.makeText(MainActivity.this, "Không gọi được API cho xe vào", Toast.LENGTH_SHORT).show();
                resumeScannerAfterDelay(1800L);
            }
        });
    }

    private void checkOutRemote(int sessionId, String plateHint, String slotHint, boolean fromScanner) {
        qrBusy = true;
        String label = (plateHint == null || plateHint.isEmpty()) ? ("#" + sessionId) : plateHint;
        setQrStatus("Đang xuất xe " + label + "...");

        if (isExplicitOfflineDemo()) {
            String freedCode = slotHint == null ? "" : slotHint;
            for (RemoteSlot s : remoteSlots) {
                if (s.activeSessionId == sessionId) {
                    if (freedCode.isEmpty()) freedCode = s.code;
                    s.activeSessionId = -1;
                    s.activePlate = "";
                    s.status = "trong";
                    break;
                }
            }
            recalculateLotCountsFromSlots();
            latestRevenueToday += 10000L;
            parkingStore.addLogWithActor(actor, "XE RA", label + " (mẫu NV)");
            setQrStatus("Đã xuất xe " + label + " (mẫu NV)");
            renderQrResultCard(true, "XE RA • " + label,
                    "Lượt #" + sessionId + (freedCode.isEmpty() ? "" : " • Trả ô " + freedCode) + " • Chế độ mẫu NV");
            Toast.makeText(this, "Đã xuất xe (Chế độ mẫu NV)", Toast.LENGTH_SHORT).show();
            if (edtPlateQr != null) edtPlateQr.setText("");
            refreshSummaryAndStats();
            renderLotSelectorButtons();
            renderRemoteSlotGrid();
            fetchRecentActivities();
            resumeScannerAfterDelay(fromScanner ? 2000L : 500L);
            return;
        }

        RetrofitClient.getApiService(this).checkOutSession(sessionId).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (response.isSuccessful()) {
                    String extra = parseMutationSummary(response.body(), "Lượt #" + sessionId);
                    parkingStore.addLogWithActor(actor, "XE RA", label + " (session #" + sessionId + ")");
                    setQrStatus("Đã xuất xe " + label + " • Đang cập nhật bãi...");
                    renderQrResultCard(true, "XE RA • " + label, extra + " • Đã đồng bộ server");
                    Toast.makeText(MainActivity.this, "Đã xuất xe " + label + " thành công", Toast.LENGTH_SHORT).show();
                    if (edtPlateQr != null) edtPlateQr.setText("");
                    syncAllAfterQrMutation();
                    resumeScannerAfterDelay(fromScanner ? 2000L : 500L);
                } else if (response.code() == 401) {
                    qrBusy = false;
                    handleUnauthorized();
                } else {
                    String errMsg = readServerError(response, "Lỗi xuất xe");
                    parkingStore.addLogWithActor(actor, "API", "Lỗi xuất xe " + label + ": " + errMsg);
                    setQrStatus(errMsg);
                    renderQrResultCard(false, "XE RA thất bại • " + label, errMsg);
                    Toast.makeText(MainActivity.this, errMsg, Toast.LENGTH_SHORT).show();
                    resumeScannerAfterDelay(1800L);
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                parkingStore.addLogWithActor(actor, "API", "Lỗi mạng khi xuất xe " + label);
                setQrStatus("Mất kết nối khi xuất xe");
                renderQrResultCard(false, "Lỗi mạng • " + label, "Không gọi được API xuất xe.");
                Toast.makeText(MainActivity.this, "Lỗi mạng khi xuất xe", Toast.LENGTH_SHORT).show();
                resumeScannerAfterDelay(1800L);
            }
        });
    }

    private String parseMutationSummary(ResponseBody body, String fallback) {
        if (body == null) return fallback;
        try (ResponseBody rb = body) {
            String raw = rb.string().trim();
            if (raw.isEmpty() || !raw.startsWith("{")) return fallback;
            JSONObject obj = new JSONObject(raw);
            JSONObject data = obj.optJSONObject("data") != null ? obj.optJSONObject("data") : obj;
            String slot = data.optString("ma_cho", "");
            int sessionId = data.optInt("id", -1);
            long fee = data.optLong("phi_gui", data.optLong("thanh_tien", -1L));

            StringBuilder sb = new StringBuilder(fallback);
            if (!slot.isEmpty()) sb.append(" • Ô ").append(slot);
            if (sessionId > 0) sb.append(" • Lượt #").append(sessionId);
            if (fee >= 0L) sb.append(" • Phí ").append(formatCurrencyVnd(fee));
            return sb.toString();
        } catch (Exception ignored) {
            return fallback;
        }
    }

    private void syncAllAfterQrMutation() {
        fetchRemoteLotsAndSlots(false);
        refreshSummaryAndStats();
        fetchRecentActivities();
    }

    private String parsePlateFromQr(String raw) {
        if (raw == null) return "";
        String s = raw.trim().toUpperCase(Locale.ROOT);
        try {
            if (s.startsWith("{")) {
                JSONObject obj = new JSONObject(s);
                String p = obj.optString("bien_so", obj.optString("plate", ""));
                return p.trim().toUpperCase(Locale.ROOT);
            }
        } catch (Exception ignored) { }
        return s;
    }

    private JSONArray extractArray(String rawJson, String key) {
        try {
            String trimmed = rawJson == null ? "" : rawJson.trim();
            if (trimmed.startsWith("[")) return new JSONArray(trimmed);
            JSONObject obj = new JSONObject(trimmed);
            if (obj.has(key) && obj.optJSONArray(key) != null) return obj.getJSONArray(key);
            Object data = obj.opt("data");
            if (data instanceof JSONArray) return (JSONArray) data;
            if (data instanceof JSONObject) {
                JSONObject dataObj = (JSONObject) data;
                if (dataObj.has(key) && dataObj.optJSONArray(key) != null) return dataObj.getJSONArray(key);
                if (dataObj.has("items") && dataObj.optJSONArray("items") != null) return dataObj.getJSONArray("items");
            }
        } catch (Exception ignored) { }
        return new JSONArray();
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }

    private static class OccupancyRingView extends View {
        private final Paint bgPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint fgPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint textPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final RectF arcRect = new RectF();
        private float ratio = 0f;
        private long revenue = 0L;

        OccupancyRingView(Context context) {
            super(context);
            bgPaint.setStyle(Paint.Style.STROKE);
            bgPaint.setStrokeWidth(22f);
            bgPaint.setColor(Color.parseColor("#E2E8F0"));

            fgPaint.setStyle(Paint.Style.STROKE);
            fgPaint.setStrokeWidth(22f);
            fgPaint.setStrokeCap(Paint.Cap.ROUND);
            fgPaint.setColor(Color.parseColor("#1D4ED8"));

            textPaint.setColor(Color.parseColor("#0F172A"));
            textPaint.setTextAlign(Paint.Align.CENTER);
            textPaint.setTextSize(34f);
            textPaint.setTypeface(Typeface.create(Typeface.DEFAULT, Typeface.BOLD));
        }

        void setData(int busy, int total, long revenue) {
            this.ratio = total > 0 ? Math.min(1f, Math.max(0f, (float) busy / total)) : 0f;
            this.revenue = revenue;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float pad = 28f;
            float size = Math.min(getWidth(), getHeight()) - pad * 2f;
            if (size <= 0f) return;
            float left = (getWidth() - size) / 2f;
            float top = (getHeight() - size) / 2f;
            arcRect.set(left, top, left + size, top + size);

            canvas.drawArc(arcRect, 0f, 360f, false, bgPaint);
            canvas.drawArc(arcRect, -90f, 360f * ratio, false, fgPaint);

            int pct = Math.round(ratio * 100f);
            canvas.drawText(pct + "%", getWidth() / 2f, getHeight() / 2f + 10f, textPaint);
        }
    }
}