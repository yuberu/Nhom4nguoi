package vn.edu.vhu.ltdd.appadminproject;

import android.Manifest;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.MenuItem;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.EditText;
import android.widget.GridLayout;
import android.widget.ImageButton;
import android.widget.LinearLayout;
import android.widget.Spinner;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.annotation.OptIn;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.camera.core.CameraSelector;
import androidx.camera.core.ExperimentalGetImage;
import androidx.camera.core.ImageAnalysis;
import androidx.camera.core.ImageProxy;
import androidx.camera.core.Preview;
import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.camera.view.PreviewView;
import androidx.core.content.ContextCompat;
import androidx.core.view.GravityCompat;
import androidx.drawerlayout.widget.DrawerLayout;

import com.google.android.material.bottomnavigation.BottomNavigationView;
import com.google.common.util.concurrent.ListenableFuture;
import com.google.mlkit.vision.barcode.BarcodeScanning;
import com.google.mlkit.vision.barcode.BarcodeScanner;
import com.google.mlkit.vision.barcode.common.Barcode;
import com.google.mlkit.vision.common.InputImage;

import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public class MainActivity extends AppCompatActivity {

    private DrawerLayout drawerLayout;
    private LinearLayout drawerMenuContainer;
    private BottomNavigationView bottomNav;
    private ImageButton btnTabBack;
    private TextView tvTopTitle, tvRoleBadge, tvSummaryStats, tvMapHeader, tvMiniMapTitle;
    private LinearLayout sectionDashboard, sectionMap, sectionQr, sectionVehicles, sectionTickets, boxOccupancy;
    private GridLayout gridSlots, gridMiniSlots, gridCameras, vehicleSquareGrid;
    private PreviewView previewView;
    private EditText edtPlateQr;
    private Spinner spVehicleType;
    private View btnQuickStaff, btnQuickPricing;

    private OccupancyRingView occupancyRingView;
    private ParkingStore store;
    private TokenManager tokenManager;
    private String role = "STAFF";
    private String actor = "staff";
    private ExecutorService cameraExecutor;
    private boolean cameraBound = false;

    private final ActivityResultLauncher<String> cameraPermLauncher =
            registerForActivityResult(new ActivityResultContracts.RequestPermission(), granted -> {
                if (granted) startCameraScanner();
                else Toast.makeText(this, "Vui lòng cấp quyền camera để quét QR", Toast.LENGTH_SHORT).show();
            });

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_main);

        store = new ParkingStore(this);
        tokenManager = new TokenManager(this);
        role = tokenManager.getRole();
        if (role == null || role.isEmpty()) role = getIntent().getStringExtra("USER_ROLE");
        if (role == null || role.isEmpty()) role = "STAFF";
        actor = getIntent().getStringExtra("USER_NAME");
        if (actor == null || actor.isEmpty()) actor = role.toLowerCase(Locale.ROOT);

        cameraExecutor = Executors.newSingleThreadExecutor();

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
        btnQuickStaff = findViewById(R.id.btnQuickStaff);
        btnQuickPricing = findViewById(R.id.btnQuickPricing);

        tvRoleBadge.setText("ADMIN".equalsIgnoreCase(role) ? "Quản trị" : "Nhân sự");
        buildCompactDrawerMenu();
        setupOccupancyChart();
        setupCameraGrid();

        ArrayAdapter<String> typeAdapter = new ArrayAdapter<>(
                this, android.R.layout.simple_spinner_dropdown_item, new String[]{"CAR", "MOTO"});
        spVehicleType.setAdapter(typeAdapter);

        findViewById(R.id.btnMenu).setOnClickListener(v -> drawerLayout.openDrawer(GravityCompat.START));
        btnTabBack.setOnClickListener(v -> bottomNav.setSelectedItemId(R.id.nav_dashboard));

        bottomNav.setOnItemSelectedListener(this::onBottomItemSelected);

        findViewById(R.id.btnQuickReports).setOnClickListener(v -> startActivity(new Intent(this, ReportActivity.class)));
        findViewById(R.id.btnQuickAudit).setOnClickListener(v -> startActivity(new Intent(this, AuditLogActivity.class)));
        btnQuickStaff.setOnClickListener(v -> openAdminScreen(StaffListActivity.class));
        btnQuickPricing.setOnClickListener(v -> {
            if (!"ADMIN".equalsIgnoreCase(role)) {
                Toast.makeText(this, "Chỉ Quản trị mới được truy cập mục này", Toast.LENGTH_SHORT).show();
                return;
            }
            Intent i = new Intent(this, PricingConfigActivity.class);
            i.putExtra("USER_NAME", actor);
            startActivity(i);
        });
        findViewById(R.id.btnOpenVehicleActivity).setOnClickListener(v -> startActivity(new Intent(this, VehicleListActivity.class)));
        findViewById(R.id.btnOpenTickets).setOnClickListener(v -> startActivity(new Intent(this, MonthlyTicketActivity.class)));

        findViewById(R.id.btnCheckIn).setOnClickListener(v -> handleCheckIn());
        findViewById(R.id.btnCheckOut).setOnClickListener(v -> handleCheckoutDialog());

        switchTab("dashboard");
    }

    @Override
    protected void onResume() {
        super.onResume();
        refreshAllViews();
    }

    private void buildCompactDrawerMenu() {
        boolean isAdmin = "ADMIN".equalsIgnoreCase(role);
        btnQuickStaff.setVisibility(isAdmin ? View.VISIBLE : View.GONE);
        btnQuickPricing.setVisibility(isAdmin ? View.VISIBLE : View.GONE);

        drawerMenuContainer.removeAllViews();

        TextView header = new TextView(this);
        header.setText("DANH MỤC QUẢN LÝ");
        header.setTextColor(Color.parseColor("#7CE8FF"));
        header.setTypeface(null, Typeface.BOLD);
        header.setTextSize(13f);
        header.setPadding(4, 0, 4, 16);
        drawerMenuContainer.addView(header);

        addDrawerPill("Tổng quan", () -> bottomNav.setSelectedItemId(R.id.nav_dashboard));
        addDrawerPill("Sơ đồ bãi", () -> bottomNav.setSelectedItemId(R.id.nav_map));
        addDrawerPill("Quét QR", () -> bottomNav.setSelectedItemId(R.id.nav_qr));
        addDrawerPill("Xe trong bãi", () -> bottomNav.setSelectedItemId(R.id.nav_vehicles));
        addDrawerPill("Vé tháng", () -> bottomNav.setSelectedItemId(R.id.nav_tickets));
        addDrawerPill("Báo cáo & Biểu đồ", () -> startActivity(new Intent(this, ReportActivity.class)));
        addDrawerPill("Nhật ký thao tác", () -> startActivity(new Intent(this, AuditLogActivity.class)));

        if (isAdmin) {
            addDrawerPill("Nhân sự & Ca trực", () -> openAdminScreen(StaffListActivity.class));
            addDrawerPill("Cài đặt bảng giá", () -> {
                Intent i = new Intent(this, PricingConfigActivity.class);
                i.putExtra("USER_NAME", actor);
                startActivity(i);
            });
        }

        addDrawerPill("Đăng xuất", () -> {
            tokenManager.clear();
            startActivity(new Intent(this, LoginActivity.class));
            finish();
        });
    }

    private void addDrawerPill(String label, Runnable action) {
        TextView pill = new TextView(this);
        pill.setText(label);
        pill.setTextColor(Color.WHITE);
        pill.setTypeface(null, Typeface.BOLD);
        pill.setTextSize(13f);
        pill.setSingleLine(true);
        pill.setBackgroundResource(R.drawable.bg_drawer_pill);
        pill.setPadding(28, 14, 28, 14);

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        );
        lp.bottomMargin = 14;
        pill.setLayoutParams(lp);

        pill.setOnClickListener(v -> {
            drawerLayout.closeDrawer(GravityCompat.START);
            action.run();
        });

        drawerMenuContainer.addView(pill);
    }

    private void setupOccupancyChart() {
        occupancyRingView = new OccupancyRingView(this);
        boxOccupancy.removeAllViews();
        boxOccupancy.addView(occupancyRingView, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    }

    private void setupCameraGrid() {
        gridCameras.removeAllViews();
        String[] cams = {
                "CAM-01 • Cổng Vào",
                "CAM-02 • Cổng Ra",
                "CAM-03 • Khu A (Ô tô)",
                "CAM-04 • Khu B (Xe máy)"
        };
        for (int i = 0; i < cams.length; i++) {
            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setBackgroundResource(R.drawable.bg_drawer_pill);
            card.setPadding(12, 12, 12, 12);

            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = 175;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(6, 6, 6, 6);
            card.setLayoutParams(lp);

            TextView live = new TextView(this);
            live.setText("● LIVE  1080p");
            live.setTextColor(Color.parseColor("#00E676"));
            live.setTypeface(null, Typeface.BOLD);
            live.setTextSize(11f);

            TextView title = new TextView(this);
            title.setText(cams[i]);
            title.setTextColor(Color.WHITE);
            title.setTypeface(null, Typeface.BOLD);
            title.setTextSize(12f);

            View lens = new View(this);
            lens.setBackgroundColor(Color.parseColor("#22FFFFFF"));
            LinearLayout.LayoutParams lensLp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, 0);
            lensLp.weight = 1f;
            lensLp.topMargin = 8;
            lens.setLayoutParams(lensLp);

            card.addView(live);
            card.addView(lens);
            card.addView(title);

            final String camName = cams[i];
            card.setOnClickListener(v -> Toast.makeText(this, "Đang xem " + camName, Toast.LENGTH_SHORT).show());
            gridCameras.addView(card);
        }
    }

    private void openAdminScreen(Class<?> cls) {
        if (!"ADMIN".equalsIgnoreCase(role)) {
            Toast.makeText(this, "Chỉ Quản trị mới được truy cập mục này", Toast.LENGTH_SHORT).show();
            return;
        }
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
        sectionDashboard.setVisibility("dashboard".equals(tab) ? View.VISIBLE : View.GONE);
        sectionMap.setVisibility("map".equals(tab) ? View.VISIBLE : View.GONE);
        sectionQr.setVisibility("qr".equals(tab) ? View.VISIBLE : View.GONE);
        sectionVehicles.setVisibility("vehicles".equals(tab) ? View.VISIBLE : View.GONE);
        sectionTickets.setVisibility("tickets".equals(tab) ? View.VISIBLE : View.GONE);

        btnTabBack.setVisibility("dashboard".equals(tab) ? View.GONE : View.VISIBLE);

        if ("dashboard".equals(tab)) tvTopTitle.setText("Tổng quan");
        else if ("map".equals(tab)) tvTopTitle.setText("Sơ đồ bãi (" + store.getTotalSlots() + " chỗ)");
        else if ("qr".equals(tab)) {
            tvTopTitle.setText("Quét QR vào/ra");
            ensureCameraAndScan();
        } else if ("vehicles".equals(tab)) tvTopTitle.setText("Xe trong bãi");
        else if ("tickets".equals(tab)) tvTopTitle.setText("Vé tháng");

        refreshAllViews();
    }

    private void refreshAllViews() {
        List<ParkingStore.VehicleRecord> all = store.getVehicles();
        int insideCount = 0;
        Set<String> occupiedSlots = new HashSet<>();
        Map<String, String> occupiedMap = new HashMap<>();
        for (ParkingStore.VehicleRecord v : all) {
            if (v.inside) {
                insideCount++;
                occupiedSlots.add(v.slotCode);
                occupiedMap.put(v.slotCode, v.plate);
            }
        }
        int total = store.getTotalSlots();
        int free = Math.max(0, total - insideCount);
        int rate = total == 0 ? 0 : (insideCount * 100 / total);

        if (occupancyRingView != null) {
            occupancyRingView.setData(rate, insideCount, total);
        }

        tvMiniMapTitle.setText("Trống " + free + " • Đỗ " + insideCount);
        renderMiniSlots(total, occupiedSlots);

        tvSummaryStats.setText("Doanh thu đã thu: " + ParkingStore.formatMoney(store.getTotalRevenue())
                + "   |   Giá: Ô tô " + ParkingStore.formatMoney(store.getCarFeePerHour()) + "/h • Xe máy "
                + ParkingStore.formatMoney(store.getMotoFeePerHour()) + "/h");

        renderSlotMap(occupiedMap, insideCount, free);
        renderVehicleSquares(all);
    }

    private void renderMiniSlots(int totalSlots, Set<String> occupiedSlots) {
        gridMiniSlots.removeAllViews();
        int carSlots = store.getCarSlots();
        int motoSlots = store.getMotoSlots();
        int count = 0;
        for (int i = 1; i <= carSlots && count < totalSlots; i++, count++) {
            addMiniDot(occupiedSlots.contains(String.format(Locale.US, "A-%02d", i)));
        }
        for (int i = 1; i <= motoSlots && count < totalSlots; i++, count++) {
            addMiniDot(occupiedSlots.contains(String.format(Locale.US, "B-%02d", i)));
        }
    }

    private void addMiniDot(boolean occupied) {
        View cell = new View(this);
        GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
        lp.width = 0;
        lp.height = 18;
        lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
        lp.setMargins(2, 2, 2, 2);
        cell.setLayoutParams(lp);
        cell.setBackgroundColor(occupied ? Color.parseColor("#EF4444") : Color.parseColor("#22C55E"));
        gridMiniSlots.addView(cell);
    }

    private void renderSlotMap(Map<String, String> occupiedMap, int occupied, int free) {
        int carSlots = store.getCarSlots();
        int motoSlots = store.getMotoSlots();
        tvMapHeader.setText("Trống " + free + " • Đỗ " + occupied + " • Khu A: " + carSlots + " • Khu B: " + motoSlots);

        gridSlots.removeAllViews();
        for (int i = 1; i <= carSlots; i++) {
            String code = String.format(Locale.US, "A-%02d", i);
            addSlotTile(code, occupiedMap.get(code));
        }
        for (int i = 1; i <= motoSlots; i++) {
            String code = String.format(Locale.US, "B-%02d", i);
            addSlotTile(code, occupiedMap.get(code));
        }
    }

    private void addSlotTile(String code, String plateIfOccupied) {
        TextView tile = new TextView(this);
        GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
        lp.width = 0;
        lp.height = 120;
        lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
        lp.setMargins(6, 6, 6, 6);
        tile.setLayoutParams(lp);
        tile.setGravity(Gravity.CENTER);
        tile.setTextSize(11f);
        tile.setTypeface(null, Typeface.BOLD);
        tile.setTextColor(Color.parseColor("#102A43"));

        if (plateIfOccupied != null) {
            tile.setBackgroundResource(R.drawable.bg_slot_occupied);
            tile.setText(code + "\n" + plateIfOccupied);
            tile.setOnClickListener(v -> {
                edtPlateQr.setText(plateIfOccupied);
                bottomNav.setSelectedItemId(R.id.nav_qr);
                handleCheckoutDialog();
            });
        } else {
            tile.setBackgroundResource(R.drawable.bg_slot_free);
            tile.setText(code + "\nTrống");
        }
        gridSlots.addView(tile);
    }

    private void renderVehicleSquares(List<ParkingStore.VehicleRecord> all) {
        if (vehicleSquareGrid == null) {
            vehicleSquareGrid = new GridLayout(this);
            vehicleSquareGrid.setColumnCount(2);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = 10;
            vehicleSquareGrid.setLayoutParams(lp);
            sectionVehicles.addView(vehicleSquareGrid);
        }
        vehicleSquareGrid.removeAllViews();

        for (int i = 0; i < all.size(); i++) {
            ParkingStore.VehicleRecord v = all.get(i);
            long fee = v.inside ? store.calculateFee(v) : v.feePaid;

            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setPadding(16, 16, 16, 16);
            card.setBackgroundResource(v.inside ? R.drawable.bg_vehicle_inside : R.drawable.bg_vehicle_left);

            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = 230;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(8, 8, 8, 8);
            card.setLayoutParams(lp);

            TextView tvStt = new TextView(this);
            tvStt.setText("#" + (i + 1) + " • " + (v.inside ? "ĐANG ĐỖ" : "ĐÃ RỜI"));
            tvStt.setTextColor(Color.WHITE);
            tvStt.setTypeface(null, Typeface.BOLD);
            tvStt.setTextSize(12f);

            TextView tvPlate = new TextView(this);
            tvPlate.setText(v.plate + " (" + v.slotCode + ")");
            tvPlate.setTextColor(Color.WHITE);
            tvPlate.setTypeface(null, Typeface.BOLD);
            tvPlate.setTextSize(15f);

            TextView tvFee = new TextView(this);
            tvFee.setText(ParkingStore.formatMoney(fee));
            tvFee.setTextColor(Color.WHITE);
            tvFee.setTypeface(null, Typeface.BOLD);
            tvFee.setBackgroundColor(Color.parseColor("#33000000"));
            tvFee.setPadding(10, 4, 10, 4);
            tvFee.setTextSize(13f);

            card.addView(tvStt);
            card.addView(tvPlate);
            card.addView(tvFee);

            if (v.inside) {
                card.setOnClickListener(view -> {
                    edtPlateQr.setText(v.plate);
                    bottomNav.setSelectedItemId(R.id.nav_qr);
                    handleCheckoutDialog();
                });
            }
            vehicleSquareGrid.addView(card);
        }
    }

    private void handleCheckIn() {
        String plate = edtPlateQr.getText().toString().trim();
        if (plate.isEmpty()) { edtPlateQr.setError("Nhập hoặc quét biển số"); return; }
        String type = String.valueOf(spVehicleType.getSelectedItem());
        try {
            ParkingStore.VehicleRecord v = store.checkIn(plate, type, actor);
            Toast.makeText(this, "Đã cho xe " + v.plate + " vào ô " + v.slotCode, Toast.LENGTH_SHORT).show();
            edtPlateQr.setText("");
            refreshAllViews();
        } catch (Exception e) {
            Toast.makeText(this, e.getMessage(), Toast.LENGTH_SHORT).show();
        }
    }

    private void handleCheckoutDialog() {
        String plate = edtPlateQr.getText().toString().trim();
        if (plate.isEmpty()) { edtPlateQr.setError("Nhập hoặc quét biển số xe ra"); return; }

        ParkingStore.VehicleRecord target = null;
        for (ParkingStore.VehicleRecord v : store.getVehicles()) {
            if (v.inside && v.plate.equalsIgnoreCase(plate)) { target = v; break; }
        }
        if (target == null) {
            Toast.makeText(this, "Không tìm thấy xe đang đỗ với biển số này", Toast.LENGTH_SHORT).show();
            return;
        }

        final ParkingStore.VehicleRecord rec = target;
        final long fee = store.calculateFee(rec);
        final String[] methods = {"Tiền mặt", "QR Chuyển khoản", "Ví điện tử"};
        final int[] selected = {0};

        new AlertDialog.Builder(this)
                .setTitle("Xác nhận xe ra - " + rec.plate)
                .setMessage("Ô: " + rec.slotCode + "\nPhí tạm tính: " + ParkingStore.formatMoney(fee))
                .setSingleChoiceItems(methods, 0, (d, which) -> selected[0] = which)
                .setPositiveButton("Thanh toán & xuất hóa đơn", (d, which) -> {
                    String method = methods[selected[0]];
                    ParkingStore.VehicleRecord done = store.checkOut(rec.plate, method, fee, actor);
                    String invoice = store.buildInvoiceText(done, fee, method);
                    refreshAllViews();
                    new AlertDialog.Builder(this)
                            .setTitle("Hóa đơn giữ xe")
                            .setMessage(invoice)
                            .setPositiveButton("Chia sẻ / Lưu .txt", (di, w) -> store.shareInvoiceFile(this, invoice, done.plate))
                            .setNegativeButton("Đóng", null)
                            .show();
                })
                .setNegativeButton("Hủy", null)
                .show();
    }

    private void ensureCameraAndScan() {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            startCameraScanner();
        } else {
            cameraPermLauncher.launch(Manifest.permission.CAMERA);
        }
    }

    private void startCameraScanner() {
        if (cameraBound) return;
        ListenableFuture<ProcessCameraProvider> future = ProcessCameraProvider.getInstance(this);
        future.addListener(() -> {
            try {
                ProcessCameraProvider provider = future.get();
                Preview preview = new Preview.Builder().build();
                preview.setSurfaceProvider(previewView.getSurfaceProvider());

                ImageAnalysis analysis = new ImageAnalysis.Builder()
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .build();
                BarcodeScanner scanner = BarcodeScanning.getClient();
                analysis.setAnalyzer(cameraExecutor, imageProxy -> analyzeBarcode(scanner, imageProxy));

                provider.unbindAll();
                provider.bindToLifecycle(this, CameraSelector.DEFAULT_BACK_CAMERA, preview, analysis);
                cameraBound = true;
            } catch (Exception ignored) {
            }
        }, ContextCompat.getMainExecutor(this));
    }

    @OptIn(markerClass = ExperimentalGetImage.class)
    private void analyzeBarcode(BarcodeScanner scanner, ImageProxy imageProxy) {
        if (imageProxy.getImage() == null) { imageProxy.close(); return; }
        InputImage img = InputImage.fromMediaImage(imageProxy.getImage(), imageProxy.getImageInfo().getRotationDegrees());
        scanner.process(img)
                .addOnSuccessListener(barcodes -> {
                    for (Barcode b : barcodes) {
                        String raw = b.getRawValue();
                        if (raw != null && !raw.trim().isEmpty()) {
                            runOnUiThread(() -> edtPlateQr.setText(raw.trim().toUpperCase(Locale.ROOT)));
                            break;
                        }
                    }
                })
                .addOnCompleteListener(t -> imageProxy.close());
    }

    @Override
    protected void onDestroy() {
        super.onDestroy();
        if (cameraExecutor != null) cameraExecutor.shutdown();
    }

    private static class OccupancyRingView extends View {
        private int percent = 0;
        private int occupied = 0;
        private int total = 50;

        OccupancyRingView(Context context) {
            super(context);
        }

        void setData(int percent, int occupied, int total) {
            this.percent = percent;
            this.occupied = occupied;
            this.total = total;
            invalidate();
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float size = Math.min(getWidth(), getHeight()) - 28f;
            float left = (getWidth() - size) / 2f;
            float top = (getHeight() - size) / 2f;
            RectF rect = new RectF(left, top, left + size, top + size);

            Paint track = new Paint(Paint.ANTI_ALIAS_FLAG);
            track.setStyle(Paint.Style.STROKE);
            track.setStrokeWidth(16f);
            track.setColor(Color.parseColor("#33FFFFFF"));
            canvas.drawArc(rect, 0, 360, false, track);

            Paint arc = new Paint(Paint.ANTI_ALIAS_FLAG);
            arc.setStyle(Paint.Style.STROKE);
            arc.setStrokeWidth(16f);
            arc.setStrokeCap(Paint.Cap.ROUND);
            arc.setColor(Color.parseColor("#00E676"));
            canvas.drawArc(rect, -90, (percent * 360f) / 100f, false, arc);

            Paint txt = new Paint(Paint.ANTI_ALIAS_FLAG);
            txt.setColor(Color.WHITE);
            txt.setTextAlign(Paint.Align.CENTER);
            txt.setFakeBoldText(true);
            txt.setTextSize(34f);
            canvas.drawText(percent + "%", getWidth() / 2f, getHeight() / 2f - 4f, txt);

            txt.setTextSize(22f);
            canvas.drawText(occupied + "/" + total + " chỗ", getWidth() / 2f, getHeight() / 2f + 28f, txt);
        }
    }
}