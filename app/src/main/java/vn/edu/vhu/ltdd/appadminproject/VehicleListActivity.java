package vn.edu.vhu.ltdd.appadminproject;

import android.os.Bundle;
import android.view.View;
import android.widget.ProgressBar;

import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import java.util.ArrayList;
import java.util.List;

public class VehicleListActivity extends AppCompatActivity {

    private RecyclerView recyclerView;
    private VehicleAdapter vehicleAdapter;
    private List<VehicleModel> vehicleList;
    private ProgressBar progressBar;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_vehicle_list);

        recyclerView = findViewById(R.id.recyclerViewVehicles);
        progressBar = findViewById(R.id.progressBar); // Đổi thành đúng ID ProgressBar trong XML
        recyclerView.setLayoutManager(new LinearLayoutManager(this));

        // --- BƯỚC 7.1: BẬT TRẠNG THÁI LOADING (ĐANG TẢI) ---
        progressBar.setVisibility(View.VISIBLE);
        recyclerView.setVisibility(View.GONE);

        // Khởi tạo dữ liệu mẫu (4 tham số đúng theo VehicleModel)
        vehicleList = new ArrayList<>();
        vehicleList.add(new VehicleModel("59A-123.45", "Ô tô", "08:15", "Đang đỗ"));
        vehicleList.add(new VehicleModel("59B1-678.90", "Xe máy", "08:30", "Đã rời bãi"));

        // --- BƯỚC 7.2: TẮT LOADING VÀ HIỂN THỊ DỮ LIỆU KHI HOÀN TẤT ---
        progressBar.setVisibility(View.GONE);
        recyclerView.setVisibility(View.VISIBLE);

        vehicleAdapter = new VehicleAdapter(vehicleList);
        recyclerView.setAdapter(vehicleAdapter);
    }
}
