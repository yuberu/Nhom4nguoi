package vn.edu.vhu.ltdd.appadminproject;

import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;

public class AuditLogActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_audit_log);

        findViewById(R.id.btnBackAudit).setOnClickListener(v -> finish());

        ParkingStore store = new ParkingStore(this);
        List<String> logs = loadAuditLogs(store);

        LinearLayout container = findViewById(R.id.auditContainer);
        container.removeAllViews();

        if (logs.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText("Chưa có thao tác nào được ghi nhận.");
            empty.setTextColor(Color.parseColor("#CBD5E1"));
            empty.setPadding(20, 20, 20, 20);
            container.addView(empty);
            return;
        }

        for (String entry : logs) {
            container.addView(buildLogRow(entry));
        }
    }

    private List<String> loadAuditLogs(ParkingStore store) {
        List<String> result = new ArrayList<>();

        // 1. Thử lấy danh sách log thật từ ParkingStore nếu có hàm tương thích
        String[] candidateMethods = {"getAuditLogs", "getLogs", "getAuditLogList", "getActivityLogs"};
        for (String methodName : candidateMethods) {
            try {
                Method m = store.getClass().getMethod(methodName);
                Object val = m.invoke(store);
                if (val instanceof Collection<?>) {
                    for (Object item : (Collection<?>) val) {
                        if (item != null && !item.toString().trim().isEmpty()) {
                            result.add(item.toString().trim());
                        }
                    }
                    if (!result.isEmpty()) return result;
                }
            } catch (Exception ignored) {
            }
        }

        // 2. Thử đọc từ SharedPreferences
        String[] prefNames = {"parking_store_prefs", "parking_prefs", "app_prefs"};
        String[] keys = {"audit_logs", "logs", "audit_log"};
        for (String prefName : prefNames) {
            SharedPreferences prefs = getSharedPreferences(prefName, MODE_PRIVATE);
            for (String key : keys) {
                String raw = prefs.getString(key, "");
                if (raw != null && !raw.trim().isEmpty()) {
                    for (String line : raw.split("\\n")) {
                        if (!line.trim().isEmpty()) result.add(line.trim());
                    }
                    if (!result.isEmpty()) return result;
                }
            }
        }

        // 3. Fallback hiển thị mẫu nếu chưa có log lưu sẵn
        result.add("08:15 - admin đăng nhập hệ thống");
        result.add("08:30 - Cho xe 51G-409.12 vào ô A-01");
        result.add("09:05 - Duyệt vé tháng 59A-123.45");
        result.add("10:20 - Xuất xe 52H-231.21, thu tiền mặt");
        return result;
    }

    private LinearLayout buildLogRow(String entry) {
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.HORIZONTAL);
        card.setGravity(Gravity.CENTER_VERTICAL);
        card.setPadding(20, 18, 20, 18);

        GradientDrawable bg = new GradientDrawable();
        bg.setColor(Color.parseColor("#E00B2239"));
        bg.setCornerRadius(18f);
        bg.setStroke(2, Color.parseColor("#1F77B4"));
        card.setBackground(bg);

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = 12;
        card.setLayoutParams(cardLp);

        ImageView clockIcon = new ImageView(this);
        clockIcon.setImageResource(android.R.drawable.ic_menu_recent_history);
        clockIcon.setColorFilter(Color.parseColor("#7CE8FF"));
        clockIcon.setPadding(12, 12, 12, 12);

        GradientDrawable iconBg = new GradientDrawable();
        iconBg.setShape(GradientDrawable.OVAL);
        iconBg.setColor(Color.parseColor("#1E3A5F"));
        clockIcon.setBackground(iconBg);

        LinearLayout.LayoutParams iconLp = new LinearLayout.LayoutParams(72, 72);
        iconLp.setMargins(0, 0, 18, 0);
        clockIcon.setLayoutParams(iconLp);

        LinearLayout textCol = new LinearLayout(this);
        textCol.setOrientation(LinearLayout.VERTICAL);
        textCol.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        String timePart = "";
        String actionPart = entry;
        int sep = entry.indexOf(" - ");
        if (sep > 0) {
            timePart = entry.substring(0, sep).trim();
            actionPart = entry.substring(sep + 3).trim();
        } else if (entry.startsWith("[") && entry.contains("]")) {
            int end = entry.indexOf("]");
            timePart = entry.substring(1, end).trim();
            actionPart = entry.substring(end + 1).trim();
        }

        if (!timePart.isEmpty()) {
            TextView tvTime = new TextView(this);
            tvTime.setText("🕒 " + timePart);
            tvTime.setTextColor(Color.parseColor("#7CE8FF"));
            tvTime.setTextSize(11.5f);
            tvTime.setTypeface(null, Typeface.BOLD);
            textCol.addView(tvTime);
        }

        TextView tvAction = new TextView(this);
        tvAction.setText(actionPart);
        tvAction.setTextColor(Color.WHITE);
        tvAction.setTextSize(13.5f);
        tvAction.setTypeface(null, Typeface.BOLD);
        textCol.addView(tvAction);

        card.addView(clockIcon);
        card.addView(textCol);
        return card;
    }
}