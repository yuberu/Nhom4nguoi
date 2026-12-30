package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ReportActivity extends AppCompatActivity {

    private Button btnRevenue, btnOccupancy;
    private TextView tvTotalLabel, tvTotalValue;
    private LinearLayout chartContainer;
    private String mode = "REVENUE"; // REVENUE | OCCUPANCY
    private ParkingStore store;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new ParkingStore(this);
        buildUi();
        loadStats();
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FB"));
        root.setPadding(dp(14), dp(14), dp(14), dp(14));

        TextView title = new TextView(this);
        title.setText("Báo cáo");
        title.setTextSize(20f);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextColor(Color.parseColor("#0F172A"));
        root.addView(title);

        LinearLayout toggle = new LinearLayout(this);
        toggle.setOrientation(LinearLayout.HORIZONTAL);
        toggle.setPadding(0, dp(12), 0, dp(12));
        btnRevenue = new Button(this);
        btnRevenue.setText("Doanh thu");
        btnRevenue.setAllCaps(false);
        btnRevenue.setOnClickListener(v -> { mode = "REVENUE"; refreshToggle(); loadStats(); });

        btnOccupancy = new Button(this);
        btnOccupancy.setText("Lấp đầy");
        btnOccupancy.setAllCaps(false);
        btnOccupancy.setOnClickListener(v -> { mode = "OCCUPANCY"; refreshToggle(); loadStats(); });

        LinearLayout.LayoutParams tLp = new LinearLayout.LayoutParams(0, dp(40), 1f);
        tLp.rightMargin = dp(8);
        toggle.addView(btnRevenue, tLp);
        toggle.addView(btnOccupancy, new LinearLayout.LayoutParams(0, dp(40), 1f));
        root.addView(toggle);

        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setBackgroundResource(R.drawable.bg_card_light);
        card.setPadding(dp(16), dp(16), dp(16), dp(16));

        tvTotalLabel = new TextView(this);
        tvTotalLabel.setText("Tổng 7 ngày");
        tvTotalLabel.setTextColor(Color.parseColor("#64748B"));

        tvTotalValue = new TextView(this);
        tvTotalValue.setText(ParkingStore.formatMoney(store.getCurrentWeekGmv()));
        tvTotalValue.setTextSize(24f);
        tvTotalValue.setTypeface(Typeface.DEFAULT_BOLD);
        tvTotalValue.setTextColor(Color.parseColor("#0F172A"));

        chartContainer = new LinearLayout(this);
        chartContainer.setOrientation(LinearLayout.HORIZONTAL);
        chartContainer.setGravity(Gravity.BOTTOM);
        LinearLayout.LayoutParams cLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(220));
        cLp.topMargin = dp(18);

        card.addView(tvTotalLabel);
        card.addView(tvTotalValue);
        card.addView(chartContainer, cLp);
        root.addView(card);

        setContentView(root);
        refreshToggle();
    }

    private void refreshToggle() {
        boolean rev = "REVENUE".equals(mode);
        btnRevenue.setBackgroundResource(rev ? R.drawable.bg_btn_primary : R.drawable.bg_chip_idle);
        btnRevenue.setTextColor(Color.parseColor(rev ? "#FFFFFF" : "#0F172A"));
        btnOccupancy.setBackgroundResource(!rev ? R.drawable.bg_btn_primary : R.drawable.bg_chip_idle);
        btnOccupancy.setTextColor(Color.parseColor(!rev ? "#FFFFFF" : "#0F172A"));
    }

    private void loadStats() {
        if ("OCCUPANCY".equals(mode)) {
            renderBars(new long[]{48, 55, 62, 59, 71, 84, 66}, "Công suất TB 7 ngày", "66%");
            return;
        }
        RetrofitClient.getApiService(this).getRevenueStats(7).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (response.isSuccessful() && response.body() != null) {
                    try (ResponseBody rb = response.body()) {
                        JSONObject rootObj = new JSONObject(rb.string());
                        JSONArray arr = rootObj.optJSONArray("doanh_thu");
                        if (arr == null && rootObj.optJSONObject("data") != null) {
                            arr = rootObj.getJSONObject("data").optJSONArray("doanh_thu");
                        }
                        if (arr != null && arr.length() > 0) {
                            long[] vals = new long[arr.length()];
                            long sum = 0;
                            for (int i = 0; i < arr.length(); i++) {
                                JSONObject item = arr.optJSONObject(i);
                                long v = item != null ? item.optLong("tong_tien", item.optLong("doanh_thu", 0)) : arr.optLong(i, 0);
                                vals[i] = v;
                                sum += v;
                            }
                            renderBars(vals, "Tổng 7 ngày", ParkingStore.formatMoney(sum));
                            return;
                        }
                    } catch (Exception ignored) { }
                }
                long[] fallback = store.getWeeklyGmvSeries();
                renderBars(fallback, "Tổng 7 ngày", ParkingStore.formatMoney(store.getCurrentWeekGmv()));
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                long[] fallback = store.getWeeklyGmvSeries();
                renderBars(fallback, "Tổng 7 ngày", ParkingStore.formatMoney(store.getCurrentWeekGmv()));
            }
        });
    }

    private void renderBars(long[] values, String label, String totalText) {
        tvTotalLabel.setText(label);
        tvTotalValue.setText(totalText);
        chartContainer.removeAllViews();

        long max = 1;
        for (long v : values) if (v > max) max = v;
        String[] days = {"T2", "T3", "T4", "T5", "T6", "T7", "CN"};

        for (int i = 0; i < values.length; i++) {
            LinearLayout col = new LinearLayout(this);
            col.setOrientation(LinearLayout.VERTICAL);
            col.setGravity(Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
            LinearLayout.LayoutParams colLp = new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.MATCH_PARENT, 1f);
            colLp.rightMargin = dp(4);
            col.setLayoutParams(colLp);

            int barHeight = Math.max(dp(12), (int) ((values[i] * 1.0f / max) * dp(165)));
            View bar = new View(this);
            bar.setBackgroundColor(Color.parseColor("#1D4ED8"));
            col.addView(bar, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, barHeight));

            TextView lbl = new TextView(this);
            lbl.setText(i < days.length ? days[i] : ("N" + (i + 1)));
            lbl.setTextSize(11f);
            lbl.setTextColor(Color.parseColor("#64748B"));
            lbl.setGravity(Gravity.CENTER);
            col.addView(lbl);

            chartContainer.addView(col);
        }
    }

    private int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }
}