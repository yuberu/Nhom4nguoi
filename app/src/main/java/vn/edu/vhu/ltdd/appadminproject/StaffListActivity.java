package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class StaffListActivity extends AppCompatActivity {

    private static class StaffMember {
        final String username;
        final String fullName;
        final String roleLabel;
        final String shift;
        final boolean isMale;
        final boolean isAdmin;

        StaffMember(String username, String fullName, String roleLabel, String shift, boolean isMale, boolean isAdmin) {
            this.username = username;
            this.fullName = fullName;
            this.roleLabel = roleLabel;
            this.shift = shift;
            this.isMale = isMale;
            this.isAdmin = isAdmin;
        }
    }

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_staff_list);

        findViewById(R.id.btnBackStaff).setOnClickListener(v -> finish());

        TokenManager tm = new TokenManager(this);
        String currentRole = tm.getRole();
        if (currentRole == null || currentRole.isEmpty()) currentRole = "STAFF";
        String currentUser = getIntent().getStringExtra("USER_NAME");
        if (currentUser == null || currentUser.isEmpty()) {
            currentUser = "ADMIN".equalsIgnoreCase(currentRole) ? "admin" : "staff";
        }

        boolean loggedAsAdmin = "ADMIN".equalsIgnoreCase(currentRole) || "admin".equalsIgnoreCase(currentUser);

        TextView tvSession = findViewById(R.id.tvCurrentSessionInfo);
        tvSession.setText("Tài khoản đang đăng nhập: " + currentUser.toUpperCase(Locale.ROOT)
                + " (" + (loggedAsAdmin ? "Quản trị" : "Nhân sự") + ")");

        List<StaffMember> members = new ArrayList<>();
        members.add(new StaffMember("admin", "Hey boy", "Quản trị", "Ca điều hành tổng", true, true));
        members.add(new StaffMember("staff", "Trần Minh Khoa", "Nhân sự", "Ca sáng (06:00 - 14:00)", true, false));
        members.add(new StaffMember("nv02", "Lê Thảo Vy", "Nhân sự", "Ca chiều (14:00 - 22:00)", false, false));

        LinearLayout container = findViewById(R.id.staffContainer);
        container.removeAllViews();

        for (StaffMember m : members) {
            boolean isActive;
            if (loggedAsAdmin) {
                isActive = m.isAdmin;
            } else {
                isActive = !m.isAdmin && (m.username.equalsIgnoreCase(currentUser) || "staff".equalsIgnoreCase(m.username));
            }
            container.addView(buildStaffCard(m, isActive));
        }
    }

    private LinearLayout buildStaffCard(StaffMember m, boolean isActive) {
        LinearLayout card = new LinearLayout(this);
        card.setOrientation(LinearLayout.HORIZONTAL);
        card.setGravity(Gravity.CENTER_VERTICAL);
        card.setPadding(24, 22, 24, 22);

        GradientDrawable bg = new GradientDrawable();
        bg.setCornerRadius(22f);
        if (isActive) {
            bg.setColor(Color.parseColor("#E6063724"));
            bg.setStroke(3, Color.parseColor("#00E676"));
        } else {
            bg.setColor(Color.parseColor("#D90B2239"));
            bg.setStroke(2, Color.parseColor("#334155"));
        }
        card.setBackground(bg);

        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        cardLp.bottomMargin = 16;
        card.setLayoutParams(cardLp);

        // Biểu tượng Nam / Nữ
        TextView avatar = new TextView(this);
        avatar.setText(m.isMale ? "♂" : "♀");
        avatar.setTextColor(Color.WHITE);
        avatar.setTextSize(22f);
        avatar.setTypeface(null, Typeface.BOLD);
        avatar.setGravity(Gravity.CENTER);

        GradientDrawable avBg = new GradientDrawable();
        avBg.setShape(GradientDrawable.OVAL);
        avBg.setColor(Color.parseColor(m.isMale ? "#1D4ED8" : "#BE185D"));
        avBg.setStroke(2, Color.parseColor("#93C5FD"));
        avatar.setBackground(avBg);

        LinearLayout.LayoutParams avLp = new LinearLayout.LayoutParams(96, 96);
        avLp.setMargins(0, 0, 22, 0);
        avatar.setLayoutParams(avLp);

        // Thông tin tên & ca trực
        LinearLayout info = new LinearLayout(this);
        info.setOrientation(LinearLayout.VERTICAL);
        info.setLayoutParams(new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        TextView tvName = new TextView(this);
        tvName.setText(m.roleLabel + " • " + m.fullName + " (" + m.username + ")");
        tvName.setTextColor(isActive ? Color.parseColor("#4ADE80") : Color.WHITE);
        tvName.setTextSize(15f);
        tvName.setTypeface(null, Typeface.BOLD);

        TextView tvGender = new TextView(this);
        tvGender.setText("Giới tính: " + (m.isMale ? "Nam" : "Nữ") + "  |  " + m.shift);
        tvGender.setTextColor(Color.parseColor("#CBD5E1"));
        tvGender.setTextSize(12.5f);

        info.addView(tvName);
        info.addView(tvGender);

        // Trạng thái đang trực
        TextView status = new TextView(this);
        status.setText(isActive ? "● ONLINE" : "OFFLINE");
        status.setTextColor(isActive ? Color.parseColor("#00E676") : Color.parseColor("#94A3B8"));
        status.setTextSize(11f);
        status.setTypeface(null, Typeface.BOLD);
        status.setPadding(16, 8, 16, 8);

        GradientDrawable stBg = new GradientDrawable();
        stBg.setCornerRadius(14f);
        stBg.setColor(Color.parseColor(isActive ? "#052E16" : "#1E293B"));
        stBg.setStroke(2, Color.parseColor(isActive ? "#00E676" : "#475569"));
        status.setBackground(stBg);

        card.addView(avatar);
        card.addView(info);
        card.addView(status);
        return card;
    }
}