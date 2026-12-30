package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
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

public class MonthlyTicketActivity extends AppCompatActivity {

    private static class TicketRow {
        int remoteId;
        String localId;
        String plate;
        String owner;
        int daysLeft;
        String status; // PENDING | APPROVED | REJECTED
    }

    private LinearLayout listContainer;
    private Button chipExp, chipPending;
    private String mode = "ALL"; // ALL | EXPIRING | PENDING
    private final List<TicketRow> items = new ArrayList<>();
    private ParkingStore store;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        store = new ParkingStore(this);
        buildUi();
        loadTickets();
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FB"));
        root.setPadding(dp(14), dp(14), dp(14), dp(14));

        TextView title = new TextView(this);
        title.setText("Vé tháng");
        title.setTextSize(20f);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        title.setTextColor(Color.parseColor("#0F172A"));
        root.addView(title);

        LinearLayout chips = new LinearLayout(this);
        chips.setOrientation(LinearLayout.HORIZONTAL);
        chips.setPadding(0, dp(10), 0, dp(10));
        chipExp = new Button(this);
        chipExp.setText("Sắp hết");
        chipExp.setAllCaps(false);
        chipExp.setOnClickListener(v -> { mode = "EXPIRING".equals(mode) ? "ALL" : "EXPIRING"; refreshChips(); render(); });

        chipPending = new Button(this);
        chipPending.setText("Chờ duyệt");
        chipPending.setAllCaps(false);
        chipPending.setOnClickListener(v -> { mode = "PENDING".equals(mode) ? "ALL" : "PENDING"; refreshChips(); render(); });

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, dp(38), 1f);
        lp.rightMargin = dp(8);
        chips.addView(chipExp, lp);
        chips.addView(chipPending, new LinearLayout.LayoutParams(0, dp(38), 1f));
        root.addView(chips);

        ScrollView scroll = new ScrollView(this);
        listContainer = new LinearLayout(this);
        listContainer.setOrientation(LinearLayout.VERTICAL);
        scroll.addView(listContainer);
        root.addView(scroll, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
        refreshChips();
    }

    private void refreshChips() {
        chipExp.setBackgroundResource("EXPIRING".equals(mode) ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
        chipPending.setBackgroundResource("PENDING".equals(mode) ? R.drawable.bg_chip_active : R.drawable.bg_chip_idle);
    }

    private void loadTickets() {
        RetrofitClient.getApiService(this).getMonthlyTickets().enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    loadLocal();
                    return;
                }
                try (ResponseBody rb = response.body()) {
                    JSONArray arr = extractArray(rb.string(), "ve_thang");
                    items.clear();
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject o = arr.getJSONObject(i);
                        TicketRow r = new TicketRow();
                        r.remoteId = o.optInt("id", -1);
                        r.plate = o.optString("bien_so", "");
                        r.owner = o.optString("chu_xe", "Khách hàng");
                        r.daysLeft = o.optInt("so_ngay_con_lai", 30);
                        String st = o.optString("trang_thai", "cho_duyet").toLowerCase();
                        r.status = st.contains("huy") || st.contains("tu_choi") ? "REJECTED"
                                : (st.contains("cho") ? "PENDING" : "APPROVED");
                        items.add(r);
                    }
                    if (items.isEmpty()) loadLocal();
                    else render();
                } catch (Exception e) {
                    loadLocal();
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                loadLocal();
            }
        });
    }

    private void loadLocal() {
        items.clear();
        for (ParkingStore.MonthlyTicket t : store.getTickets()) {
            TicketRow r = new TicketRow();
            r.remoteId = -1;
            r.localId = t.id;
            r.plate = t.plate;
            r.owner = t.owner;
            r.daysLeft = t.daysLeft;
            r.status = t.status;
            items.add(r);
        }
        render();
    }

    private void render() {
        listContainer.removeAllViews();
        for (TicketRow r : items) {
            if ("EXPIRING".equals(mode) && r.daysLeft > 10) continue;
            if ("PENDING".equals(mode) && !"PENDING".equals(r.status)) continue;

            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setBackgroundResource(R.drawable.bg_card_light);
            card.setPadding(dp(14), dp(12), dp(14), dp(12));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.bottomMargin = dp(10);
            card.setLayoutParams(lp);

            LinearLayout top = new LinearLayout(this);
            top.setOrientation(LinearLayout.HORIZONTAL);
            top.setGravity(Gravity.CENTER_VERTICAL);

            TextView tvPlate = new TextView(this);
            tvPlate.setText(r.plate);
            tvPlate.setTextSize(15f);
            tvPlate.setTypeface(Typeface.DEFAULT_BOLD);
            tvPlate.setTextColor(Color.parseColor("#0F172A"));
            top.addView(tvPlate, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

            TextView tvBadge = new TextView(this);
            tvBadge.setText("PENDING".equals(r.status) ? "Chờ duyệt" : ("APPROVED".equals(r.status) ? "Còn " + r.daysLeft + " ngày" : "Đã hủy"));
            tvBadge.setTextSize(12f);
            tvBadge.setTypeface(Typeface.DEFAULT_BOLD);
            tvBadge.setBackgroundResource("PENDING".equals(r.status) ? R.drawable.bg_slot_reserved : R.drawable.bg_slot_free);
            tvBadge.setPadding(dp(10), dp(4), dp(10), dp(4));
            top.addView(tvBadge);

            TextView tvSub = new TextView(this);
            tvSub.setText(r.owner + " • " + r.daysLeft + " ngày");
            tvSub.setTextColor(Color.parseColor("#64748B"));
            tvSub.setTextSize(12f);

            card.addView(top);
            card.addView(tvSub);

            if ("PENDING".equals(r.status)) {
                LinearLayout actions = new LinearLayout(this);
                actions.setOrientation(LinearLayout.HORIZONTAL);
                actions.setPadding(0, dp(8), 0, 0);

                Button btnApprove = new Button(this);
                btnApprove.setText("Duyệt");
                btnApprove.setAllCaps(false);
                btnApprove.setBackgroundResource(R.drawable.bg_chip_active);
                btnApprove.setTextColor(Color.parseColor("#1D4ED8"));
                btnApprove.setOnClickListener(v -> {
                    r.status = "APPROVED";
                    if (r.localId != null) store.updateTicketStatus(r.localId, "APPROVED", "admin");
                    render();
                });

                Button btnReject = new Button(this);
                btnReject.setText("Từ chối");
                btnReject.setAllCaps(false);
                btnReject.setBackgroundResource(R.drawable.bg_chip_idle);
                btnReject.setOnClickListener(v -> {
                    if (r.remoteId > 0) {
                        RetrofitClient.getApiService(this).cancelMonthlyTicket(r.remoteId).enqueue(new Callback<ResponseBody>() {
                            @Override public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) { loadTickets(); }
                            @Override public void onFailure(Call<ResponseBody> call, Throwable t) { Toast.makeText(MonthlyTicketActivity.this, "Lỗi mạng", Toast.LENGTH_SHORT).show(); }
                        });
                    } else if (r.localId != null) {
                        store.updateTicketStatus(r.localId, "REJECTED", "admin");
                        loadLocal();
                    }
                });

                LinearLayout.LayoutParams bLp = new LinearLayout.LayoutParams(0, dp(36), 1f);
                bLp.rightMargin = dp(8);
                actions.addView(btnApprove, bLp);
                actions.addView(btnReject, new LinearLayout.LayoutParams(0, dp(36), 1f));
                card.addView(actions);
            }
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