package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.os.Bundle;
import android.text.InputType;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

import java.util.HashMap;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class PricingConfigActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        final ParkingStore store = new ParkingStore(this);
        String rawActor = getIntent().getStringExtra("USER_NAME");
        final String actor = (rawActor == null || rawActor.isEmpty()) ? "admin" : rawActor;

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#F5F7FB"));
        root.setPadding(24, 24, 24, 24);

        TextView title = new TextView(this);
        title.setText("Cài đặt bảng giá");
        title.setTextSize(20f);
        title.setTextColor(Color.parseColor("#0F172A"));
        root.addView(title);

        final EditText edtCar = new EditText(this);
        edtCar.setHint("Giá ô tô / giờ (đ)");
        edtCar.setInputType(InputType.TYPE_CLASS_NUMBER);
        edtCar.setText(String.valueOf(store.getCarFeePerHour()));
        edtCar.setBackgroundResource(R.drawable.bg_card_light);
        edtCar.setPadding(24, 20, 24, 20);
        root.addView(edtCar);

        final EditText edtMoto = new EditText(this);
        edtMoto.setHint("Giá xe máy / giờ (đ)");
        edtMoto.setInputType(InputType.TYPE_CLASS_NUMBER);
        edtMoto.setText(String.valueOf(store.getMotoFeePerHour()));
        edtMoto.setBackgroundResource(R.drawable.bg_card_light);
        edtMoto.setPadding(24, 20, 24, 20);
        root.addView(edtMoto);

        Button btnSave = new Button(this);
        btnSave.setText("Lưu bảng giá");
        btnSave.setAllCaps(false);
        btnSave.setBackgroundResource(R.drawable.bg_btn_primary);
        btnSave.setTextColor(Color.WHITE);
        btnSave.setOnClickListener(v -> {
            String carStr = edtCar.getText().toString().trim();
            String motoStr = edtMoto.getText().toString().trim();
            final long carFee = carStr.isEmpty() ? 20000L : Long.parseLong(carStr);
            final long motoFee = motoStr.isEmpty() ? 5000L : Long.parseLong(motoStr);

            store.saveConfig(store.getTotalSlots(), store.getCarSlots(), carFee, motoFee, RetrofitClient.BASE_URL, actor);

            Map<String, Object> body = new HashMap<>();
            body.put("gia_o_to_gio", carFee);
            body.put("gia_xe_may_gio", motoFee);
            RetrofitClient.getApiService(this).updatePricing(1, body).enqueue(new Callback<ResponseBody>() {
                @Override
                public void onResponse(Call<ResponseBody> call, Response<ResponseBody> response) {
                    Toast.makeText(PricingConfigActivity.this,
                            response.isSuccessful() ? "Đã đồng bộ bảng giá" : "Đã lưu cục bộ (" + response.code() + ")",
                            Toast.LENGTH_SHORT).show();
                }

                @Override
                public void onFailure(Call<ResponseBody> call, Throwable t) {
                    Toast.makeText(PricingConfigActivity.this, "Đã lưu cục bộ", Toast.LENGTH_SHORT).show();
                }
            });
        });
        root.addView(btnSave);
        setContentView(root);
    }
}