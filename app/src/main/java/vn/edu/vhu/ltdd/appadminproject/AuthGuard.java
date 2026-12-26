package vn.edu.vhu.ltdd.appadminproject;

import android.app.Activity;
import android.content.Intent;
import android.widget.Toast;

public class AuthGuard {

    public static boolean requireAdmin(Activity activity, TokenManager tokenManager) {
        String role = tokenManager.getRole();
        if (role == null) role = "";
        role = role.toUpperCase();

        if (!"ADMIN".equals(role) && !"MANAGER".equals(role)) {
            Toast.makeText(activity, "Chỉ ADMIN mới được truy cập mục này", Toast.LENGTH_SHORT).show();
            activity.finish();
            return false;
        }
        return true;
    }

    public static boolean handleHttpError(Activity activity, TokenManager tokenManager, int code) {
        if (code == 401) {
            tokenManager.clear();
            RetrofitClient.reset();
            Toast.makeText(activity, "Phiên đăng nhập hết hạn, vui lòng đăng nhập lại", Toast.LENGTH_SHORT).show();
            Intent intent = new Intent(activity, LoginActivity.class);
            intent.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
            activity.startActivity(intent);
            activity.finish();
            return true;
        }
        if (code == 403) {
            Toast.makeText(activity, "Bạn không có quyền truy cập dữ liệu này", Toast.LENGTH_SHORT).show();
            return true;
        }
        return false;
    }
}