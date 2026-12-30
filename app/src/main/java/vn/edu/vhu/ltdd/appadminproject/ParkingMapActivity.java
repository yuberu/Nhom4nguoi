package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.EditText;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ParkingMapActivity extends AppCompatActivity {

    private static final long POLL_INTERVAL_MS = 8000L;

    private static class SlotItem {
        int id;
        String code;
        String vehicleType;
        String status; // trong, da_dat, dang_dung, bao_tri
        int activeSessionId;
        String activePlate;
    }

    private int currentLotId = 1;
    private String currentLotName = "Bãi xe #1";

    private TextView tvHeader;
    private TextView tvSummary;
    private Button btnRefresh;
    private GridLayout gridSlots;

    private final List<SlotItem> slots = new ArrayList<>();
    private final Handler pollHandler = new Handler(Looper.getMainLooper());
    private boolean isLoading = false;

    private final Runnable pollRunnable = new Runnable() {
        @Override
        public void run() {
            fetchSlotsSilently();
            pollHandler.postDelayed(this, POLL_INTERVAL_MS);
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        int extraLotId = getIntent().getIntExtra("BAI_XE_ID", -1);
        if (extraLotId > 0) currentLotId = extraLotId;

        buildLayout();
        loadLotInfoAndSlots(true);
    }

    @Override
    protected void onResume() {
        super.onResume();
        pollHandler.removeCallbacks(pollRunnable);
        pollHandler.postDelayed(pollRunnable, POLL_INTERVAL_MS);
    }

    @Override
    protected void onPause() {
        super.onPause();
        pollHandler.removeCallbacks(pollRunnable);
    }

    private void buildLayout() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F4F6FA"));
        int pad = dp(12);
        root.setPadding(pad, pad, pad, pad);

        LinearLayout topBar = new LinearLayout(this);
        topBar.setOrientation(LinearLayout.HORIZONTAL);
        topBar.setGravity(Gravity.CENTER_VERTICAL);

        tvHeader = new TextView(this);
        tvHeader.setText("Sơ đồ bãi (đang đồng bộ...)");
        tvHeader.setTextSize(18f);
        tvHeader.setTypeface(Typeface.DEFAULT_BOLD);
        tvHeader.setTextColor(Color.parseColor("#0F172A"));
        topBar.addView(tvHeader, new LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));

        btnRefresh = new Button(this);
        btnRefresh.setText("Làm mới");
        btnRefresh.setOnClickListener(v -> loadLotInfoAndSlots(true));
        topBar.addView(btnRefresh);

        root.addView(topBar);

        tvSummary = new TextView(this);
        tvSummary.setText("Đang kết nối máy chủ...");
        tvSummary.setTextColor(Color.WHITE);
        tvSummary.setBackgroundColor(Color.parseColor("#1D4ED8"));
        tvSummary.setPadding(dp(12), dp(10), dp(12), dp(10));
        tvSummary.setTypeface(Typeface.DEFAULT_BOLD);
        LinearLayout.LayoutParams sumLp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        sumLp.topMargin = dp(8);
        sumLp.bottomMargin = dp(10);
        root.addView(tvSummary, sumLp);

        ScrollView scroll = new ScrollView(this);
        gridSlots = new GridLayout(this);
        gridSlots.setColumnCount(3);
        scroll.addView(gridSlots);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));

        setContentView(root);
    }

    private void loadLotInfoAndSlots(boolean showToast) {
        if (isLoading) return;
        isLoading = true;
        btnRefresh.setEnabled(false);

        ApiService api = RetrofitClient.getApiService(this);
        api.getParkingLots(null).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (response.isSuccessful() && response.body() != null) {
                    try (ResponseBody rb = response.body()) {
                        JSONArray arr = extractArray(rb.string(), "bai_xe");
                        for (int i = 0; i < arr.length(); i++) {
                            JSONObject o = arr.getJSONObject(i);
                            if (o.optInt("id", -1) == currentLotId) {
                                currentLotName = o.optString("ten", "Bãi xe #" + currentLotId);
                                break;
                            }
                        }
                    } catch (Exception ignored) { }
                }
                fetchSlots(showToast);
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                fetchSlots(showToast);
            }
        });
    }

    private void fetchSlotsSilently() {
        fetchSlots(false);
    }

    private void fetchSlots(boolean showToast) {
        ApiService api = RetrofitClient.getApiService(this);
        api.getParkingSlots(currentLotId, null, null).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                isLoading = false;
                btnRefresh.setEnabled(true);
                if (!response.isSuccessful() || response.body() == null) {
                    if (showToast) {
                        Toast.makeText(ParkingMapActivity.this, "Lỗi tải chỗ đỗ (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                    }
                    return;
                }
                try (ResponseBody rb = response.body()) {
                    JSONArray arr = extractArray(rb.string(), "cho_do");
                    slots.clear();
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject o = arr.getJSONObject(i);
                        SlotItem item = new SlotItem();
                        item.id = o.optInt("id", 0);
                        item.code = o.optString("ma_cho", "O-" + item.id);
                        item.vehicleType = o.optString("loai_xe", "xe_may");
                        item.status = o.optString("trang_thai", "trong");
                        slots.add(item);
                    }
                    attachActiveSessionsAndRender();
                } catch (Exception e) {
                    if (showToast) {
                        Toast.makeText(ParkingMapActivity.this, "Lỗi đọc dữ liệu chỗ đỗ", Toast.LENGTH_SHORT).show();
                    }
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                isLoading = false;
                btnRefresh.setEnabled(true);
                if (showToast) {
                    Toast.makeText(ParkingMapActivity.this, "Không gọi được API: " + t.getMessage(), Toast.LENGTH_SHORT).show();
                }
            }
        });
    }

    private void attachActiveSessionsAndRender() {
        RetrofitClient.getApiService(this)
                .getSessions("dang_gui", currentLotId, 200, 0)
                .enqueue(new Callback<ResponseBody>() {
                    @Override
                    public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                        Map<Integer, int[]> slotToSessionId = new HashMap<>();
                        Map<Integer, String> slotToPlate = new HashMap<>();
                        if (response.isSuccessful() && response.body() != null) {
                            try (ResponseBody rb = response.body()) {
                                JSONArray arr = extractArray(rb.string(), "luot_gui");
                                for (int i = 0; i < arr.length(); i++) {
                                    JSONObject o = arr.getJSONObject(i);
                                    int slotId = o.optInt("cho_do_id", -1);
                                    int sessionId = o.optInt("id", -1);
                                    String plate = o.optString("bien_so", "");
                                    if (slotId > 0 && sessionId > 0) {
                                        slotToSessionId.put(slotId, new int[]{sessionId});
                                        slotToPlate.put(slotId, plate);
                                    }
                                }
                            } catch (Exception ignored) { }
                        }

                        int emptyCount = 0;
                        int busyCount = 0;
                        for (SlotItem s : slots) {
                            int[] sid = slotToSessionId.get(s.id);
                            s.activeSessionId = sid != null ? sid[0] : -1;
                            s.activePlate = slotToPlate.getOrDefault(s.id, "");
                            if ("trong".equalsIgnoreCase(s.status)) emptyCount++;
                            else busyCount++;
                        }
                        renderGrid(emptyCount, busyCount);
                    }

                    @Override
                    public void onFailure(Call<ResponseBody> call, Throwable t) {
                        int emptyCount = 0;
                        int busyCount = 0;
                        for (SlotItem s : slots) {
                            if ("trong".equalsIgnoreCase(s.status)) emptyCount++;
                            else busyCount++;
                        }
                        renderGrid(emptyCount, busyCount);
                    }
                });
    }

    private void renderGrid(int emptyCount, int busyCount) {
        tvHeader.setText(currentLotName + " (" + slots.size() + " chỗ)");
        tvSummary.setText(String.format(Locale.US, "Trống %d • Đang dùng/Đặt %d • Đồng bộ API", emptyCount, busyCount));

        gridSlots.removeAllViews();
        int margin = dp(4);

        for (SlotItem item : slots) {
            Button tile = new Button(this);
            tile.setAllCaps(false);
            tile.setGravity(Gravity.CENTER);
            tile.setPadding(dp(4), dp(10), dp(4), dp(10));

            String sub = "trong".equalsIgnoreCase(item.status)
                    ? "Trống"
                    : (!item.activePlate.isEmpty() ? item.activePlate : item.status);
            tile.setText(item.code + "\n" + sub);
            tile.setTextSize(12f);

            if ("trong".equalsIgnoreCase(item.status)) {
                tile.setBackgroundColor(Color.parseColor("#DCFCE7"));
                tile.setTextColor(Color.parseColor("#166534"));
            } else if ("bao_tri".equalsIgnoreCase(item.status)) {
                tile.setBackgroundColor(Color.parseColor("#E2E8F0"));
                tile.setTextColor(Color.parseColor("#334155"));
            } else {
                tile.setBackgroundColor(Color.parseColor("#FEE2E2"));
                tile.setTextColor(Color.parseColor("#991B1B"));
            }

            tile.setOnClickListener(v -> onSlotClicked(item));

            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = dp(76);
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(margin, margin, margin, margin);
            gridSlots.addView(tile, lp);
        }
    }

    private void onSlotClicked(SlotItem item) {
        if ("trong".equalsIgnoreCase(item.status)) {
            showCheckInDialog(item);
        } else if (item.activeSessionId > 0) {
            new AlertDialog.Builder(this)
                    .setTitle("Cho xe ra khỏi ô " + item.code)
                    .setMessage("Biển số: " + item.activePlate + "\nXác nhận xuất xe và tính tiền?")
                    .setPositiveButton("Cho xe ra", (d, w) -> checkOut(item.activeSessionId))
                    .setNegativeButton("Hủy", null)
                    .show();
        } else {
            Toast.makeText(this, "Ô " + item.code + " đang ở trạng thái: " + item.status, Toast.LENGTH_SHORT).show();
        }
    }

    private void showCheckInDialog(SlotItem item) {
        EditText edtPlate = new EditText(this);
        edtPlate.setHint("Nhập biển số (VD: 59A1-12345)");
        edtPlate.setInputType(InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS);

        new AlertDialog.Builder(this)
                .setTitle("Cho xe vào ô " + item.code)
                .setView(edtPlate)
                .setPositiveButton("Xác nhận vào", (d, w) -> {
                    String plate = edtPlate.getText().toString().trim().toUpperCase(Locale.ROOT);
                    if (plate.isEmpty()) {
                        Toast.makeText(this, "Chưa nhập biển số", Toast.LENGTH_SHORT).show();
                        return;
                    }
                    checkIn(item.id, plate);
                })
                .setNegativeButton("Hủy", null)
                .show();
    }

    private void checkIn(int slotId, String plate) {
        Map<String, Object> body = new HashMap<>();
        body.put("bien_so", plate);
        body.put("bai_xe_id", currentLotId);
        body.put("cho_do_id", slotId);

        RetrofitClient.getApiService(this).checkInSession(body).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (response.isSuccessful()) {
                    Toast.makeText(ParkingMapActivity.this, "Đã cho xe " + plate + " vào", Toast.LENGTH_SHORT).show();
                    fetchSlots(false);
                } else {
                    Toast.makeText(ParkingMapActivity.this, "Không cho xe vào được (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                Toast.makeText(ParkingMapActivity.this, "Lỗi mạng khi cho xe vào", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private void checkOut(int sessionId) {
        RetrofitClient.getApiService(this).checkOutSession(sessionId).enqueue(new Callback<ResponseBody>() {
            @Override
            public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                if (response.isSuccessful()) {
                    Toast.makeText(ParkingMapActivity.this, "Đã xuất xe thành công", Toast.LENGTH_SHORT).show();
                    fetchSlots(false);
                } else {
                    Toast.makeText(ParkingMapActivity.this, "Không xuất xe được (" + response.code() + ")", Toast.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(Call<ResponseBody> call, Throwable t) {
                Toast.makeText(ParkingMapActivity.this, "Lỗi mạng khi xuất xe", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private JSONArray extractArray(String rawJson, String key) {
        try {
            String trimmed = rawJson.trim();
            if (trimmed.startsWith("[")) return new JSONArray(trimmed);
            JSONObject obj = new JSONObject(trimmed);
            if (obj.has(key) && obj.optJSONArray(key) != null) return obj.getJSONArray(key);
            JSONObject data = obj.optJSONObject("data");
            if (data != null && data.optJSONArray(key) != null) return data.getJSONArray(key);
            JSONArray dataArr = obj.optJSONArray("data");
            if (dataArr != null) return dataArr;
        } catch (Exception ignored) { }
        return new JSONArray();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}