package vn.edu.vhu.ltdd.appadminproject;

import android.content.Context;

import java.util.concurrent.TimeUnit;

import okhttp3.OkHttpClient;
import okhttp3.Request;
import retrofit2.Retrofit;
import retrofit2.converter.gson.GsonConverterFactory;

public final class RetrofitClient {

    public static final String BASE_URL = "https://bai-giu-xe.onrender.com/";

    private static ApiService apiService;

    private RetrofitClient() { }

    public static synchronized ApiService getApiService(Context context) {
        if (apiService == null) {
            Context appCtx = context.getApplicationContext();
            TokenManager tokenManager = new TokenManager(appCtx);

            OkHttpClient client = new OkHttpClient.Builder()
                    .connectTimeout(30, TimeUnit.SECONDS)
                    .readTimeout(30, TimeUnit.SECONDS)
                    .writeTimeout(30, TimeUnit.SECONDS)
                    .addInterceptor(chain -> {
                        Request original = chain.request();
                        String token = tokenManager.getToken();
                        Request.Builder builder = original.newBuilder()
                                .header("Accept", "application/json");
                        if (token != null && !token.trim().isEmpty()) {
                            builder.header("Authorization", "Bearer " + token.trim());
                        }
                        return chain.proceed(builder.build());
                    })
                    .build();

            Retrofit retrofit = new Retrofit.Builder()
                    .baseUrl(BASE_URL)
                    .client(client)
                    .addConverterFactory(GsonConverterFactory.create())
                    .build();

            apiService = retrofit.create(ApiService.class);
        }
        return apiService;
    }

    public static synchronized void reset() {
        apiService = null;
    }
}