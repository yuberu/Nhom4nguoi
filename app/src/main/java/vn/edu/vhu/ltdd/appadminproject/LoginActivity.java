package vn.edu.vhu.ltdd.appadminproject;

import android.content.Intent;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONObject;

import java.util.HashMap;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class LoginActivity extends AppCompatActivity {

    private static final boolean USE_LOCAL_ROLE_AUTH = true;

    private static final String ADMIN_USER = "admin";
    private static final String ADMIN_PASS = "123456";
    private static final String STAFF_USER = "staff";
    private static final String STAFF_PASS = "123456";

    private EditText edtUsername, edtPassword;
    private Button btnLogin, btnRoleAdmin, btnRoleStaff;
    private ProgressBar progressLogin;
    private String selectedRole = "ADMIN";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_login);

        View root = findViewById(android.R.id.content);
        if (root instanceof android.view.ViewGroup && ((android.view.ViewGroup) root).getChildCount() > 0) {
            ((android.view.ViewGroup) root).getChildAt(0).setBackgroundResource(R.drawable.bg_app_wallpaper);
        }

        edtUsername = findViewById(R.id.edtUsername);
        edtPassword = findViewById(R.id.edtPassword);
        btnLogin = findViewById(R.id.btnLogin);
        btnRoleAdmin = findViewById(R.id.btnRoleAdmin);
        btnRoleStaff = findViewById(R.id.btnRoleStaff);
        progressLogin = findViewById(R.id.progressLogin);

        edtUsername.setText("");
        edtPassword.setText("");
        applyBoldAll(findViewById(android.R.id.content));

        selectRole("ADMIN");

        // Chỉ đổi vai trò, KHÔNG tự điền tài khoản/mật khẩu
        btnRoleAdmin.setOnClickListener(v -> selectRole("ADMIN"));
        btnRoleStaff.setOnClickListener(v -> selectRole("STAFF"));
        btnLogin.setOnClickListener(v -> handleLogin());
    }

    private void applyBoldAll(View v) {
        if (v instanceof TextView) {
            ((TextView) v).setTypeface(((TextView) v).getTypeface(), Typeface.BOLD);
        } else if (v instanceof android.view.ViewGroup) {
            android.view.ViewGroup vg = (android.view.ViewGroup) v;
            for (int i = 0; i < vg.getChildCount(); i++) applyBoldAll(vg.getChildAt(i));
        }
    }

    private void selectRole(String role) {
        selectedRole = "ADMIN".equals(role) ? "ADMIN" : "STAFF";
        btnRoleAdmin.setAlpha("ADMIN".equals(selectedRole) ? 1.0f : 0.45f);
        btnRoleStaff.setAlpha("STAFF".equals(selectedRole) ? 1.0f : 0.45f);
    }

    private void handleLogin() {
        String username = edtUsername.getText().toString().trim();
        String password = edtPassword.getText().toString().trim();
        if (username.isEmpty()) { edtUsername.setError("Nhập tài khoản"); return; }
        if (password.isEmpty()) { edtPassword.setError("Nhập mật khẩu"); return; }

        setLoading(true);
        if (USE_LOCAL_ROLE_AUTH) {
            boolean okAdmin = "ADMIN".equals(selectedRole) && username.equals(ADMIN_USER) && password.equals(ADMIN_PASS);
            boolean okStaff = "STAFF".equals(selectedRole) && username.equals(STAFF_USER) && password.equals(STAFF_PASS);
            setLoading(false);
            if (!okAdmin && !okStaff) {
                Toast.makeText(this, "Sai tài khoản/mật khẩu cho quyền " + ("ADMIN".equals(selectedRole) ? "Quản trị" : "Nhân sự"), Toast.LENGTH_SHORT).show();
                return;
            }
            openMain(username, selectedRole, "local_" + selectedRole.toLowerCase() + "_token");
            return;
        }

        Map<String, String> body = new HashMap<>();
        body.put("username", username);
        body.put("password", password);
        body.put("role", selectedRole);

        RetrofitClient.getApiService(this).login(body).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                setLoading(false);
                if (!response.isSuccessful() || response.body() == null) {
                    Toast.makeText(LoginActivity.this, "Đăng nhập thất bại (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                    return;
                }
                try (ResponseBody rb = response.body()) {
                    JSONObject root = new JSONObject(rb.string());
                    JSONObject data = root.optJSONObject("data");
                    JSONObject user = root.optJSONObject("user");
                    String token = root.optString("token", root.optString("accessToken", data != null ? data.optString("token", "") : ""));
                    String serverRole = root.optString("role", user != null ? user.optString("role", "") : (data != null ? data.optString("role", "") : ""));
                    if (token.isEmpty() || serverRole.isEmpty()) {
                        Toast.makeText(LoginActivity.this, "Thiếu token hoặc role từ server", Toast.LENGTH_SHORT).show();
                        return;
                    }
                    serverRole = serverRole.toUpperCase();
                    if (!serverRole.equals(selectedRole)) {
                        Toast.makeText(LoginActivity.this, "Role server không khớp vai trò đã chọn", Toast.LENGTH_SHORT).show();
                        return;
                    }
                    openMain(username, serverRole, token);
                } catch (Exception e) {
                    Toast.makeText(LoginActivity.this, "Lỗi phản hồi đăng nhập", Toast.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                setLoading(false);
                Toast.makeText(LoginActivity.this, "Không kết nối được máy chủ", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private void openMain(String username, String role, String token) {
        new TokenManager(this).saveSession(token, role);
        new ParkingStore(this).addLog(username + " đăng nhập quyền " + role);
        Intent i = new Intent(this, MainActivity.class);
        i.putExtra("USER_ROLE", role);
        i.putExtra("USER_NAME", username);
        startActivity(i);
        finish();
    }

    private void setLoading(boolean loading) {
        btnLogin.setEnabled(!loading);
        btnRoleAdmin.setEnabled(!loading);
        btnRoleStaff.setEnabled(!loading);
        edtUsername.setEnabled(!loading);
        edtPassword.setEnabled(!loading);
        progressLogin.setVisibility(loading ? View.VISIBLE : View.GONE);
    }
}