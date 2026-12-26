package vn.edu.vhu.ltdd.appadminproject;

import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import androidx.appcompat.app.AppCompatActivity;

import java.util.List;

public class VehicleListActivity extends AppCompatActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        ParkingStore store = new ParkingStore(this);
        List<ParkingStore.VehicleRecord> vehicles = store.getVehicles();

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundResource(R.drawable.bg_app_wallpaper);
        root.setPadding(24, 24, 24, 24);

        LinearLayout topBar = new LinearLayout(this);
        topBar.setOrientation(LinearLayout.HORIZONTAL);
        topBar.setGravity(Gravity.CENTER_VERTICAL);

        Button btnBack = new Button(this);
        btnBack.setText("<- Quay lại");
        btnBack.setTypeface(null, Typeface.BOLD);
        btnBack.setOnClickListener(v -> finish());

        TextView tvTitle = new TextView(this);
        tvTitle.setText("  XE TRONG BÃI (" + vehicles.size() + ")");
        tvTitle.setTextColor(Color.WHITE);
        tvTitle.setTypeface(null, Typeface.BOLD);
        tvTitle.setTextSize(18f);

        topBar.addView(btnBack);
        topBar.addView(tvTitle);

        ScrollView scrollView = new ScrollView(this);
        LinearLayout.LayoutParams svLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.MATCH_PARENT
        );
        svLp.topMargin = 16;
        scrollView.setLayoutParams(svLp);

        GridLayout grid = new GridLayout(this);
        grid.setColumnCount(2);
        grid.setLayoutParams(new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        ));

        for (int i = 0; i < vehicles.size(); i++) {
            ParkingStore.VehicleRecord v = vehicles.get(i);
            long fee = v.inside ? store.calculateFee(v) : v.feePaid;

            LinearLayout card = new LinearLayout(this);
            card.setOrientation(LinearLayout.VERTICAL);
            card.setPadding(18, 18, 18, 18);
            card.setBackgroundResource(v.inside ? R.drawable.bg_vehicle_inside : R.drawable.bg_vehicle_left);

            GridLayout.LayoutParams lp = new GridLayout.LayoutParams();
            lp.width = 0;
            lp.height = 240;
            lp.columnSpec = GridLayout.spec(GridLayout.UNDEFINED, 1f);
            lp.setMargins(8, 8, 8, 8);
            card.setLayoutParams(lp);

            TextView tvStt = new TextView(this);
            tvStt.setText("#" + (i + 1) + " • " + (v.inside ? "ĐANG ĐỖ" : "ĐÃ RỜI"));
            tvStt.setTextColor(Color.WHITE);
            tvStt.setTypeface(null, Typeface.BOLD);
            tvStt.setTextSize(12f);

            TextView tvPlate = new TextView(this);
            tvPlate.setText(v.plate + " (" + v.slotCode + ")");
            tvPlate.setTextColor(Color.WHITE);
            tvPlate.setTypeface(null, Typeface.BOLD);
            tvPlate.setTextSize(15f);

            TextView tvFee = new TextView(this);
            tvFee.setText(ParkingStore.formatMoney(fee));
            tvFee.setTextColor(Color.WHITE);
            tvFee.setTypeface(null, Typeface.BOLD);
            tvFee.setBackgroundColor(Color.parseColor("#33000000"));
            tvFee.setPadding(10, 4, 10, 4);
            tvFee.setTextSize(13f);

            card.addView(tvStt);
            card.addView(tvPlate);
            card.addView(tvFee);
            grid.addView(card);
        }

        scrollView.addView(grid);
        root.addView(topBar);
        root.addView(scrollView);
        setContentView(root);
    }
}