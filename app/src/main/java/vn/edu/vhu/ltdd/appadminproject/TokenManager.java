package vn.edu.vhu.ltdd.appadminproject;

import android.content.Context;
import android.content.SharedPreferences;
import android.util.Log;

import androidx.security.crypto.EncryptedSharedPreferences;
import androidx.security.crypto.MasterKey;

public class TokenManager {

    private static final String TAG = "AdminAuth_231A310260";
    private static final String PREF_NAME = "admin_secure_prefs";
    private static final String KEY_TOKEN = "jwt_token";
    private static final String KEY_ROLE = "user_role";

    private final SharedPreferences prefs;

    public TokenManager(Context context) {
        SharedPreferences temp = null;
        try {
            Context appCtx = context.getApplicationContext();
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
            Log.e(TAG, "Không khởi tạo được EncryptedSharedPreferences", e);
        }
        this.prefs = temp;
    }

    public void saveSession(String token, String role) {
        if (prefs == null) return;
        prefs.edit()
                .putString(KEY_TOKEN, token)
                .putString(KEY_ROLE, role)
                .apply();
    }

    public String getToken() {
        return prefs == null ? null : prefs.getString(KEY_TOKEN, null);
    }

    public String getRole() {
        return prefs == null ? null : prefs.getString(KEY_ROLE, null);
    }

    public boolean isReady() {
        return prefs != null;
    }

    public void clear() {
        if (prefs == null) return;
        prefs.edit().clear().apply();
    }
}