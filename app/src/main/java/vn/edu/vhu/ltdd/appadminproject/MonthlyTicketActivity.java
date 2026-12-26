package vn.edu.vhu.ltdd.appadminproject;

import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Locale;

public class MonthlyTicketActivity extends AppCompatActivity {

    private static final String PREF_NAME = "monthly_tickets_prefs";
    private static final String KEY_TICKETS = "tickets_json";

    private static class TicketItem {
        String id;
        String plate;
        String owner;
        int days;
        String status; // PENDING | APPROVED | REJECTED

        JSONObject toJson() {
            JSONObject o = new JSONObject();
            try {
                o.put("id", id);
                o.put("plate", plate);
                o.put("owner", owner);
                o.put("days", days);
                o.put("status", status);
            } catch (Exception ignored) {
            }
            return o;
        }

        static TicketItem fromJson(JSONObject o) {
            TicketItem t = new TicketItem();
            t.id = o.optString("id", String.valueOf(System.currentTimeMillis()));
            t.plate = o.optString("plate", "");
            t.owner = o.optString("owner", "");
            t.days = o.optInt("days", 30);
            t.status = o.optString("status", "PENDING");
            return t;
        }
    }

    private ParkingStore store;
    private EditText edtTicketPlate, edtTicketOwner;
    private TextView tvPendingHeader, tvApprovedHeader;
    private LinearLayout containerPendingTickets, containerApprovedTickets;
    private final List<TicketItem> tickets = new ArrayList<>();

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_monthly_ticket);

        store = new ParkingStore(this);

        edtTicketPlate = findViewById(R.id.edtTicketPlate);
        edtTicketOwner = findViewById(R.id.edtTicketOwner);
        tvPendingHeader = findViewById(R.id.tvPendingHeader);
        tvApprovedHeader = findViewById(R.id.tvApprovedHeader);
        containerPendingTickets = findViewById(R.id.containerPendingTickets);
        containerApprovedTickets = findViewById(R.id.containerApprovedTickets);

        findViewById(R.id.btnBackTicket).setOnClickListener(v -> finish());

        findViewById(R.id.btnAddTicket).setOnClickListener(v -> {
            String plate = edtTicketPlate.getText().toString().trim().toUpperCase(Locale.ROOT);
            String owner = edtTicketOwner.getText().toString().trim();
            if (plate.isEmpty()) {
                edtTicketPlate.setError("Nhập biển số xe");
                return;
            }
            if (owner.isEmpty()) {
                edtTicketOwner.setError("Nhập tên chủ xe");
                return;
            }

            TicketItem item = new TicketItem();
            item.id = "T" + System.currentTimeMillis();
            item.plate = plate;
            item.owner = owner;
            item.days = 30;
            item.status = "PENDING";

            tickets.add(0, item);
            saveTicketsToPrefs();
            trySyncStoreAdd(plate, owner, 30);

            edtTicketPlate.setText("");
            edtTicketOwner.setText("");
            Toast.makeText(this, "Đã thêm vé chờ duyệt cho " + plate, Toast.LENGTH_SHORT).show();
            renderTicketLists();
        });

        loadTickets();
        renderTicketLists();
    }

    private void loadTickets() {
        tickets.clear();
        SharedPreferences prefs = getSharedPreferences(PREF_NAME, MODE_PRIVATE);
        String raw = prefs.getString(KEY_TICKETS, "");
        if (raw != null && !raw.trim().isEmpty()) {
            try {
                JSONArray arr = new JSONArray(raw);
                for (int i = 0; i < arr.length(); i++) {
                    tickets.add(TicketItem.fromJson(arr.getJSONObject(i)));
                }
                return;
            } catch (Exception ignored) {
            }
        }

        // Thử seed từ ParkingStore qua reflection nếu có
        try {
            Method m = store.getClass().getMethod("getMonthlyTickets");
            Object res = m.invoke(store);
            if (res instanceof Collection<?>) {
                int idx = 1;
                for (Object obj : (Collection<?>) res) {
                    if (obj == null) continue;
                    TicketItem t = new TicketItem();
                    t.id = readStringField(obj, "id", "T" + idx++);
                    t.plate = readStringField(obj, "plate", "");
                    t.owner = readStringField(obj, "owner", "");
                    t.days = readIntField(obj, "days", 30);
                    t.status = readStringField(obj, "status", "PENDING");
                    if (!t.plate.isEmpty() || !t.owner.isEmpty()) {
                        tickets.add(t);
                    }
                }
            }
        } catch (Exception ignored) {
        }

        // Dữ liệu mẫu lần đầu để test luồng duyệt ngay
        if (tickets.isEmpty()) {
            tickets.add(makeSample("T1", "52H-231.21", "Gail viet goc tay", 30, "PENDING"));
            tickets.add(makeSample("T2", "51G-999.99", "Phạm Thị Dung", 30, "REJECTED"));
            tickets.add(makeSample("T3", "59A-123.45", "Lê Văn Cường", 7, "APPROVED"));
            tickets.add(makeSample("T4", "59B2-222.22", "Hoàng Văn Em", 42, "APPROVED"));
            saveTicketsToPrefs();
        }
    }

    private TicketItem makeSample(String id, String plate, String owner, int days, String status) {
        TicketItem t = new TicketItem();
        t.id = id;
        t.plate = plate;
        t.owner = owner;
        t.days = days;
        t.status = status;
        return t;
    }

    private void saveTicketsToPrefs() {
        JSONArray arr = new JSONArray();
        for (TicketItem t : tickets) {
            arr.put(t.toJson());
        }
        getSharedPreferences(PREF_NAME, MODE_PRIVATE)
                .edit()
                .putString(KEY_TICKETS, arr.toString())
                .apply();
    }

    private void trySyncStoreAdd(String plate, String owner, int days) {
        try {
            Method m = store.getClass().getMethod("addMonthlyTicket", String.class, String.class, int.class, String.class);
            m.invoke(store, plate, owner, days, "admin");
        } catch (Exception ignored) {
        }
    }

    private void trySyncStoreStatus(String id, String status) {
        try {
            Method m = store.getClass().getMethod("updateTicketStatus", String.class, String.class, String.class);
            m.invoke(store, id, status, "admin");
        } catch (Exception ignored) {
        }
    }

    private String readStringField(Object obj, String name, String fallback) {
        try {
            Field f = obj.getClass().getField(name);
            Object v = f.get(obj);
            return v != null ? String.valueOf(v) : fallback;
        } catch (Exception ignored) {
            return fallback;
        }
    }

    private int readIntField(Object obj, String name, int fallback) {
        try {
            Field f = obj.getClass().getField(name);
            return f.getInt(obj);
        } catch (Exception ignored) {
            return fallback;
        }
    }

    private void renderTicketLists() {
        containerPendingTickets.removeAllViews();
        containerApprovedTickets.removeAllViews();

        int pendingCount = 0;
        int approvedCount = 0;

        for (TicketItem t : tickets) {
            if ("APPROVED".equalsIgnoreCase(t.status)) {
                approvedCount++;
                containerApprovedTickets.addView(buildApprovedRow(t));
            } else {
                pendingCount++;
                containerPendingTickets.addView(buildPendingRow(t));
            }
        }

        tvPendingHeader.setText("DANH SÁCH CHỜ DUYỆT (" + pendingCount + ") • Bấm vào để duyệt");
        tvApprovedHeader.setText("DANH SÁCH NGƯỜI ĐÃ ĐƯỢC DUYỆT (" + approvedCount + ")");

        if (pendingCount == 0) {
            containerPendingTickets.addView(buildEmptyHint("Không còn vé tháng nào đang chờ duyệt."));
        }
        if (approvedCount == 0) {
            containerApprovedTickets.addView(buildEmptyHint("Chưa có vé tháng nào được duyệt."));
        }
    }

    private LinearLayout buildPendingRow(TicketItem t) {
        LinearLayout card = createCardContainer("#E60D2847", "#FBBF24");
        card.setOrientation(LinearLayout.HORIZONTAL);
        card.setGravity(Gravity.CENTER_VERTICAL);

        LinearLayout info = new LinearLayout(this);
        info.setOrientation(LinearLayout.VERTICAL);
        info.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView tvMain = new TextView(this);
        tvMain.setText(t.plate + " • " + t.owner);
        tvMain.setTextColor(Color.WHITE);
        tvMain.setTextSize(14f);
        tvMain.setTypeface(null, Typeface.BOLD);

        boolean isRejected = "REJECTED".equalsIgnoreCase(t.status);
        TextView tvSub = new TextView(this);
        tvSub.setText("Gói " + t.days + " ngày  |  " + (isRejected ? "Đã từ chối (bấm duyệt lại)" : "Đang chờ duyệt"));
        tvSub.setTextColor(isRejected ? Color.parseColor("#FCA5A5") : Color.parseColor("#CBD5E1"));
        tvSub.setTextSize(12f);

        info.addView(tvMain);
        info.addView(tvSub);

        TextView badge = new TextView(this);
        badge.setText(isRejected ? "TỪ CHỐI" : "CHỜ DUYỆT");
        badge.setTextColor(isRejected ? Color.parseColor("#FCA5A5") : Color.parseColor("#FDE047"));
        badge.setTextSize(11f);
        badge.setTypeface(null, Typeface.BOLD);
        badge.setPadding(16, 8, 16, 8);
        badge.setBackground(makePillBg(isRejected ? "#450A0A" : "#422006", isRejected ? "#EF4444" : "#F59E0B"));

        card.addView(info);
        card.addView(badge);

        card.setOnClickListener(v -> showApproveDialog(t));
        return card;
    }

    private LinearLayout buildApprovedRow(TicketItem t) {
        LinearLayout card = createCardContainer("#E60A253D", "#22C55E");
        card.setOrientation(LinearLayout.HORIZONTAL);
        card.setGravity(Gravity.CENTER_VERTICAL);

        LinearLayout info = new LinearLayout(this);
        info.setOrientation(LinearLayout.VERTICAL);
        info.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView tvMain = new TextView(this);
        tvMain.setText(t.plate + " • " + t.owner);
        tvMain.setTextColor(Color.WHITE);
        tvMain.setTextSize(14f);
        tvMain.setTypeface(null, Typeface.BOLD);

        TextView tvSub = new TextView(this);
        tvSub.setText("Thời hạn: " + t.days + " ngày • Hiệu lực vé tháng");
        tvSub.setTextColor(Color.parseColor("#94A3B8"));
        tvSub.setTextSize(12f);

        info.addView(tvMain);
        info.addView(tvSub);

        TextView badgeApproved = new TextView(this);
        badgeApproved.setText("✓ Đã duyệt");
        badgeApproved.setTextColor(Color.parseColor("#4ADE80"));
        badgeApproved.setTextSize(11f);
        badgeApproved.setTypeface(null, Typeface.BOLD);
        badgeApproved.setPadding(16, 8, 16, 8);
        badgeApproved.setBackground(makePillBg("#052E16", "#22C55E"));

        card.addView(info);
        card.addView(badgeApproved);
        return card;
    }

    private void showApproveDialog(TicketItem t) {
        new AlertDialog.Builder(this)
                .setTitle("Xét duyệt vé tháng")
                .setMessage("Biển số: " + t.plate + "\nChủ xe: " + t.owner + "\nThời hạn: " + t.days + " ngày")
                .setPositiveButton("Duyệt vé", (d, w) -> {
                    t.status = "APPROVED";
                    saveTicketsToPrefs();
                    trySyncStoreStatus(t.id, "APPROVED");
                    Toast.makeText(this, "Đã duyệt vé " + t.plate, Toast.LENGTH_SHORT).show();
                    renderTicketLists();
                })
                .setNegativeButton("Từ chối", (d, w) -> {
                    t.status = "REJECTED";
                    saveTicketsToPrefs();
                    trySyncStoreStatus(t.id, "REJECTED");
                    Toast.makeText(this, "Đã từ chối vé " + t.plate, Toast.LENGTH_SHORT).show();
                    renderTicketLists();
                })
                .setNeutralButton("Đóng", null)
                .show();
    }

    private TextView buildEmptyHint(String msg) {
        TextView tv = new TextView(this);
        tv.setText(msg);
        tv.setTextColor(Color.parseColor("#94A3B8"));
        tv.setTextSize(12f);
        tv.setPadding(12, 14, 12, 14);
        tv.setBackground(makePillBg("#B30B2239", "#334155"));
        return tv;
    }

    private LinearLayout createCardContainer(String fillHex, String strokeHex) {
        LinearLayout card = new LinearLayout(this);
        card.setPadding(24, 20, 24, 20);
        card.setBackground(makePillBg(fillHex, strokeHex));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = 14;
        card.setLayoutParams(lp);
        return card;
    }

    private GradientDrawable makePillBg(String fillHex, String strokeHex) {
        GradientDrawable gd = new GradientDrawable();
        gd.setColor(Color.parseColor(fillHex));
        gd.setCornerRadius(20f);
        gd.setStroke(2, Color.parseColor(strokeHex));
        return gd;
    }
}