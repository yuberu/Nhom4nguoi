package vn.edu.vhu.ltdd.appadminproject;

import android.content.Intent;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONObject;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class LoginActivity extends AppCompatActivity {

    private static final String TAG = "LoginActivity_Auth";

    private EditText edtUsername, edtPassword;
    private Button btnLogin;
    private View btnQuickAdmin, btnQuickStaff;
    private TokenManager tokenManager;
    private ParkingStore parkingStore;
    private boolean isSubmitting = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_login);

        tokenManager = new TokenManager(this);
        parkingStore = new ParkingStore(this);
        edtUsername = findViewById(R.id.edtUsername);
        edtPassword = findViewById(R.id.edtPassword);
        btnLogin = findViewById(R.id.btnLogin);
        btnQuickAdmin = findViewById(getIdSafe("btnQuickAdmin"));
        btnQuickStaff = findViewById(getIdSafe("btnQuickStaff"));

        if (btnQuickAdmin != null) {
            btnQuickAdmin.setOnClickListener(v -> {
                edtUsername.setText("admin");
                edtPassword.setText("123456");
                edtUsername.setSelection(edtUsername.getText().length());
                Toast.makeText(this, "Đã điền tài khoản Quản trị (admin)", Toast.LENGTH_SHORT).show();
            });
        }

        if (btnQuickStaff != null) {
            btnQuickStaff.setOnClickListener(v -> {
                edtUsername.setText("nv01");
                edtPassword.setText("123456");
                edtUsername.setSelection(edtUsername.getText().length());
                Toast.makeText(this, "Đã điền tài khoản Nhân viên (nv01)", Toast.LENGTH_SHORT).show();
            });
        }

        btnLogin.setOnClickListener(v -> performLogin());
    }

    private int getIdSafe(String name) {
        return getResources().getIdentifier(name, "id", getPackageName());
    }

    private void performLogin() {
        if (isSubmitting) return;

        final String username = edtUsername.getText().toString().trim();
        final String password = edtPassword.getText().toString().trim();
        if (username.isEmpty() || password.isEmpty()) {
            Toast.makeText(this, "Nhập tài khoản và mật khẩu", Toast.LENGTH_SHORT).show();
            return;
        }

        isSubmitting = true;
        btnLogin.setEnabled(false);
        btnLogin.setText("Đang đăng nhập...");
        tokenManager.clear();
        RetrofitClient.reset();

        Map<String, String> body = new HashMap<>();
        body.put("ten_dang_nhap", username);
        body.put("mat_khau", password);

        RetrofitClient.getApiService(this).login(body).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(@NonNull Call<ResponseBody> call, @NonNull Response<ResponseBody> response) {
                resetSubmitState();
                if (!response.isSuccessful() || response.body() == null) {
                    String errMsg = parseErrorMessage(response);
                    Log.e(TAG, "Login failed: " + errMsg);
                    parkingStore.addLogWithActor(username, "LỖI ĐĂNG NHẬP", errMsg);
                    Toast.makeText(LoginActivity.this, errMsg, Toast.LENGTH_LONG).show();
                    return;
                }

                try (ResponseBody rb = response.body()) {
                    String rawStr = rb.string();
                    JSONObject raw = new JSONObject(rawStr);
                    JSONObject data = raw.optJSONObject("data") != null ? raw.optJSONObject("data") : raw;

                    String token = firstNonEmpty(
                            data.optString("token", ""),
                            data.optString("access_token", ""),
                            raw.optString("token", ""),
                            raw.optString("access_token", "")
                    ).trim();
                    if (token.startsWith("Bearer ")) {
                        token = token.substring(7).trim();
                    }
                    if (token.isEmpty()) {
                        parkingStore.addLogWithActor(username, "LỖI ĐĂNG NHẬP", "Không nhận được token từ máy chủ");
                        Toast.makeText(LoginActivity.this, "Không nhận được token từ máy chủ", Toast.LENGTH_SHORT).show();
                        return;
                    }

                    JSONObject userObj = data.optJSONObject("nguoi_dung") != null
                            ? data.optJSONObject("nguoi_dung")
                            : data.optJSONObject("user");

                    String rawRole = userObj != null
                            ? firstNonEmpty(userObj.optString("vai_tro", ""), userObj.optString("role", ""))
                            : firstNonEmpty(data.optString("vai_tro", ""), data.optString("role", ""));
                    if (rawRole.isEmpty()) rawRole = "nhan_vien";

                    String actorName = userObj != null
                            ? firstNonEmpty(userObj.optString("ten_dang_nhap", ""), userObj.optString("username", ""), username)
                            : firstNonEmpty(data.optString("ten_dang_nhap", ""), username);

                    String normalizedRole = isAdminRoleRaw(rawRole) ? "ADMIN" : "STAFF";
                    openMainWithSession(token, normalizedRole, actorName, false);
                } catch (Exception e) {
                    Log.e(TAG, "Parse login response error", e);
                    parkingStore.addLogWithActor(username, "LỖI ĐĂNG NHẬP", "Lỗi đọc phản hồi đăng nhập");
                    Toast.makeText(LoginActivity.this, "Lỗi đọc phản hồi đăng nhập", Toast.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(@NonNull Call<ResponseBody> call, @NonNull Throwable t) {
                resetSubmitState();
                String detail = t.getMessage() != null ? t.getMessage() : "Hết thời gian chờ";
                Log.e(TAG, "Login network failure", t);
                parkingStore.addLogWithActor(username, "LỖI ĐĂNG NHẬP", "Mất kết nối máy chủ: " + detail);
                Toast.makeText(LoginActivity.this, "Không kết nối được máy chủ: " + detail, Toast.LENGTH_LONG).show();
            }
        });
    }

    private void openMainWithSession(String token, String normalizedRole, String actorName, boolean offlineDemo) {
        String cleanActor = actorName.toLowerCase(Locale.ROOT);
        tokenManager.saveSession(token, normalizedRole, cleanActor, offlineDemo);
        parkingStore.addLogWithActor(
                cleanActor,
                "ĐĂNG NHẬP",
                "Quyền " + normalizedRole + (offlineDemo ? " (mẫu)" : " (API)")
        );
        RetrofitClient.reset();
        RetrofitClient.getApiService(this);

        Intent intent = new Intent(this, MainActivity.class);
        intent.putExtra("USER_ROLE", normalizedRole);
        intent.putExtra("USER_NAME", cleanActor);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_NEW_TASK);
        startActivity(intent);
        finish();
    }

    private void resetSubmitState() {
        isSubmitting = false;
        btnLogin.setEnabled(true);
        btnLogin.setText("Đăng nhập");
    }

    private boolean isAdminRoleRaw(String rawRole) {
        String r = rawRole.trim().toLowerCase(Locale.ROOT);
        return "admin".equals(r) || "quan_tri".equals(r) || "quan_tri_vien".equals(r);
    }

    private String parseErrorMessage(Response<ResponseBody> response) {
        int code = response.code();
        try (ResponseBody err = response.errorBody()) {
            if (err != null) {
                String body = err.string().trim();
                if (body.startsWith("{")) {
                    JSONObject obj = new JSONObject(body);
                    String serverMsg = firstNonEmpty(
                            obj.optString("message", ""),
                            obj.optString("error", ""),
                            obj.optString("detail", "")
                    );
                    if (!serverMsg.isEmpty()) {
                        return "Đăng nhập thất bại (" + code + "): " + serverMsg;
                    }
                }
            }
        } catch (Exception ignored) { }

        if (code == 401) return "Sai tài khoản hoặc mật khẩu (401)";
        if (code == 403) return "Tài khoản nhân viên bị từ chối quyền (403)";
        return "Đăng nhập thất bại (" + code + ")";
    }

    private String firstNonEmpty(String... values) {
        for (String v : values) {
            if (v != null && !v.trim().isEmpty()) return v.trim();
        }
        return "";
    }
}