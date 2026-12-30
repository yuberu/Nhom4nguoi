package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.List;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class StaffListActivity extends AppCompatActivity {

    private static class StaffRow {
        String id;
        String name;
        String shift;
        String role;
        String state; // TRUC | SAP | NGHI
    }

    private LinearLayout listContainer;
    private TextView tvStats;
    private final List<StaffRow> rows = new ArrayList<>();

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        buildUi();
        loadUsers();
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FB"));
        root.setPadding(dp(14), dp(14), dp(14), dp(14));

        TextView title = new TextView(this);
        title.setText("Nhân sự & ca trực");
        title.setTextSize(20f);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextColor(Color.parseColor("#0F172A"));
        root.addView(title);

        tvStats = new TextView(this);
        tvStats.setText("Đang trực 0 • Sắp vào ca 0");
        tvStats.setTextColor(Color.parseColor("#1D4ED8"));
        tvStats.setTypeface(Typeface.DEFAULT_BOLD);
        tvStats.setPadding(0, dp(8), 0, dp(10));
        root.addView(tvStats);

        ScrollView scroll = new ScrollView(this);
        listContainer = new LinearLayout(this);
        listContainer.setOrientation(LinearLayout.VERTICAL);
        scroll.addView(listContainer);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
    }

    private void loadUsers() {
        RetrofitClient.getApiService(this).getUsers(null).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    Toast.makeText(StaffListActivity.this,
                            response.code() == 403 ? "Chỉ Quản trị mới xem được nhân sự" : "Lỗi tải nhân sự (" + response.code() + ")",
                            Toast.LENGTH_SHORT).show();
                    seedFallback();
                    return;
                }
                try (ResponseBody rb = response.body()) {
                    JSONArray arr = extractArray(rb.string(), "nguoi_dung");
                    rows.clear();
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject o = arr.getJSONObject(i);
                        StaffRow r = new StaffRow();
                        r.id = o.optString("id", String.valueOf(i));
                        r.name = o.optString("ho_ten", o.optString("ten_dang_nhap", "Nhân viên"));
                        r.role = o.optString("vai_tro", "nhan_vien");
                        r.shift = "admin".equalsIgnoreCase(r.role) ? "Ca sáng 06-14" : "Ca chiều 14-22";
                        r.state = i == 0 ? "TRUC" : (i == 1 ? "SAP" : "NGHI");
                        rows.add(r);
                    }
                    if (rows.isEmpty()) seedFallback();
                    else render();
                } catch (Exception e) {
                    seedFallback();
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                seedFallback();
            }
        });
    }

    private void seedFallback() {
        rows.clear();
        String[][] demo = {
                {"1", "Trần Văn An", "Ca sáng 06-14", "TRUC"},
                {"2", "Lê Thị Bình", "Ca chiều 14-22", "SAP"},
                {"3", "Phạm Hoàng Long", "Ca đêm 22-06", "NGHI"}
        };
        for (String[] d : demo) {
            StaffRow r = new StaffRow();
            r.id = d[0]; r.name = d[1]; r.shift = d[2]; r.state = d[3];
            rows.add(r);
        }
        render();
    }

    private void render() {
        int onDuty = 0, upcoming = 0;
        for (StaffRow r : rows) {
            if ("TRUC".equals(r.state)) onDuty++;
            else if ("SAP".equals(r.state)) upcoming++;
        }
        tvStats.setText("Đang trực " + onDuty + " • Sắp vào ca " + upcoming);

        listContainer.removeAllViews();
        for (StaffRow r : rows) {
            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.HORIZONTAL);
            card.setGravity(Gravity.CENTER_VERTICAL);
            card.setBackgroundResource(R.drawable.bg_card_light);
            card.setPadding(dp(14), dp(12), dp(14), dp(12));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = dp(10);
            card.setLayoutParams(lp);

            TextView avatar = new TextView(this);
            avatar.setText(r.name.isEmpty() ? "N" : r.name.substring(0, 1).toUpperCase());
            avatar.setGravity(Gravity.CENTER);
            avatar.setTypeface(Typeface.DEFAULT_BOLD);
            avatar.setTextColor(Color.parseColor("#1D4ED8"));
            avatar.setBackgroundResource(R.drawable.bg_chip_active);
            card.addView(avatar, new LinearLayout.LayoutParams(dp(38), dp(38)));

            LinearLayout info = new LinearLayout(this);
            info.setOrientation(LinearLayout.VERTICAL);
            info.setPadding(dp(12), 0, 0, 0);
            TextView tvName = new TextView(this);
            tvName.setText(r.name);
            tvName.setTypeface(Typeface.DEFAULT_BOLD);
            tvName.setTextColor(Color.parseColor("#0F172A"));
            TextView tvShift = new TextView(this);
            tvShift.setText(r.shift);
            tvShift.setTextSize(12f);
            tvShift.setTextColor(Color.parseColor("#64748B"));
            info.addView(tvName);
            info.addView(tvShift);
            card.addView(info, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

            TextView badge = new TextView(this);
            badge.setText("TRUC".equals(r.state) ? "Trực" : ("SAP".equals(r.state) ? "Sắp" : "Nghỉ"));
            badge.setTypeface(Typeface.DEFAULT_BOLD);
            badge.setTextSize(12f);
            badge.setBackgroundResource("TRUC".equals(r.state) ? R.drawable.bg_slot_free : R.drawable.bg_chip_idle);
            badge.setPadding(dp(10), dp(4), dp(10), dp(4));
            card.addView(badge);

            listContainer.addView(card);
        }
    }

    private JSONArray extractArray(String raw, String key) {
        try {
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

    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }
}