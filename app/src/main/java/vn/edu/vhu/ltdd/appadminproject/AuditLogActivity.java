// AuditLogActivity.java
package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class AuditLogActivity extends AppCompatActivity {

    private ParkingStore store;
    private LinearLayout listContainer;
    private TextView tvStatus;
    private Button btnRefresh;
    private String activeFilter = "ALL"; // ALL | AUTH | SESSION | SYSTEM

    private final List<String> allMergedLogs = new ArrayList<>();

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new ParkingStore(this);
        TokenManager tm = new TokenManager(this);
        String actor = tm.getUsername();
        if (actor == null || actor.trim().isEmpty()) {
            actor = "ADMIN".equalsIgnoreCase(tm.getRole()) ? "admin" : "nv01";
        }
        store.addLogWithActor(actor, "MỞ MÀN", "Xem Nhật ký thao tác");

        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(Color.parseColor("#F5F7FB"));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(24, 24, 24, 32);

        LinearLayout header = new LinearLayout(this);
        header.setOrientation(LinearLayout.HORIZONTAL);
        header.setGravity(Gravity.CENTER_VERTICAL);

        TextView title = new TextView(this);
        title.setText("Nhật ký thao tác");
        title.setTextSize(20f);
        title.setTypeface(null, Typeface.BOLD);
        title.setTextColor(Color.parseColor("#0F172A"));
        header.addView(title, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        btnRefresh = new Button(this);
        btnRefresh.setAllCaps(false);
        btnRefresh.setText("Làm mới");
        btnRefresh.setOnClickListener(v -> loadLogs());
        header.addView(btnRefresh);

        root.addView(header);

        HorizontalScrollView filterScroll = new HorizontalScrollView(this);
        filterScroll.setHorizontalScrollBarEnabled(false);
        LinearLayout filterRow = new LinearLayout(this);
        filterRow.setOrientation(LinearLayout.HORIZONTAL);
        filterRow.setPadding(0, 12, 0, 6);

        filterRow.addView(makeFilterBtn("Tất cả", "ALL"));
        filterRow.addView(makeFilterBtn("Đăng nhập/ra", "AUTH"));
        filterRow.addView(makeFilterBtn("Xe vào/ra", "SESSION"));
        filterRow.addView(makeFilterBtn("Hệ thống", "SYSTEM"));

        filterScroll.addView(filterRow);
        root.addView(filterScroll);

        tvStatus = new TextView(this);
        tvStatus.setTextSize(12f);
        tvStatus.setTextColor(Color.parseColor("#64748B"));
        tvStatus.setPadding(0, 8, 0, 12);
        root.addView(tvStatus);

        listContainer = new LinearLayout(this);
        listContainer.setOrientation(LinearLayout.VERTICAL);
        root.addView(listContainer);

        scroll.addView(root);
        setContentView(scroll);

        loadLogs();
    }

    private Button makeFilterBtn(String label, String key) {
        Button b = new Button(this);
        b.setAllCaps(false);
        b.setText(label);
        b.setTextSize(12f);
        boolean selected = key.equals(activeFilter);
        b.setBackgroundResource(selected ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
        b.setTextColor(Color.parseColor(selected ? "#1D4ED8" : "#0F172A"));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = 10;
        b.setLayoutParams(lp);
        b.setOnClickListener(v -> {
            activeFilter = key;
            rebuildFilterBar((LinearLayout) b.getParent());
            renderFilteredLogs();
        });
        b.setTag(key);
        return b;
    }

    private void rebuildFilterBar(LinearLayout row) {
        for (int i = 0; i < row.getChildCount(); i++) {
            if (row.getChildAt(i) instanceof Button) {
                Button b = (Button) row.getChildAt(i);
                String key = String.valueOf(b.getTag());
                boolean selected = key.equals(activeFilter);
                b.setBackgroundResource(selected ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
                b.setTextColor(Color.parseColor(selected ? "#1D4ED8" : "#0F172A"));
            }
        }
    }

    private void loadLogs() {
        List<String> localLogs = new ArrayList<>();
        try {
            List<String> raw = store.getLogs();
            if (raw != null) localLogs.addAll(raw);
        } catch (Exception ignored) { }

        allMergedLogs.clear();
        allMergedLogs.addAll(localLogs);
        renderFilteredLogs();
        tvStatus.setText("Đang đồng bộ thao tác cục bộ + lượt xe API...");
        btnRefresh.setEnabled(false);

        RetrofitClient.getApiService(this)
                .getSessions(null, null, 50, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;
                        btnRefresh.setEnabled(true);

                        if (!response.isSuccessful() || response.body() == null) {
                            tvStatus.setText("Log cục bộ (" + localLogs.size() + " mục) • API trả HTTP " + response.code());
                            return;
                        }

                        List<String> apiLogs = new ArrayList<>();
                        try (ResponseBody rb = response.body()) {
                            JSONArray arr = extractSessionsArray(rb.string());
                            String fallbackNow = new SimpleDateFormat("dd/MM/yyyy HH:mm:ss", Locale.getDefault()).format(new Date());
                            for (int i = 0; i < arr.length(); i++) {
                                JSONObject o = arr.optJSONObject(i);
                                if (o == null) continue;
                                String plate = o.optString("bien_so", o.optString("plate", "N/A"))
                                        .trim().toUpperCase(Locale.ROOT);
                                String status = o.optString("trang_thai", "dang_gui").trim().toLowerCase(Locale.ROOT);
                                boolean isOut = "da_tra".equals(status) || "da_xuat".equals(status) || "out".equals(status);
                                String action = isOut ? "XE RA" : "XE VÀO";
                                String lot = o.optString("ten_bai_xe", "");
                                if (lot.isEmpty()) {
                                    int lotId = o.optInt("bai_xe_id", -1);
                                    lot = lotId > 0 ? "Bãi #" + lotId : "Bãi xe";
                                }
                                String slot = o.optString("ma_cho", "");
                                String time = isOut
                                        ? firstNonEmpty(o.optString("thoi_gian_ra", ""), o.optString("thoi_gian_vao", ""))
                                        : firstNonEmpty(o.optString("thoi_gian_vao", ""), o.optString("created_at", ""));
                                if (time.isEmpty()) time = fallbackNow;

                                String line = "[" + time + "] [" + action + "] " + plate + " • " + lot
                                        + (slot.isEmpty() ? "" : " • Ô " + slot);
                                apiLogs.add(line);
                            }
                        } catch (Exception ignored) { }

                        Set<String> dedup = new LinkedHashSet<>();
                        dedup.addAll(localLogs);
                        dedup.addAll(apiLogs);

                        allMergedLogs.clear();
                        allMergedLogs.addAll(dedup);
                        tvStatus.setText("Đồng bộ API + cục bộ (" + allMergedLogs.size() + " mục)");
                        renderFilteredLogs();
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        btnRefresh.setEnabled(true);
                        tvStatus.setText("Mất kết nối API — hiển thị log cục bộ (" + localLogs.size() + " mục)");
                        renderFilteredLogs();
                    }
                });
    }

    private void renderFilteredLogs() {
        listContainer.removeAllViews();
        List<String> shown = new ArrayList<>();
        for (String line : allMergedLogs) {
            if (matchesFilter(line, activeFilter)) {
                shown.add(line);
            }
        }

        if (shown.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText("Không có nhật ký phù hợp bộ lọc");
            empty.setTextColor(Color.parseColor("#64748B"));
            empty.setPadding(12, 16, 12, 16);
            listContainer.addView(empty);
            return;
        }

        for (String line : shown) {
            TextView tv = new TextView(this);
            tv.setText(line);
            tv.setTextColor(Color.parseColor("#0F172A"));
            tv.setBackgroundResource(R.drawable.bg_card_light);
            tv.setPadding(20, 16, 20, 16);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
            lp.topMargin = 12;
            listContainer.addView(tv, lp);
        }
    }

    private boolean matchesFilter(String line, String filter) {
        if ("ALL".equals(filter)) return true;
        String u = line.toUpperCase(Locale.ROOT);
        if ("AUTH".equals(filter)) {
            return u.contains("[ĐĂNG NHẬP]") || u.contains("[ĐĂNG XUẤT]") || u.contains("[LỖI ĐĂNG NHẬP]");
        }
        if ("SESSION".equals(filter)) {
            return u.contains("[XE VÀO]") || u.contains("[XE RA]");
        }
        if ("SYSTEM".equals(filter)) {
            return u.contains("[ĐỔI GIÁ]") || u.contains("[VÉ THÁNG]") || u.contains("[MỞ MÀN]") || u.contains("[HỆ THỐNG]") || u.contains("[API]");
        }
        return true;
    }

    private String firstNonEmpty(String a, String b) {
        if (a != null && !a.trim().isEmpty()) return a.trim();
        if (b != null && !b.trim().isEmpty()) return b.trim();
        return "";
    }

    private JSONArray extractSessionsArray(String rawJson) {
        try {
            String trimmed = rawJson == null ? "" : rawJson.trim();
            if (trimmed.startsWith("[")) return new JSONArray(trimmed);
            JSONObject obj = new JSONObject(trimmed);
            if (obj.has("luot_gui") && obj.optJSONArray("luot_gui") != null) {
                return obj.getJSONArray("luot_gui");
            }
            Object data = obj.opt("data");
            if (data instanceof JSONArray) return (JSONArray) data;
            if (data instanceof JSONObject) {
                JSONObject dataObj = (JSONObject) data;
                if (dataObj.has("luot_gui") && dataObj.optJSONArray("luot_gui") != null) {
                    return dataObj.getJSONArray("luot_gui");
                }
                if (dataObj.has("items") && dataObj.optJSONArray("items") != null) {
                    return dataObj.getJSONArray("items");
                }
            }
        } catch (Exception ignored) { }
        return new JSONArray();
    }
}