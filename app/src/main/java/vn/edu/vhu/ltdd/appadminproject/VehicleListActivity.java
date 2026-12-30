package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class VehicleListActivity extends AppCompatActivity {

    private static class VehicleRow {
        int id;
        String plate;
        String typeLabel;
        String slotCode;
        String timeText;
        boolean inside;
        long fee;
    }

    private EditText edtSearch;
    private Button chipAll, chipInside, chipLeft;
    private LinearLayout listContainer;
    private TextView tvStatus;
    private String filter = "ALL"; // ALL | INSIDE | LEFT
    private final List<VehicleRow> rows = new ArrayList<>();
    private TokenManager tokenManager;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        tokenManager = new TokenManager(this);
        buildUi();
        loadFromApi();
    }

    @Override
    protected void onResume() {
        super.onResume();
        loadFromApi();
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FB"));
        root.setPadding(dp(14), dp(14), dp(14), dp(14));

        TextView title = new TextView(this);
        title.setText("Xe trong bãi");
        title.setTextSize(20f);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextColor(Color.parseColor("#0F172A"));
        root.addView(title);

        tvStatus = new TextView(this);
        tvStatus.setText("Đang đồng bộ từ máy chủ...");
        tvStatus.setTextSize(12f);
        tvStatus.setTextColor(Color.parseColor("#64748B"));
        tvStatus.setPadding(0, dp(4), 0, 0);
        root.addView(tvStatus);

        edtSearch = new EditText(this);
        edtSearch.setHint("Tìm theo biển số");
        edtSearch.setBackgroundResource(R.drawable.bg_chip_idle);
        edtSearch.setPadding(dp(14), dp(10), dp(14), dp(10));
        edtSearch.setTextColor(Color.parseColor("#0F172A"));
        edtSearch.setTextSize(14f);
        LinearLayout.LayoutParams sLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        sLp.topMargin = dp(10);
        root.addView(edtSearch, sLp);

        LinearLayout chips = new LinearLayout(this);
        chips.setOrientation(LinearLayout.HORIZONTAL);
        chips.setPadding(0, dp(10), 0, dp(10));
        chipAll = makeChip("Tất cả", "ALL");
        chipInside = makeChip("Đang đỗ", "INSIDE");
        chipLeft = makeChip("Đã rời", "LEFT");
        chips.addView(chipAll);
        chips.addView(chipInside);
        chips.addView(chipLeft);
        root.addView(chips);

        edtSearch.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { renderRows(); }
            @Override public void afterTextChanged(Editable s) { }
        });

        ScrollView scroll = new ScrollView(this);
        listContainer = new LinearLayout(this);
        listContainer.setOrientation(LinearLayout.VERTICAL);
        scroll.addView(listContainer);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        refreshChips();
    }

    private Button makeChip(String text, String mode) {
        Button b = new Button(this);
        b.setText(text);
        b.setAllCaps(false);
        b.setTextSize(12f);
        b.setTypeface(Typeface.DEFAULT_BOLD);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                0, dp(38), 1f);
        lp.rightMargin = dp(6);
        b.setLayoutParams(lp);
        b.setOnClickListener(v -> {
            filter = mode;
            refreshChips();
            renderRows();
        });
        return b;
    }

    private void refreshChips() {
        styleChip(chipAll, "ALL".equals(filter));
        styleChip(chipInside, "INSIDE".equals(filter));
        styleChip(chipLeft, "LEFT".equals(filter));
    }

    private void styleChip(Button b, boolean active) {
        b.setBackgroundResource(active ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
        b.setTextColor(Color.parseColor(active ? "#1D4ED8" : "#64748B"));
    }

    private void loadFromApi() {
        RetrofitClient.getApiService(this)
                .getSessions(null, null, 200, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                        if (isFinishing() || isDestroyed()) return;

                        if (response.code() == 401) {
                            tokenManager.clear();
                            RetrofitClient.reset();
                            Toast.makeText(VehicleListActivity.this, "Phiên đăng nhập hết hạn", Toast.LENGTH_SHORT).show();
                            finish();
                            return;
                        }

                        if (!response.isSuccessful() || response.body() == null) {
                            rows.clear();
                            tvStatus.setText("Không tải được danh sách xe (HTTP " + response.code() + ")");
                            renderRows();
                            return;
                        }

                        try (ResponseBody rb = response.body()) {
                            JSONArray arr = extractArray(rb.string(), "luot_gui");
                            rows.clear();
                            for (int i = 0; i < arr.length(); i++) {
                                JSONObject o = arr.optJSONObject(i);
                                if (o == null) continue;
                                VehicleRow r = new VehicleRow();
                                r.id = o.optInt("id", i + 1);
                                r.plate = o.optString("bien_so", "");
                                String rawType = o.optString("loai_xe", "xe_may").toLowerCase(Locale.ROOT);
                                r.typeLabel = rawType.contains("o_to") || rawType.contains("car") ? "Ô tô" : "Xe máy";
                                r.slotCode = o.optString("ma_cho", "Bãi #" + o.optInt("bai_xe_id", 1));
                                String status = o.optString("trang_thai", "dang_gui").toLowerCase(Locale.ROOT);
                                r.inside = status.contains("dang") || status.contains("vao");
                                r.fee = o.optLong("phi", o.optLong("tong_tien", 0L));
                                r.timeText = o.optString("gio_vao", "");
                                rows.add(r);
                            }
                            tvStatus.setText("Đồng bộ máy chủ: " + rows.size() + " lượt");
                            renderRows();
                        } catch (Exception e) {
                            rows.clear();
                            tvStatus.setText("Lỗi đọc dữ liệu xe từ máy chủ");
                            renderRows();
                        }
                    }

                    @Override
                    public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        rows.clear();
                        tvStatus.setText("Không kết nối được API danh sách xe");
                        renderRows();
                    }
                });
    }

    private void renderRows() {
        listContainer.removeAllViews();
        String query = edtSearch.getText() == null
                ? ""
                : edtSearch.getText().toString().trim().toUpperCase(Locale.ROOT);

        int shown = 0;
        for (VehicleRow r : rows) {
            if ("INSIDE".equals(filter) && !r.inside) continue;
            if ("LEFT".equals(filter) && r.inside) continue;
            if (!query.isEmpty() && !r.plate.toUpperCase(Locale.ROOT).contains(query)) continue;
            shown++;

            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.HORIZONTAL);
            card.setGravity(Gravity.CENTER_VERTICAL);
            card.setBackgroundResource(R.drawable.bg_card_light);
            card.setPadding(dp(14), dp(12), dp(14), dp(12));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = dp(10);
            card.setLayoutParams(lp);

            LinearLayout left = new LinearLayout(this);
            left.setOrientation(LinearLayout.VERTICAL);

            TextView tvPlate = new TextView(this);
            tvPlate.setText(r.plate);
            tvPlate.setTextSize(15f);
            tvPlate.setTypeface(Typeface.DEFAULT_BOLD);
            tvPlate.setTextColor(Color.parseColor("#0F172A"));

            TextView tvMeta = new TextView(this);
            String sub = r.typeLabel + " • " + r.slotCode;
            if (r.fee > 0) sub += " • " + formatMoney(r.fee);
            tvMeta.setText(sub);
            tvMeta.setTextSize(12f);
            tvMeta.setTextColor(Color.parseColor("#64748B"));

            left.addView(tvPlate);
            left.addView(tvMeta);
            card.addView(left, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

            TextView badge = new TextView(this);
            badge.setText(r.inside ? "Đang đỗ" : "Đã rời");
            badge.setTextSize(12f);
            badge.setTypeface(Typeface.DEFAULT_BOLD);
            badge.setBackgroundResource(r.inside ? R.drawable.bg_slot_free : R.drawable.bg_chip_idle);
            badge.setTextColor(Color.parseColor(r.inside ? "#166534" : "#64748B"));
            badge.setPadding(dp(10), dp(5), dp(10), dp(5));
            card.addView(badge);

            if (r.inside && r.id > 0) {
                card.setOnClickListener(v -> new AlertDialog.Builder(this)
                        .setTitle("Xuất xe " + r.plate)
                        .setMessage("Xác nhận cho xe ra trên máy chủ?")
                        .setPositiveButton("Cho xe ra", (d, w) -> checkOutApi(r.id))
                        .setNegativeButton("Hủy", null)
                        .show());
            }
            listContainer.addView(card);
        }

        if (shown == 0) {
            TextView empty = new TextView(this);
            empty.setText("Không có dữ liệu xe phù hợp");
            empty.setTextColor(Color.parseColor("#64748B"));
            empty.setPadding(dp(6), dp(16), dp(6), dp(16));
            listContainer.addView(empty);
        }
    }

    private void checkOutApi(int sessionId) {
        RetrofitClient.getApiService(this).checkOutSession(sessionId).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                if (isFinishing() || isDestroyed()) return;
                if (response.isSuccessful()) {
                    Toast.makeText(VehicleListActivity.this, "Đã xuất xe", Toast.LENGTH_SHORT).show();
                    loadFromApi();
                } else if (response.code() == 401) {
                    tokenManager.clear();
                    RetrofitClient.reset();
                    Toast.makeText(VehicleListActivity.this, "Phiên đăng nhập hết hạn", Toast.LENGTH_SHORT).show();
                    finish();
                } else {
                    Toast.makeText(VehicleListActivity.this, "Lỗi xuất xe (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) return;
                Toast.makeText(VehicleListActivity.this, "Lỗi mạng khi xuất xe", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private JSONArray extractArray(String raw, String key) {
        try {
            if (raw == null) return new JSONArray();
            String t = raw.trim();
            if (t.startsWith("[")) return new JSONArray(t);
            JSONObject obj = new JSONObject(t);
            if (obj.optJSONArray(key) != null) return obj.getJSONArray(key);
            JSONObject data = obj.optJSONObject("data");
            if (data != null && data.optJSONArray(key) != null) return data.getJSONArray(key);
            if (obj.optJSONArray("data") != null) return obj.getJSONArray("data");
        } catch (Exception ignored) { }
        return new JSONArray();
    }

    private String formatMoney(long amount) {
        NumberFormat nf = NumberFormat.getInstance(new Locale("vi", "VN"));
        return nf.format(amount) + "đ";
    }

    private int dp(int v) {
        return Math.round(v * getResources().getDisplayMetrics().density);
    }
}