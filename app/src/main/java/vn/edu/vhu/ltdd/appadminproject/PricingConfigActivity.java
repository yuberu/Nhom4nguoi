package vn.edu.vhu.ltdd.appadminproject;

import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ImageButton;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

public class PricingConfigActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        if (!AuthGuard.requireAdmin(this, new TokenManager(this))) return;
        setContentView(R.layout.activity_pricing_config);

        ParkingStore store = new ParkingStore(this);
        String actor = getIntent().getStringExtra("USER_NAME");
        if (actor == null || actor.isEmpty()) actor = "admin";

        ImageButton btnBack = findViewById(R.id.btnBackPricing);
        EditText edtTotalSlots = findViewById(R.id.edtTotalSlots);
        EditText edtCarSlots = findViewById(R.id.edtCarSlots);
        EditText edtCarFee = findViewById(R.id.edtCarFee);
        EditText edtMotoFee = findViewById(R.id.edtMotoFee);
        TextView tvCarPreview = findViewById(R.id.tvCarFeePreview);
        TextView tvMotoPreview = findViewById(R.id.tvMotoFeePreview);
        EditText edtBaseUrl = findViewById(R.id.edtBaseUrl);
        Button btnSave = findViewById(R.id.btnSavePricing);

        btnBack.setOnClickListener(v -> finish());

        edtTotalSlots.setText(String.valueOf(store.getTotalSlots()));
        edtCarSlots.setText(String.valueOf(store.getCarSlots()));
        edtCarFee.setText(String.valueOf(store.getCarFeePerHour()));
        edtMotoFee.setText(String.valueOf(store.getMotoFeePerHour()));
        edtBaseUrl.setText(store.getBaseUrl());
        updateFeePreviews(edtCarFee, edtMotoFee, tvCarPreview, tvMotoPreview);

        TextWatcher watcher = new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) {
                updateFeePreviews(edtCarFee, edtMotoFee, tvCarPreview, tvMotoPreview);
            }
            @Override public void afterTextChanged(Editable s) {}
        };
        edtCarFee.addTextChangedListener(watcher);
        edtMotoFee.addTextChangedListener(watcher);

        final String finalActor = actor;
        btnSave.setOnClickListener(v -> {
            try {
                int total = Integer.parseInt(edtTotalSlots.getText().toString().trim());
                int car = Integer.parseInt(edtCarSlots.getText().toString().trim());
                long carFee = Long.parseLong(edtCarFee.getText().toString().trim());
                long motoFee = Long.parseLong(edtMotoFee.getText().toString().trim());
                String url = edtBaseUrl.getText().toString().trim();

                if (car > total) {
                    Toast.makeText(this, "Số chỗ ô tô không được lớn hơn tổng số chỗ", Toast.LENGTH_SHORT).show();
                    return;
                }
                store.saveConfig(total, car, carFee, motoFee, url, finalActor);
                Toast.makeText(this, "Đã lưu cấu hình & bảng giá VNĐ", Toast.LENGTH_SHORT).show();
                finish();
            } catch (Exception e) {
                Toast.makeText(this, "Vui lòng nhập số hợp lệ", Toast.LENGTH_SHORT).show();
            }
        });
    }

    private void updateFeePreviews(EditText carEdt, EditText motoEdt, TextView carTv, TextView motoTv) {
        long car = parseLongSafe(carEdt.getText().toString().trim());
        long moto = parseLongSafe(motoEdt.getText().toString().trim());
        carTv.setText("Hiển thị: " + ParkingStore.formatMoney(car) + " / giờ");
        motoTv.setText("Hiển thị: " + ParkingStore.formatMoney(moto) + " / giờ");
    }

    private long parseLongSafe(String s) {
        try { return Long.parseLong(s); } catch (Exception e) { return 0L; }
    }
}