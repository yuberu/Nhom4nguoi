package vn.edu.vhu.ltdd.appadminproject;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import androidx.security.crypto.EncryptedSharedPreferences;
import androidx.security.crypto.MasterKey;

public class TokenManager {

    private static final String TAG = "AdminAuth_231A310260";
    private static final String PREF_NAME = "admin_secure_prefs";
    private static final String FALLBACK_PREF_NAME = "admin_fallback_prefs";
    private static final String KEY_TOKEN = "jwt_token";
    private static final String KEY_ROLE = "user_role";
    private static final String KEY_USERNAME = "user_name";
    private static final String KEY_OFFLINE_DEMO = "offline_demo";

    private final SharedPreferences prefs;

    public TokenManager(Context context) {
        Context appCtx = context.getApplicationContext();
        SharedPreferences temp = null;
        try {
            MasterKey masterKey = new MasterKey.Builder(appCtx)
                    .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
                    .build();
            temp = EncryptedSharedPreferences.create(
                    appCtx,
                    PREF_NAME,
                    masterKey,
                    EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
                    EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
            );
        } catch (Exception e) {
            Log.e(TAG, "Không khởi tạo được EncryptedSharedPreferences, dùng fallback", e);
            temp = appCtx.getSharedPreferences(FALLBACK_PREF_NAME, Context.MODE_PRIVATE);
        }
        this.prefs = temp;
    }

    public void saveSession(String token, String role) {
        saveSession(token, role, null, false);
    }

    public void saveSession(String token, String role, String username, boolean offlineDemo) {
        if (prefs == null) return;
        SharedPreferences.Editor editor = prefs.edit();
        if (token == null || token.trim().isEmpty()) {
            editor.remove(KEY_TOKEN);
        } else {
            editor.putString(KEY_TOKEN, token.trim());
        }
        editor.putString(KEY_ROLE, role);
        if (username != null && !username.trim().isEmpty()) {
            editor.putString(KEY_USERNAME, username.trim());
        }
        editor.putBoolean(KEY_OFFLINE_DEMO, offlineDemo);
        editor.commit();
    }

    public String getToken() {
        return prefs == null ? null : prefs.getString(KEY_TOKEN, null);
    }

    public String getRole() {
        return prefs == null ? null : prefs.getString(KEY_ROLE, null);
    }

    public String getUsername() {
        return prefs == null ? null : prefs.getString(KEY_USERNAME, null);
    }

    public boolean isOfflineDemo() {
        return prefs != null && prefs.getBoolean(KEY_OFFLINE_DEMO, false);
    }

    public boolean isReady() {
        return prefs != null;
    }

    public void clear() {
        if (prefs == null) return;
        prefs.edit().clear().commit();
    }
}